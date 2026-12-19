package core

import (
	"errors"
	"maps"
	"slices"
	"strings"
	"time"

	"github.com/metacubex/mihomo/tunnel/statistic"
)

// Hours are local wall-clock slots. Old clients can still read All and Proxy.
type usageMonth struct {
	usageCounters
	Hours usageHours `json:"hours,omitempty"`
}

func (m usageMonth) combine(other usageMonth, op func(usageCounters, usageCounters) usageCounters) usageMonth {
	m.usageCounters = op(m.usageCounters, other.usageCounters)
	if len(other.Hours) == 0 {
		return m
	}
	// A failed publication must leave the original and its pending deltas intact.
	m.Hours = maps.Clone(m.Hours)
	if m.Hours == nil {
		m.Hours = make(usageHours)
	}
	for k, c := range other.Hours {
		m.Hours[k] = op(m.Hours[k], c)
	}
	return m
}

type usageQuery struct {
	OnlyProxy bool   `json:"only-proxy"`
	Period    string `json:"period"`
	Offset    int    `json:"offset"`
}

type usageResult struct {
	usageReport
	Timeline *usageTimeline `json:"timeline,omitempty"`
}

type usageTimeline struct {
	Keep      int             `json:"keep"`
	Limited   bool            `json:"limited,omitempty"`
	RankError bool            `json:"rankError,omitempty"`
	First     string          `json:"first"`
	Earlier   bool            `json:"earlier"`
	Bars      []usageCounters `json:"bars"`
	Sum       usageCounters   `json:"sum"`
	Ranks     [][]usageRank   `json:"ranks,omitempty"`
}

func handleGetUsage(q usageQuery) (usageResult, error) {
	result, err := trafficUsage.snapshot(q)
	if err == nil && result.Timeline != nil && q.Period != "recent" {
		usageRanks.populate(time.Now(), result.Timeline, q)
	}
	return result, err
}

func (l *usageLedger) snapshot(q usageQuery) (usageResult, error) {
	l.mu.Lock()
	defer l.mu.Unlock()
	now := time.Now()
	l.observe(now, readUsageCounters())
	report, err := l.report(now.Format("2006-01"), q.OnlyProxy)
	if err != nil || q.Period == "" {
		return usageResult{usageReport: report}, err
	}
	timeline, err := l.timeline(now, q)
	return usageResult{report, timeline}, err
}

func (l *usageLedger) timeline(now time.Time, q usageQuery) (*usageTimeline, error) {
	if q.Offset < 0 || q.Offset > 62 {
		return nil, errors.New("invalid usage offset")
	}
	// UTC here is a calendar calculator. Local days can be 23 or 25 hours long.
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	first := today
	count := 7
	switch q.Period {
	case "recent":
		first = today.AddDate(0, 0, -6)
	case "day":
		first = today.AddDate(0, 0, -q.Offset)
		count = 24
	case "week":
		first = today.AddDate(0, 0, -(int(today.Weekday())+6)%7-7*q.Offset)
	case "month":
		first = today.AddDate(0, -q.Offset, 1-today.Day())
		count = first.AddDate(0, 1, -1).Day()
	default:
		return nil, errors.New("invalid usage period")
	}
	cutoff := today.AddDate(0, -1, 1-today.Day())
	result := &usageTimeline{First: first.Format(time.DateOnly), Earlier: first.After(cutoff), Bars: make([]usageCounters, count)}
	for i := range count {
		day := first.AddDate(0, 0, i)
		start, end := 0, 24
		if q.Period == "day" {
			day = first
			start, end = i, i+1
		}
		month := day.Format("2006-01")
		for h := start; h < end; h++ {
			slot := (day.Day()-1)*24 + h
			result.Bars[i] = result.Bars[i].add(l.months[month].Hours[slot]).add(l.pending[month].Hours[slot])
		}
		result.Sum = result.Sum.add(result.Bars[i])
	}
	if q.Period == "month" {
		key := first.Format("2006-01")
		result.Sum = l.months[key].add(l.pending[key].usageCounters)
	}
	return result, nil
}

type usageRank struct {
	Name string `json:"name"`
	Traffic
}

// Names never enter the history file. This is a snapshot of open connections.
func activeUsage(onlyProxy bool) [][]usageRank {
	groups := [3]map[string]Traffic{{}, {}, {}}
	direct := make(map[string]bool)
	statistic.DefaultManager.Range(func(t statistic.Tracker) bool {
		info := t.Info()
		node := info.Chain.Last()
		if !rankable(info) {
			return true
		}
		up, down := info.UploadTotal.Load(), info.DownloadTotal.Load()
		if up == 0 && down == 0 {
			return true
		}
		if onlyProxy {
			// The provider lookup takes a lock. Check each outbound once per sample.
			if _, known := direct[node]; !known {
				direct[node] = node == "" || statistic.IsDirect(node)
			}
			if direct[node] {
				return true
			}
		}
		for i, name := range []string{info.Metadata.Process, strings.ToLower(info.Metadata.Host), node} {
			if name == "" || len(name) > 512 {
				continue
			}
			v := groups[i][name]
			groups[i][name] = Traffic{v.Up + up, v.Down + down}
		}
		return true
	})
	ranks := make([][]usageRank, len(groups))
	for i, group := range groups {
		ranks[i] = topUsage(group)
	}
	return ranks
}

func topUsage(group map[string]Traffic) []usageRank {
	top := make([]usageRank, 0, 6)
	for name, t := range group {
		j := 0
		for j < len(top) && (top[j].Up+top[j].Down > t.Up+t.Down || (top[j].Up+top[j].Down == t.Up+t.Down && top[j].Name < name)) {
			j++
		}
		if j < 5 {
			top = slices.Insert(top, j, usageRank{name, t})
			top = top[:min(len(top), 5)]
		}
	}
	return top
}
