package core

import (
	"fmt"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/metacubex/mihomo/constant"
)

func TestRankingDisabledShortLivedAndRestart(t *testing.T) {
	home := t.TempDir()
	now := time.Date(2026, 12, 7, 10, 0, 0, 0, time.Local)
	var r rankStore
	r.init(home, now)
	tracker := namedPipeTracker(t, "Reader", "News.TEST")
	tracker.Info().UploadTotal.Add(50)
	r.watch(tracker, false)
	r.checkpoint(now, true)
	if files, _ := os.ReadDir(home); len(files) > 0 || len(r.watches) != 0 {
		t.Fatal("recording before opt-in")
	}
	if _, err := r.handle(now, rankRequest{Action: "keep", Keep: 7}); err != nil {
		t.Fatal(err)
	}
	tracker.Info().UploadTotal.Add(24)
	tracker.Info().DownloadTotal.Add(18)
	_ = tracker.Close()
	r.checkpoint(now, true)
	r.checkpoint(now, true)
	if len(r.watches) != 0 {
		t.Fatal("closed tracker retained")
	}
	var loaded rankStore
	loaded.init(home, now)
	q := rankRequest{Action: "list", First: "2026-12-07", Days: 7, Group: 1, Search: "NEWS"}
	out, err := loaded.handle(now, q)
	if err != nil || len(out.Rows) != 1 || out.Rows[0].Name != "news.test" || out.Rows[0].Traffic != (Traffic{24, 18}) {
		t.Fatalf("unexpected ranking %+v %v", out, err)
	}
	tomorrow := now.AddDate(0, 0, 1)
	loaded.checkpoint(tomorrow, true)
	loaded.current.add([3]string{"Reader", "news.test", "node"}, usageCounters{All: Traffic{2, 4}, Proxy: Traffic{1, 3}})
	loaded.dirty = true
	q.Name = "news.test"
	out, err = loaded.handle(tomorrow, q)
	if err != nil || len(out.Bars) != 7 || out.Bars[1].Proxy != (Traffic{1, 3}) || out.Sum.All != (Traffic{26, 22}) {
		t.Fatalf("detail %+v %v", out, err)
	}
	loaded.checkpoint(now.AddDate(0, 0, 7), true)
	if _, err := os.Stat(filepath.Join(home, "traffic-ranks-2026-12-07.json")); !os.IsNotExist(err) {
		t.Fatal("expired file")
	}
	if _, err := loaded.handle(now.AddDate(0, 0, 7), rankRequest{Action: "clear"}); err != nil || len(loaded.saved) != 0 || loaded.keep != 7 {
		t.Fatal("clear", err)
	}
	if _, err := loaded.handle(now, rankRequest{Action: "keep", Keep: 0}); err != nil || loaded.epoch.Load()%2 != 0 {
		t.Fatal("disable", err)
	}
}

func TestAppRanksCombineConnectionsButKeepOnlyOptedInBytes(t *testing.T) {
	withProbeProxies(t, "DIRECT")
	now := time.Now()
	first := namedPipeTracker(t, "Reader", "one.test")
	second := namedPipeTracker(t, "Reader", "two.test")
	unknown := namedPipeTracker(t, "", "other.test")
	first.Info().DownloadTotal.Add(70)
	var r rankStore
	r.init(t.TempDir(), now)
	if _, err := r.handle(now, rankRequest{Action: "keep", Keep: 7}); err != nil {
		t.Fatal(err)
	}
	first.Info().DownloadTotal.Add(30)
	second.Info().UploadTotal.Add(20)
	unknown.Info().DownloadTotal.Add(500)
	if rows := activeUsage(false)[0]; len(rows) != 1 || rows[0] != (usageRank{"Reader", Traffic{20, 100}}) {
		t.Fatalf("live apps = %+v", rows)
	}
	_ = first.Close()
	_ = second.Close()
	r.checkpoint(now, true)
	var restored rankStore
	restored.init(r.home, now)
	report := usageTimeline{First: now.Format(time.DateOnly)}
	restored.populate(now, &report, usageQuery{Period: "day"})
	if report.RankError || len(report.Ranks) != 3 {
		t.Fatalf("missing historical ranks: %+v", report)
	}
	if rows := report.Ranks[0]; len(rows) != 1 || rows[0] != (usageRank{"Reader", Traffic{20, 30}}) {
		t.Fatalf("historical apps = %+v", rows)
	}
	if len(report.Ranks[1]) != 3 {
		t.Fatalf("unknown app's domain missing: %+v", report.Ranks[1])
	}
	proxied := usageTimeline{First: report.First}
	restored.populate(now, &proxied, usageQuery{Period: "day", OnlyProxy: true})
	if proxied.RankError || len(proxied.Ranks) != 3 || len(proxied.Ranks[0]) != 0 {
		t.Fatalf("proxy-only ranks: %+v", proxied)
	}
}

