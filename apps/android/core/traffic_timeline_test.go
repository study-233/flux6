package core

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestUsageTimelineLegacyAndPending(t *testing.T) {
	path := filepath.Join(t.TempDir(), "traffic-usage.json")
	writeHistoryFixture(t, path, []byte("{"+novemberCounters+"}"))
	l := usageLedger{path: path, pending: make(map[string]usageMonth)}
	now := time.Date(2026, 11, 30, 23, 59, 0, 0, time.FixedZone("local", 8*3600))
	first := usageCounters{Traffic{100, 300}, Traffic{50, 200}}
	next := usageCounters{Traffic{20, 80}, Traffic{10, 60}}
	l.observe(now, first)
	l.observe(now.Add(2*time.Minute), first.add(next))
	if err := l.load(); err != nil {
		t.Fatal(err)
	}
	check := func(period string, offset int, firstDate string, index, count int, want usageCounters, total Traffic) {
		t.Helper()
		v, err := l.timeline(now.Add(2*time.Minute), usageQuery{Period: period, Offset: offset})
		if err != nil || v.First != firstDate || len(v.Bars) != count || v.Bars[index] != want || v.Sum.All != total {
			t.Fatalf("%s: %+v, %v", period, v, err)
		}
	}
	for i := 0; i < 2; i++ {
		check("recent", 0, "2026-11-25", 6, 7, next, first.add(next).All)
		check("day", 1, "2026-11-30", 23, 24, first, first.All)
		check("week", 0, "2026-11-30", 0, 7, first, first.add(next).All)
		check("month", 1, "2026-11-01", 29, 30, first, Traffic{111, 313})
		if err := l.flush(); err != nil {
			t.Fatal(err)
		}
		l = usageLedger{path: path, pending: make(map[string]usageMonth)}
		if err := l.load(); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.WriteFile(path, []byte("broken"), 0600); err != nil {
		t.Fatal(err)
	}
	l.months = nil
	if err := l.load(); err != nil {
		t.Fatal(err)
	}
	check("day", 1, "2026-11-30", 23, 24, first, first.All)
	l.observe(now.AddDate(0, 2, 0), first)
	if err := l.flush(); err != nil {
		t.Fatal(err)
	}
	if v := l.months["2026-11"]; v.Hours != nil || v.All != (Traffic{111, 313}) {
		t.Fatal(v)
	}
}

func TestUsageWireAndRanking(t *testing.T) {
	report := usageReport{Traffic{5, 7}, Traffic{10, 23}}
	plain, _ := json.Marshal(usageResult{usageReport: report})
	legacy, _ := json.Marshal(report)
	if string(plain) != string(legacy) {
		t.Fatalf("legacy response: %s", plain)
	}
	ranks := topUsage(map[string]Traffic{"a": {Up: 8}, "b": {Down: 8}, "c": {Up: 10}, "d": {Down: 2}, "e": {Down: 3}, "f": {Up: 5, Down: 8}})
	if len(ranks) != 5 || ranks[0].Name != "f" || ranks[2].Name != "a" || ranks[4].Name != "e" {
		t.Fatal(ranks)
	}
}
