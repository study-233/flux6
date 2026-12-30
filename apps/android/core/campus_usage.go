package core

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"

	"github.com/metacubex/mihomo/component/dialer"
)

const campusPortal = "http://202.204.48.66"

var errCampusUsage = errors.New("campus usage unavailable")

type campusUsage struct {
	AccountKey string      `json:"accountKey"`
	IPv4MB     json.Number `json:"ipv4MB"`
	IPv6MB     json.Number `json:"ipv6MB"`
	Fen        *int64      `json:"balanceFen"`
}

func currentCampusUsage() (*campusUsage, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	// Use the core's physical-network dialer also when its VPN is active.
	transport := &http.Transport{DialContext: dialer.NewDialer().DialContext}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport, CheckRedirect: func(*http.Request, []*http.Request) error {
		return http.ErrUseLastResponse
	}}
	return readCampusUsage(ctx, client)
}

func readCampusUsage(ctx context.Context, client *http.Client) (*campusUsage, error) {
	var status struct {
		Result json.RawMessage
		UID    json.RawMessage
		Fsele  json.RawMessage
		Fee    json.RawMessage
	}
	err := campusJSON(ctx, client, campusPortal+"/drcom/chkstatus?callback=dr1003", &status)
	if err != nil {
		return nil, err
	}
	result := campusText(status.Result)
	if result == "0" {
		return nil, nil
	}
	account := campusText(status.UID)
	if result != "1" || account == "" {
		return nil, errCampusUsage
	}

	// The success page gets both MB totals from this account lookup. The
	// counters in chkstatus have different meanings, particularly for IPv6.
	query := url.Values{"account": {account}, "callback": {"dr1003"}}
	var flow struct {
		Result json.RawMessage
		Data   struct{ V4, V6 json.RawMessage }
	}
	err = campusJSON(ctx, client, campusPortal+":801/eportal/portal/visitor/loadUserFlow?"+query.Encode(), &flow)
	if err != nil {
		return nil, err
	}
	switch campusText(flow.Result) {
	case "1", "ok":
	default:
		return nil, errCampusUsage
	}
	v4, ok4 := campusMB(flow.Data.V4)
	v6, ok6 := campusMB(flow.Data.V6)
	if !ok4 || !ok6 {
		return nil, errCampusUsage
	}
	// Allow the dashboard to separate portal counters without sending the UID over IPC.
	key := sha256.Sum256([]byte("ustb:" + account))
	usage := &campusUsage{AccountKey: hex.EncodeToString(key[:]), IPv4MB: v4, IPv6MB: v6}
	// The balance is optional, even when both traffic counters are available.
	if campusText(status.Fsele) == "1" {
		if fee, err := strconv.ParseInt(campusText(status.Fee), 10, 64); err == nil {
			fen := fee / 100 // Portal fee units are ten-thousandths of a yuan.
			usage.Fen = &fen
		}
	}
	return usage, nil
}

func campusMB(raw json.RawMessage) (json.Number, bool) {
	if len(raw) > 0 && raw[0] == '"' {
		raw = []byte(campusText(raw))
	}
	value := json.Number(raw)
	n, err := value.Float64()
	return value, err == nil && n >= 0 && json.Valid(raw)
}

// Read integer IDs without a float64 round trip, and preserve leading zeros in strings.
func campusText(raw json.RawMessage) string {
	if _, err := strconv.ParseInt(string(raw), 10, 64); err == nil {
		return string(raw)
	}
	var value string
	if json.Unmarshal(raw, &value) != nil {
		return ""
	}
	return strings.TrimSpace(value)
}

func campusJSON(ctx context.Context, client *http.Client, address string, out any) error {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, address, nil)
	if err != nil {
		return errCampusUsage
	}
	// A portal cache must revalidate the device session after login or a network switch.
	req.Header.Set("Cache-Control", "no-cache, no-store")
	resp, err := client.Do(req)
	// Transport errors may contain the account in the URL.
	if err != nil {
		return errCampusUsage
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return errCampusUsage
	}
	const limit = 64 << 10
	body, err := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if err != nil || len(body) > limit {
		return errCampusUsage
	}
	body = bytes.TrimSpace(bytes.TrimPrefix(bytes.TrimSpace(body), []byte("\xef\xbb\xbf")))
	if !bytes.HasPrefix(body, []byte("{")) {
		callback, inner, ok := bytes.Cut(body, []byte("("))
		if !ok || string(bytes.TrimSpace(callback)) != "dr1003" {
			return errCampusUsage
		}
		body, ok = bytes.CutSuffix(bytes.TrimSpace(bytes.TrimSuffix(inner, []byte(";"))), []byte(")"))
		if !ok {
			return errCampusUsage
		}
	}
	if json.Unmarshal(body, out) != nil {
		return errCampusUsage
	}
	return nil
}
