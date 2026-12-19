package core

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"time"

	"github.com/metacubex/mihomo/log"
)

const usageSnapshotSuffix = ".last-good"

type usageHours map[int]usageCounters

// Both history copies are checkpointed frequently. Only nonempty hours need
// space, and their four byte counts need no repeated field names on disk.
func (hours usageHours) MarshalJSON() ([]byte, error) {
	compact := make(map[int][4]int64, len(hours))
	for slot, v := range hours {
		compact[slot] = [4]int64{v.All.Up, v.All.Down, v.Proxy.Up, v.Proxy.Down}
	}
	return json.Marshal(compact)
}

// The primary and snapshot contain absolute monthly totals. A surviving counter
// can be newer in either copy, but adding copies would count the same bytes twice.
func (c usageCounters) merge(other usageCounters) usageCounters {
	return usageCounters{
		All:   Traffic{Up: max(c.All.Up, other.All.Up), Down: max(c.All.Down, other.All.Down)},
		Proxy: Traffic{Up: max(c.Proxy.Up, other.Proxy.Up), Down: max(c.Proxy.Down, other.Proxy.Down)},
	}
}

func loadUsageHistory(path string) (map[string]usageMonth, bool, error) {
	months, damaged, err := readUsageHistory(path)
	if err != nil || (months != nil && !damaged) {
		return months, false, err
	}
	snapshot, _, err := readUsageHistory(path + usageSnapshotSuffix)
	if err != nil {
		return nil, false, err
	}
	if months == nil {
		months = make(map[string]usageMonth)
		if snapshot == nil {
			return months, false, nil
		}
	}
	for month, counters := range snapshot {
		months[month] = months[month].combine(counters, usageCounters.merge)
	}
	data, err := json.Marshal(months)
	if err == nil {
		err = writeUsageFile(path, data)
	}
	return months, true, err
}

func readUsageHistory(path string) (months map[string]usageMonth, damaged bool, err error) {
	info, err := os.Lstat(path)
	if errors.Is(err, os.ErrNotExist) {
		return nil, false, nil
	}
	if err != nil {
		return nil, false, err
	}
	// An elevated desktop core must not copy a link target into a backup.
	if !info.Mode().IsRegular() {
		return nil, false, fmt.Errorf("expected a regular traffic history file at %s", path)
	}
	file, err := os.OpenInRoot(filepath.Dir(path), filepath.Base(path))
	if err != nil {
		return nil, false, err
	}
	defer file.Close()
	opened, err := file.Stat()
	if err != nil {
		return nil, false, err
	}
	if !os.SameFile(info, opened) {
		return nil, false, fmt.Errorf("traffic history changed while opening %s", path)
	}
	data, err := io.ReadAll(file)
	if err != nil {
		return nil, false, err
	}
	if months, ok := decodeUsageHistory(data); ok {
		return months, false, nil
	}

	// A failed repair can be retried on every poll. The same damaged bytes
	// always go to the same archive, while a different incident keeps its own.
	archive := fmt.Sprintf("%s.corrupt-%x.bak", path, sha256.Sum256(data))
	if err := writeUsageFile(archive, data); err != nil {
		return nil, false, fmt.Errorf("back up damaged traffic history: %w", err)
	}
	months = salvageUsageHistory(data)
	log.Warnln("Damaged traffic history backed up to %s; recovered counters for %d months", filepath.Base(archive), len(months))
	return months, true, nil
}

func writeUsageFile(path string, data []byte) error {
	file, err := os.CreateTemp(filepath.Dir(path), ".traffic-*.tmp")
	if err != nil {
		return err
	}
	defer os.Remove(file.Name())
	if _, err = file.Write(data); err == nil {
		// Close alone can publish a replacement whose data is still in the OS cache.
		err = file.Sync()
	}
	if closeErr := file.Close(); err == nil {
		err = closeErr
	}
	if err != nil {
		return err
	}
	return os.Rename(file.Name(), path)
}

