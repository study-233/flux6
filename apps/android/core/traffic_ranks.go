package core

import (
	"cmp"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

// The connection callback never waits for an on-disk checkpoint. Keep counters,
// not connections, until one sample after the manager drops a tracker.
type rankWatch struct {
	info     *statistic.TrackerInfo
	names    [3]string
	proxy    bool
	previous Traffic
	fresh    bool
}

const (
	maxRankNames   = 1000
	maxRankWatches = 16384
	rankPrefix     = "traffic-ranks-"
	rankPageSize   = 50
)

type rankDay struct {
	Groups  [3]map[string]usageCounters `json:"groups"`
	Limited bool                        `json:"limited,omitempty"`
}

func (day *rankDay) add(names [3]string, delta usageCounters) {
	for i, name := range names {
		if name == "" || len(name) > 512 {
			continue
		}
		group := day.Groups[i]
		if group == nil {
			group = make(map[string]usageCounters)
			day.Groups[i] = group
		}
		if _, known := group[name]; !known && len(group) >= maxRankNames {
			day.Limited = true
			continue
		}
		group[name] = group[name].add(delta)
	}
}

type rankStore struct {
	mu        sync.Mutex
	home      string
	keep      int
	today     string
	current   rankDay
	dirty     bool
	lastWrite time.Time
	saved     map[string]bool
	// Days which no longer change are read once per displayed range.
	archive   map[string]rankDay
	epoch     atomic.Uint64
	watchesMu sync.Mutex
	watches   map[string]*rankWatch
	dropped   bool
}

var usageRanks rankStore

// Internal DNS and chained proxy dials have trackers but do not contribute
// to the core's traffic totals.
func rankable(info *statistic.TrackerInfo) bool {
	return info.Metadata != nil && info.Metadata.Type != constant.INNER
}

func (r *rankStore) watch(t statistic.Tracker, existing bool) {
	epoch := r.epoch.Load()
	if epoch%2 == 0 {
		return
	}
	info := t.Info()
	if !rankable(info) {
		return
	}
	node := info.Chain.Last()
	item := &rankWatch{
		info:  info,
		names: [3]string{info.Metadata.Process, strings.ToLower(info.Metadata.Host), node},
		proxy: node != "" && !statistic.IsDirect(node),
		fresh: true,
	}
	if existing {
		item.previous = Traffic{info.UploadTotal.Load(), info.DownloadTotal.Load()}
	}
	r.watchesMu.Lock()
	defer r.watchesMu.Unlock()
	if epoch != r.epoch.Load() || r.watches[t.ID()] != nil {
		return
	}
	if len(r.watches) >= maxRankWatches {
		r.dropped = true
		return
	}
	r.watches[t.ID()] = item
}

func (r *rankStore) resetWatches(enable bool) {
	r.watchesMu.Lock()
	if r.epoch.Load()%2 != 0 {
		r.epoch.Add(1)
	}
	r.watches = make(map[string]*rankWatch)
	r.dropped = false
	if enable {
		r.epoch.Add(1)
	}
	r.watchesMu.Unlock()
	if enable {
		statistic.DefaultManager.Range(func(t statistic.Tracker) bool { r.watch(t, true); return true })
	}
}

func (r *rankStore) sample(open func(string) bool) {
	if r.keep == 0 {
		return
	}
	r.watchesMu.Lock()
	defer r.watchesMu.Unlock()
	if r.dropped {
		r.current.Limited = true
		r.dirty = true
		r.dropped = false
	}
	for id, w := range r.watches {
		closed := !w.fresh && !open(id)
		w.fresh = false
		info := w.info
		next := Traffic{info.UploadTotal.Load(), info.DownloadTotal.Load()}
		if next != w.previous {
			delta := usageCounters{All: Traffic{max(0, next.Up-w.previous.Up), max(0, next.Down-w.previous.Down)}}
			if w.proxy {
				delta.Proxy = delta.All
			}
			r.current.add(w.names, delta)
			r.dirty = true
			w.previous = next
		}
		if closed {
			delete(r.watches, id)
		}
	}
}

func readRankFile(home, name string, into any) error {
	path := filepath.Join(home, name)
	info, err := os.Lstat(path)
	if err != nil {
		return err
	}
	if !info.Mode().IsRegular() || info.Size() > 16<<20 {
		return errors.New("invalid ranking file")
	}
	f, err := os.OpenInRoot(home, name)
	if err != nil {
		return err
	}
	defer f.Close()
	actual, err := f.Stat()
	if err != nil || !os.SameFile(info, actual) {
		return errors.New("ranking file changed")
	}
	decoder := json.NewDecoder(f)
	if err := decoder.Decode(into); err != nil {
		return err
	}
	if decoder.Decode(new(any)) != io.EOF {
		return errors.New("trailing ranking data")
	}
	return nil
}

func (r *rankStore) init(home string, now time.Time) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.home == home {
		return
	}
	if r.dirty {
		if err := r.persist(now); err != nil {
			logError("save traffic ranks: %v", err)
		}
	}
	r.resetWatches(false)
	r.home = home
	r.keep = 0
	r.current = rankDay{}
	r.saved = make(map[string]bool)
	r.archive = make(map[string]rankDay)
	r.today = ""
	r.dirty = false
	var keep int
	settingErr := readRankFile(home, "traffic-ranking.json", &keep)
	if settingErr == nil && (keep == 7 || keep == 30) {
		r.keep = keep
	}
	files, err := os.ReadDir(home)
	if err != nil {
		logError("list ranking files: %v", err)
		return
	}
	for _, file := range files {
		name := file.Name()
		if file.IsDir() || !strings.HasPrefix(name, rankPrefix) || !strings.HasSuffix(name, ".json") {
			continue
		}
		key := strings.TrimSuffix(strings.TrimPrefix(name, rankPrefix), ".json")
		if _, err := time.Parse(time.DateOnly, key); err == nil {
			r.saved[key] = true
		}
	}
	if settingErr == nil && keep == 0 {
		// A previous shutdown may have interrupted erasure after the opt-out
		// preference was committed.
		if err := r.prune(now, true); err != nil {
			logError("erase disabled traffic ranks: %v", err)
		}
	} else if r.keep != 0 {
		if err := r.prepare(now); err != nil {
			logError("load traffic ranks: %v", err)
		}
	}
	r.resetWatches(r.keep != 0)
}