func TestRankingPagesProxyAndEraseDuringTransfer(t *testing.T) {
	now := time.Now()
	var r rankStore
	r.init(t.TempDir(), now)
	if _, err := r.handle(now, rankRequest{Action: "keep", Keep: 30}); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < maxRankNames+1; i++ {
		r.current.add([3]string{"", fmt.Sprintf("%04d.example", i), ""}, usageCounters{All: Traffic{1, 2}, Proxy: Traffic{0, int64(i % 3)}})
	}
	q := rankRequest{Action: "list", First: now.Format(time.DateOnly), Days: 1, Group: 1, OnlyProxy: true}
	first, err := r.handle(now, q)
	if err != nil || len(first.Rows) != rankPageSize || first.Rows[0].Name != "0002.example" || !first.More || !first.Limited {
		t.Fatalf("first page %+v %v", first, err)
	}
	q.Page = 1
	second, err := r.handle(now, q)
	if err != nil || len(second.Rows) == 0 || second.Rows[0].Name != "0152.example" {
		t.Fatalf("second page %+v %v", second, err)
	}
	tracker := namedPipeTracker(t, "Reading", "")
	tracker.Info().UploadTotal.Add(100)
	if _, err := r.handle(now, rankRequest{Action: "clear"}); err != nil {
		t.Fatal(err)
	}
	tracker.Info().UploadTotal.Add(7)
	r.checkpoint(now, true)
	if r.current.Groups[0]["Reading"].All.Up != 7 {
		t.Fatal("bytes before clear counted")
	}
	if _, err := r.handle(now, rankRequest{Action: "keep", Keep: 0}); err != nil {
		t.Fatal(err)
	}
	var again rankStore
	again.init(r.home, now)
	if len(again.saved) != 0 || again.keep != 0 {
		t.Fatal("names survived opt-out")
	}
}

func TestRankingIgnoresInternalDials(t *testing.T) {
	now := time.Now()
	var r rankStore
	r.init(t.TempDir(), now)
	tracker := pipeTrackerWithMetadata(t, &constant.Metadata{Type: constant.INNER, Host: "internal.test"})
	if _, err := r.handle(now, rankRequest{Action: "keep", Keep: 7}); err != nil {
		t.Fatal(err)
	}
	tracker.Info().DownloadTotal.Add(42)
	r.checkpoint(now, true)
	if len(r.current.Groups[1]) != 0 {
		t.Fatal("internal connection persisted")
	}
	for _, row := range activeUsage(false)[1] {
		if row.Name == "internal.test" {
			t.Fatal("internal connection shown in live ranking")
		}
	}
}

func TestRankingInterruptedOptOut(t *testing.T) {
	now := time.Now()
	home := t.TempDir()
	setting := filepath.Join(home, "traffic-ranking.json")
	day := filepath.Join(home, rankPrefix+now.Format(time.DateOnly)+".json")
	if err := os.WriteFile(day, []byte("{}"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(setting, []byte("7 invalid"), 0600); err != nil {
		t.Fatal(err)
	}
	var damaged rankStore
	damaged.init(home, now)
	if damaged.keep != 0 || damaged.epoch.Load()%2 != 0 {
		t.Fatal("damaged setting enabled recording")
	}
	if _, err := os.Stat(day); err != nil {
		t.Fatal("damaged setting should not erase history")
	}
	if err := os.WriteFile(setting, []byte("0"), 0600); err != nil {
		t.Fatal(err)
	}
	var disabled rankStore
	disabled.init(home, now)
	if _, err := os.Stat(day); !os.IsNotExist(err) {
		t.Fatal("opt-out did not finish erasing history")
	}
}