func decodeUsageHistory(data []byte) (map[string]usageMonth, bool) {
	type directions struct{ Up, Down *int64 }
	var stored map[string]struct {
		All, Proxy directions
		Hours      map[int][]int64
	}
	if json.Unmarshal(data, &stored) != nil || stored == nil {
		return nil, false
	}
	months := make(map[string]usageMonth, len(stored))
	for key, c := range stored {
		month, err := time.Parse("2006-01", key)
		if err != nil {
			return nil, false
		}
		for _, n := range []*int64{c.All.Up, c.All.Down, c.Proxy.Up, c.Proxy.Down} {
			if n == nil || *n < 0 {
				return nil, false
			}
		}
		var hours usageHours
		if len(c.Hours) > 0 {
			hours = make(usageHours, len(c.Hours))
		}
		limit := month.AddDate(0, 1, -1).Day() * 24
		for slot, v := range c.Hours {
			if slot < 0 || slot >= limit || len(v) != 4 || min(v[0], v[1], v[2], v[3]) < 0 {
				return nil, false
			}
			hours[slot] = usageCounters{Traffic{v[0], v[1]}, Traffic{v[2], v[3]}}
		}
		months[key] = usageMonth{Hours: hours, usageCounters: usageCounters{
			All:   Traffic{Up: *c.All.Up, Down: *c.All.Down},
			Proxy: Traffic{Up: *c.Proxy.Up, Down: *c.Proxy.Down},
		}}
	}
	return months, true
}

// The persisted schema is ASCII. Accept a Windows UTF-16 copy only when its
// entire padding lane is zero and the decoded document has the original schema.
func decodeWideUsageHistory(data []byte) (map[string]usageMonth, bool) {
	data = bytes.TrimPrefix(bytes.TrimPrefix(data, []byte{0xff, 0xfe}), []byte{0xfe, 0xff})
	if len(data) < 2 || len(data)%2 != 0 || (data[0] == 0) == (data[1] == 0) {
		return nil, false
	}
	padding := 0
	if data[1] == 0 {
		padding = 1
	}
	for i := padding; i < len(data); i += 2 {
		if data[i] != 0 {
			return nil, false
		}
	}
	text := make([]byte, len(data)/2)
	for i := range text {
		text[i] = data[2*i+1-padding]
	}
	return decodeUsageHistory(text)
}

var (
	usageMonthKey    = regexp.MustCompile(`"([0-9]{4}-[0-9]{2})"[\s\x00]*:[\s\x00]*\{`)
	usageToken       = regexp.MustCompile(`"(?:[^"\\]|\\.)*"|[][{}]`)
	usageObjectValue = regexp.MustCompile(`^[\s\x00]*:[\s\x00]*\{`)
	usageCountValue  = regexp.MustCompile(`^\s*:\s*(0|[1-9][0-9]*)\s*[,}]`)
)

// A decoder stops at the first bad byte. Each month header lets us resume
// at a known boundary, even if the previous entry lost its closing brace.
func salvageUsageHistory(data []byte) map[string]usageMonth {
	if months, ok := decodeWideUsageHistory(data); ok {
		return months
	}
	months := make(map[string]usageMonth)
	entries := usageMonthKey.FindAllSubmatchIndex(data, -1)
	for i, entry := range entries {
		key := string(data[entry[2]:entry[3]])
		if _, err := time.Parse("2006-01", key); err != nil {
			continue
		}
		end := len(data)
		if i+1 < len(entries) {
			end = entries[i+1][0]
		}
		if counts, found := salvageUsageMonth(data[entry[1]:end]); found {
			months[key] = months[key].combine(usageMonth{usageCounters: counts}, usageCounters.merge)
		}
	}
	return months
}

func salvageUsageMonth(body []byte) (counts usageCounters, found bool) {
	depth := 1 // the month header consumed the opening brace
	var series *Traffic
	for _, span := range usageToken.FindAllIndex(body, -1) {
		token := string(body[span[0]:span[1]])
		switch token {
		case "{", "[":
			depth++
		case "}", "]":
			depth--
			if depth == 0 {
				return
			}
			if depth == 1 {
				series = nil
			}
		default:
			value := body[span[1]:]
			if depth == 1 {
				series = nil
				if usageObjectValue.Match(value) {
					switch token {
					case `"All"`:
						series = &counts.All
					case `"Proxy"`:
						series = &counts.Proxy
					}
				}
			}
			if depth != 2 || series == nil || (token != `"up"` && token != `"down"`) {
				continue
			}
			// Removing a NUL could join digits, and EOF could cut a number
			// short. Trust only an integer with its original JSON delimiter.
			match := usageCountValue.FindSubmatch(value)
			if match == nil {
				continue
			}
			n, err := strconv.ParseInt(string(match[1]), 10, 64)
			if err != nil {
				continue
			}
			if token == `"up"` {
				series.Up = max(series.Up, n)
			} else {
				series.Down = max(series.Down, n)
			}
			found = true
		}
	}
	return
}