func (r *rankStore) persist(now time.Time) error {
	if !r.dirty {
		return nil
	}
	data, err := json.Marshal(r.current)
	if err != nil {
		return err
	}
	if err := writeUsageFile(filepath.Join(r.home, rankPrefix+r.today+".json"), data); err != nil {
		return err
	}
	r.saved[r.today] = true
	r.lastWrite = now
	r.dirty = false
	return nil
}

func (r *rankStore) prune(now time.Time, clearAll bool) error {
	cutoff := now.AddDate(0, 0, 1-r.keep).Format(time.DateOnly)
	var failures []error
	for key := range r.saved {
		if !clearAll && key >= cutoff {
			continue
		}
		err := os.Remove(filepath.Join(r.home, rankPrefix+key+".json"))
		if err != nil && !os.IsNotExist(err) {
			failures = append(failures, err)
			continue
		}
		delete(r.saved, key)
		delete(r.archive, key)
	}
	return errors.Join(failures...)
}

func (r *rankStore) prepare(now time.Time) error {
	key := now.Format(time.DateOnly)
	if key != r.today {
		if err := r.persist(now); err != nil {
			return err
		}
		if err := r.prune(now, false); err != nil {
			return err
		}
		var day rankDay
		if r.saved[key] {
			if err := readRankFile(r.home, rankPrefix+key+".json", &day); err != nil {
				return err
			}
		}
		r.today = key
		r.current = day
		delete(r.archive, key)
	}
	r.sample(func(id string) bool { return statistic.DefaultManager.Get(id) != nil })
	return nil
}

func (r *rankStore) checkpoint(now time.Time, force bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.keep == 0 {
		return
	}
	err := r.prepare(now)
	if err == nil && (force || now.Sub(r.lastWrite) >= time.Minute) {
		err = r.persist(now)
	}
	if err != nil {
		logError("save traffic ranks: %v", err)
	}
}

type rankRequest struct {
	Action    string `json:"action"`
	Keep      int    `json:"keep"`
	First     string `json:"first"`
	Days      int    `json:"days"`
	Group     int    `json:"group"`
	OnlyProxy bool   `json:"only-proxy"`
	Search    string `json:"search"`
	Page      int    `json:"page"`
	Name      string `json:"name"`
}

type rankResult struct {
	Rows    []usageRank     `json:"rows,omitempty"`
	More    bool            `json:"more,omitempty"`
	Limited bool            `json:"limited,omitempty"`
	Bars    []usageCounters `json:"bars,omitempty"`
	Sum     usageCounters   `json:"sum"`
}

func handleRanks(q rankRequest) (rankResult, error) {
	return usageRanks.handle(time.Now(), q)
}

