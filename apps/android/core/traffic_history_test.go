package core

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"testing"
	"time"
)

const novemberCounters = `"2026-11":{"All":{"up":11,"down":13},"Proxy":{"up":3,"down":5}}`

func writeHistoryFixture(t *testing.T, path string, data []byte) {
	t.Helper()
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
}

func checkArchivedHistory(t *testing.T, path string, original []byte) {
	t.Helper()
	matches, err := filepath.Glob(path + ".corrupt-*.bak")
	if err != nil || len(matches) != 1 {
		t.Fatalf("expected one archive for %s, got %v, %v", path, matches, err)
	}
	data, err := os.ReadFile(matches[0])
	if err != nil || !bytes.Equal(data, original) {
		t.Fatalf("archive differs from original: %v", err)
	}
}

func TestUsageRepairsCorruptHistoryOnFirstRead(t *testing.T) {
	const decemberCounters = `"2026-12":{"All":{"up":7,"down":19},"Proxy":{"up":2,"down":3}}`
	wide := []byte{0xff, 0xfe}
	for _, b := range []byte("{" + novemberCounters + "," + decemberCounters + "}") {
		wide = append(wide, b, 0)
	}
	for _, tc := range []struct {
		name string
		data []byte
		want usageCounters
	}{
		{"UTF-16 copy", wide, usageCounters{Traffic{7, 19}, Traffic{2, 3}}},
		{"unidentified following month", []byte("{" + decemberCounters + "," + `"2026-1` + "\x00" + `":{"All":{"up":99,"down":99}}}`), usageCounters{Traffic{7, 19}, Traffic{2, 3}}},
		{"zero filled", make([]byte, 188), usageCounters{}},
		{"null document", []byte("null"), usageCounters{}},
		{"padded", []byte("\x00{" + novemberCounters + "," + decemberCounters + "}\n\x00"), usageCounters{Traffic{7, 19}, Traffic{2, 3}}},
		{"damaged middle digit", []byte("{" + novemberCounters + "," + `"2026-12":{"All":{"up":7,"down":12` + "\x00" + `34},"Proxy":{"up":2,"down":3}}}`), usageCounters{Traffic{7, 0}, Traffic{2, 3}}},
		{"truncated", []byte("{" + novemberCounters + "," + `"2026-12":{"All":{"up":7,"down":19},"Proxy":{"up":2,"down":39`), usageCounters{Traffic{7, 19}, Traffic{2, 0}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			path := filepath.Join(t.TempDir(), "traffic-usage.json")
			writeHistoryFixture(t, path, tc.data)
			ledger := &usageLedger{path: path}
			for range 2 {
				if _, err := ledger.report("2026-12", false); err != nil {
					t.Fatal(err)
				}
				if got := ledger.months["2026-12"].usageCounters; got != tc.want {
					t.Fatalf("December = %+v, want %+v", got, tc.want)
				}
				if bytes.Contains(tc.data, []byte(novemberCounters)) && ledger.months["2026-11"].All != (Traffic{11, 13}) {
					t.Fatalf("lost November: %v", ledger.months)
				}
				ledger = &usageLedger{path: path}
			}
			checkArchivedHistory(t, path, tc.data)
		})
	}
}

func TestUsageRecoveryMergesSnapshotAndAppliesPendingOnce(t *testing.T) {
	path := filepath.Join(t.TempDir(), "traffic-usage.json")
	snapshot := []byte("{" + novemberCounters + "," + `"2026-12":{"All":{"up":6,"down":20},"Proxy":{"up":2,"down":7}}}`)
	writeHistoryFixture(t, path+usageSnapshotSuffix, snapshot)
	damaged := []byte(`{"2026-10":` + "\x00" + `,"2026-12":{"All":{"up":16,"down":2` + "\x00" + `0},"Proxy":{"up":4,"down":7}}}`)
	writeHistoryFixture(t, path, damaged)
	ledger := &usageLedger{path: path, pending: make(map[string]usageMonth)}
	dec := time.Date(2026, 12, 1, 0, 0, 1, 0, time.Local)
	ledger.observe(dec, usageCounters{Traffic{5, 10}, Traffic{1, 2}})
	for range 2 {
		for proxy, want := range map[bool]usageReport{
			false: {Traffic{21, 30}, Traffic{32, 43}},
			true:  {Traffic{5, 9}, Traffic{8, 14}},
		} {
			got, err := ledger.report("2026-12", proxy)
			if err != nil || got != want {
				t.Fatalf("proxy=%t: got %+v, %v; want %+v", proxy, got, err, want)
			}
		}
		if err := ledger.flush(); err != nil {
			t.Fatal(err)
		}
		ledger = &usageLedger{path: path}
	}
	checkArchivedHistory(t, path, damaged)
	// A later incident can recover the entire last successful checkpoint.
	zeros := make([]byte, 128)
	writeHistoryFixture(t, path, zeros)
	got, err := ledger.report("2026-12", false)
	if err != nil || got.Month != (Traffic{21, 30}) {
		t.Fatalf("snapshot recovery: %+v, %v", got, err)
	}
	archives, err := filepath.Glob(path + ".corrupt-*.bak")
	if err != nil || len(archives) != 2 {
		t.Fatalf("distinct damaged originals: %v, %v", archives, err)
	}
}

