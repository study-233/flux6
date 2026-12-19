package core

import (
	"encoding/json"
	"errors"
	"fmt"
	"maps"
	"path/filepath"
	"sync"
	"time"

	"github.com/metacubex/mihomo/tunnel/statistic"
)

// Both accounting modes are kept so changing "only proxy traffic" never
// subtracts one series from the other or changes historical measurements.
type usageCounters struct {
	All   Traffic
	Proxy Traffic
}

func readUsageCounters() usageCounters {
	return usageCounters{handleGetTotalTraffic(TrafficParams{}), handleGetTotalTraffic(TrafficParams{OnlyProxy: true})}
}

func (c usageCounters) add(other usageCounters) usageCounters {
	return usageCounters{
		Traffic{c.All.Up + other.All.Up, c.All.Down + other.All.Down},
		Traffic{c.Proxy.Up + other.Proxy.Up, c.Proxy.Down + other.Proxy.Down},
	}
}

func (c usageCounters) since(prev usageCounters) usageCounters {
	return usageCounters{
		Traffic{c.All.Up - prev.All.Up, c.All.Down - prev.All.Down},
		Traffic{c.Proxy.Up - prev.Proxy.Up, c.Proxy.Down - prev.Proxy.Down},
	}
}

type usageReport struct {
	Month Traffic `json:"month"`
	Total Traffic `json:"total"`
}

type usageLedger struct {
	mu          sync.Mutex
	path        string
	previous    usageCounters
	months      map[string]usageMonth
	pending     map[string]usageMonth
	timer       *time.Timer
	snapshotDue bool
}

var trafficUsage usageLedger

func (l *usageLedger) init(home string) {
	l.mu.Lock()
	defer l.mu.Unlock()
	path := filepath.Join(home, "traffic-usage.json")
	if path == l.path {
		return
	}
	l.path = path
	l.months = nil
	l.snapshotDue = false
	l.pending = make(map[string]usageMonth)
	l.previous = readUsageCounters()
}

func (l *usageLedger) observe(now time.Time, counters usageCounters) {
	if l.path == "" {
		return
	}
	delta := counters.since(l.previous)
	l.previous = counters
	if delta != (usageCounters{}) {
		month := now.Format("2006-01")
		m := l.pending[month]
		m.usageCounters = m.add(delta)
		if m.Hours == nil {
			m.Hours = make(usageHours)
		}
		slot := (now.Day()-1)*24 + now.Hour()
		m.Hours[slot] = m.Hours[slot].add(delta)
		l.pending[month] = m
	}
}

func (l *usageLedger) load() error {
	if l.months != nil {
		return nil
	}
	if l.path == "" {
		return errors.New("traffic history is not initialized")
	}
	months, repaired, err := loadUsageHistory(l.path)
	if err != nil {
		return err
	}
	l.months = months
	l.snapshotDue = repaired
	return nil
}

func (l *usageLedger) flush() error {
	if len(l.pending) == 0 && !l.snapshotDue {
		return nil
	}
	if err := l.load(); err != nil {
		return err
	}
	next := maps.Clone(l.months)
	for month, c := range l.pending {
		next[month] = next[month].combine(c, usageCounters.add)
	}
	// Keep the current and previous calendar month in detail. Older
	// totals remain authoritative even when no hourly breakdown exists.
	var latest string
	for key, month := range next {
		if len(month.Hours) > 0 && key > latest {
			latest = key
		}
	}
	if t, err := time.Parse("2006-01", latest); err == nil {
		cutoff := t.AddDate(0, -1, 0).Format("2006-01")
		for key, month := range next {
			if key < cutoff && month.Hours != nil {
				month.Hours = nil
				next[key] = month
			}
		}
	}
	data, err := json.Marshal(next)
	if err != nil {
		return err
	}
	if len(l.pending) != 0 {
		if err := writeUsageFile(l.path, data); err != nil {
			return err
		}
		l.months = next
		clear(l.pending)
	}
	// The primary already includes these deltas even if the snapshot needs a retry.
	l.snapshotDue = true
	if err := writeUsageFile(l.path+usageSnapshotSuffix, data); err != nil {
		return fmt.Errorf("save traffic snapshot: %w", err)
	}
	l.snapshotDue = false
	return nil
}

func (l *usageLedger) checkpoint() {
	now := time.Now()
	l.observe(now, readUsageCounters())
	usageRanks.checkpoint(now, !isRunning.Load())
	if err := l.flush(); err != nil {
		logError("save traffic usage: %v", err)
	}
}

func (l *usageLedger) resetSession() {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.checkpoint()
	statistic.DefaultManager.ResetStatistic()
	l.previous = usageCounters{}
}

func (l *usageLedger) syncWithCore() {
	l.mu.Lock()
	defer l.mu.Unlock()
	if !isRunning.Load() {
		if l.timer != nil {
			l.timer.Stop()
			l.timer = nil
		}
		l.checkpoint()
		return
	}
	if l.timer != nil {
		return
	}
	const interval = 15 * time.Second
	var timer *time.Timer
	timer = time.AfterFunc(interval, func() {
		l.mu.Lock()
		defer l.mu.Unlock()
		if l.timer != timer {
			return
		}
		l.checkpoint()
		timer.Reset(interval)
	})
	l.timer = timer
}

func (l *usageLedger) report(month string, onlyProxy bool) (usageReport, error) {
	if err := l.load(); err != nil {
		return usageReport{}, err
	}
	// A read may be the only operation before exit, with no running session
	// to checkpoint counters rescued from a newer, damaged primary.
	if l.snapshotDue {
		if err := l.flush(); err != nil {
			logError("save recovered traffic usage: %v", err)
		}
	}
	var r usageReport
	for _, counts := range []map[string]usageMonth{l.months, l.pending} {
		for key, value := range counts {
			t := value.All
			if onlyProxy {
				t = value.Proxy
			}
			r.Total.Up += t.Up
			r.Total.Down += t.Down
			if key == month {
				r.Month.Up += t.Up
				r.Month.Down += t.Down
			}
		}
	}
	return r, nil
}