func (r *rankStore) handle(now time.Time, q rankRequest) (rankResult, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	var out rankResult
	if r.home == "" {
		return out, errors.New("traffic ranks not initialized")
	}
	switch q.Action {
	case "keep":
		if q.Keep != 0 && q.Keep != 7 && q.Keep != 30 {
			return out, errors.New("invalid retention period")
		}
		if q.Keep == 0 || r.keep != q.Keep {
			if err := writeUsageFile(filepath.Join(r.home, "traffic-ranking.json"), []byte(fmt.Sprint(q.Keep))); err != nil {
				return out, err
			}
			previous := r.keep
			r.keep = q.Keep
			if q.Keep == 0 {
				r.resetWatches(false)
				r.current = rankDay{}
				r.dirty = false
			} else if previous == 0 {
				r.resetWatches(true)
			}
		}
		if err := r.prune(now, q.Keep == 0); err != nil {
			return out, err
		}
		if q.Keep > 0 {
			return out, r.prepare(now)
		}
		return out, nil
	case "clear":
		r.resetWatches(r.keep != 0)
		r.current = rankDay{}
		r.dirty = false
		return out, r.prune(now, true)
	case "list":
	default:
		return out, errors.New("invalid ranking action")
	}
	if q.Group < 0 || q.Group > 2 || q.Page < 0 || q.Page > 1000 {
		return out, errors.New("invalid ranking page")
	}
	if r.keep == 0 {
		return out, nil
	}
	if err := r.prepare(now); err != nil {
		return out, err
	}
	days, err := r.rangeDays(q.First, q.Days)
	if err != nil {
		return out, err
	}
	group := make(map[string]Traffic)
	search := strings.ToLower(strings.TrimSpace(q.Search))
	for _, day := range days {
		out.Limited = out.Limited || day.Limited
		if q.Name != "" {
			v := day.Groups[q.Group][q.Name]
			out.Bars = append(out.Bars, v)
			out.Sum = out.Sum.add(v)
			continue
		}
		for name, counts := range day.Groups[q.Group] {
			if search != "" && !strings.Contains(strings.ToLower(name), search) {
				continue
			}
			mergeTraffic(group, name, counts, q.OnlyProxy)
		}
	}
	for name, t := range group {
		out.Rows = append(out.Rows, usageRank{name, t})
	}
	slices.SortFunc(out.Rows, func(a, b usageRank) int {
		if c := cmp.Compare(b.Up+b.Down, a.Up+a.Down); c != 0 {
			return c
		}
		return cmp.Compare(a.Name, b.Name)
	})
	start := min(q.Page*rankPageSize, len(out.Rows))
	end := min(start+rankPageSize, len(out.Rows))
	out.More = end < len(out.Rows)
	out.Rows = out.Rows[start:end]
	return out, nil
}

func mergeTraffic(group map[string]Traffic, name string, v usageCounters, proxy bool) {
	t := v.All
	if proxy {
		t = v.Proxy
	}
	if t.Up+t.Down <= 0 {
		return
	}
	old := group[name]
	group[name] = Traffic{old.Up + t.Up, old.Down + t.Down}
}

func (r *rankStore) rangeDays(first string, count int) ([]rankDay, error) {
	date, err := time.Parse(time.DateOnly, first)
	if err != nil || count < 1 || count > 31 {
		return nil, errors.New("invalid ranking range")
	}
	days := make([]rankDay, count)
	for i := range count {
		key := date.AddDate(0, 0, i).Format(time.DateOnly)
		if key == r.today {
			days[i] = r.current
			continue
		}
		if !r.saved[key] {
			continue
		}
		if day, ok := r.archive[key]; ok {
			days[i] = day
			continue
		}
		var day rankDay
		if err := readRankFile(r.home, rankPrefix+key+".json", &day); err != nil {
			return nil, err
		}
		r.archive[key] = day
		days[i] = day
	}
	return days, nil
}

func (r *rankStore) populate(now time.Time, t *usageTimeline, q usageQuery) {
	r.mu.Lock()
	defer r.mu.Unlock()
	t.Keep = r.keep
	if r.keep == 0 {
		if q.Offset == 0 {
			t.Ranks = activeUsage(q.OnlyProxy)
		}
		return
	}
	if err := r.prepare(now); err != nil {
		t.RankError = true
		return
	}
	count := len(t.Bars)
	if q.Period == "day" {
		count = 1
	}
	days, err := r.rangeDays(t.First, count)
	if err != nil {
		t.RankError = true
		return
	}
	for i := range 3 {
		group := make(map[string]Traffic)
		for _, day := range days {
			t.Limited = t.Limited || day.Limited
			for name, v := range day.Groups[i] {
				mergeTraffic(group, name, v, q.OnlyProxy)
			}
		}
		t.Ranks = append(t.Ranks, topUsage(group))
	}
}