func TestUsageRecoveryKeepsOriginalAndPendingOnIOFailure(t *testing.T) {
	path := filepath.Join(t.TempDir(), "traffic-usage.json")
	original := []byte("\x00{" + novemberCounters + "}")
	writeHistoryFixture(t, path, original)
	snapshot := path + usageSnapshotSuffix
	if err := os.Mkdir(snapshot, 0700); err != nil {
		t.Fatal(err)
	}
	ledger := &usageLedger{path: path, pending: map[string]usageMonth{"2026-12": {usageCounters: usageCounters{All: Traffic{3, 4}}}}}
	if err := ledger.flush(); err == nil {
		t.Fatal("expected an unreadable snapshot to block destructive repair")
	}
	data, err := os.ReadFile(path)
	if err != nil || !bytes.Equal(data, original) || len(ledger.pending) == 0 {
		t.Fatalf("original or pending deltas lost: %v", err)
	}
	if err := os.Remove(snapshot); err != nil {
		t.Fatal(err)
	}
	if err := ledger.flush(); err != nil {
		t.Fatal(err)
	}
	checkArchivedHistory(t, path, original)

	// Force only the second publication to fail, after the primary has committed.
	if err := os.Remove(snapshot); err != nil {
		t.Fatal(err)
	}
	if err := os.Mkdir(snapshot, 0700); err != nil {
		t.Fatal(err)
	}
	ledger.pending["2026-12"] = usageMonth{usageCounters: usageCounters{All: Traffic{1, 2}}}
	if err := ledger.flush(); err == nil {
		t.Fatal("expected snapshot publication failure")
	}
	if err := os.Remove(snapshot); err != nil {
		t.Fatal(err)
	}
	if err := ledger.flush(); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(path); err != nil {
		t.Fatal(err)
	}
	report, err := (&usageLedger{path: path}).report("2026-12", false)
	if err != nil || report.Month != (Traffic{4, 6}) || report.Total != (Traffic{15, 19}) {
		t.Fatalf("reloaded snapshot after retry: %+v, %v", report, err)
	}
	data, err = os.ReadFile(path)
	if err != nil || !json.Valid(data) {
		t.Fatalf("missing primary was not restored: %v", err)
	}
}

func TestUsageArchiveFailureKeepsDamagedFile(t *testing.T) {
	path := filepath.Join(t.TempDir(), "traffic-usage.json")
	raw := []byte{0, 0, 0}
	writeHistoryFixture(t, path, raw)
	archive := fmt.Sprintf("%s.corrupt-%x.bak", path, sha256.Sum256(raw))
	if err := os.Mkdir(archive, 0700); err != nil {
		t.Fatal(err)
	}
	ledger := &usageLedger{path: path}
	if _, err := ledger.report("2026-12", false); err == nil {
		t.Fatal("expected failed archive to block replacement")
	}
	if data, err := os.ReadFile(path); err != nil || !bytes.Equal(data, raw) {
		t.Fatalf("damaged original changed after failed archive: %v", err)
	}
	if err := os.Remove(archive); err != nil {
		t.Fatal(err)
	}
	if got, err := ledger.report("2026-12", false); err != nil || got != (usageReport{}) {
		t.Fatalf("retry after archive failure: %+v, %v", got, err)
	}
	checkArchivedHistory(t, path, raw)
}

func TestUsageRecoveryCheckpointsEvenWithoutActiveSession(t *testing.T) {
	path := filepath.Join(t.TempDir(), "traffic-usage.json")
	writeHistoryFixture(t, path, []byte("\x00{"+novemberCounters+"}"))
	for range 2 {
		ledger := &usageLedger{path: path}
		got, err := ledger.report("2026-11", false)
		if err != nil || got.Month != (Traffic{11, 13}) {
			t.Fatalf("read after damage: %+v, %v", got, err)
		}
		// A read-only launch exits before the timer or a normal session flush.
		writeHistoryFixture(t, path, make([]byte, 64))
	}
}
