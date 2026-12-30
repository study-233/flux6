package core

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"strings"
	"testing"
	"time"
)

type portalRoundTrip func(*http.Request) (*http.Response, error)

func (f portalRoundTrip) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

func TestCampusUsageFromCurrentSession(t *testing.T) {
	const online = `dr1003({"result":1,"uid":" sample+user ","fee":"53299","fsele":1})`
	for _, tc := range []struct {
		name, status, flows string
		offline, fail       bool
	}{
		{"online", online, `dr1003({"result":"1","data":{"v4":"123.45","v6":0}});`, false, false},
		{"padded JSONP", "\xef\xbb\xbf dr1003 \t" + `({"result":"1","uid":"sample+user","fee":53299,"fsele":"1"}) ;`, `{"result":"ok","data":{"v4":123.45,"v6":"0"}}`, false, false},
		{"padded counters", online, `{"result":"ok","data":{"v4":" 123.45 ","v6":"0\r\n"}}`, false, false},
		{"padded status", `{"result":" 1 ","uid":"sample+user","fee":"53299","fsele":"1"}`, `{"result":" ok ","data":{"v4":123.45,"v6":0}}`, false, false},
		{"offline", `dr1003({"result":0})`, "", true, false},
		{"offline without billing", `{"result":"0","fee":"","fsele":""}`, "", true, false},
		{"invalid account", `dr1003({"result":1,"uid":" "})`, "", false, true},
		{"invalid account type", `{"result":1,"uid":true}`, "", false, true},
		{"login page", "<html></html>", "", false, true},
		{"oversized status", online + strings.Repeat(" ", 64<<10), "", false, true},
		{"failed lookup", online, `dr1003({"result":0})`, false, true},
		{"missing IPv6", online, `dr1003({"result":"ok","data":{"v4":0}})`, false, true},
		{"blank IPv6", online, `{"result":1,"data":{"v4":0,"v6":" "}}`, false, true},
		{"unexpected units", online, `{"result":1,"data":{"v4":"1 GB","v6":0}}`, false, true},
		{"non-finite traffic", online, `{"result":1,"data":{"v4":"NaN","v6":0}}`, false, true},
		{"overflowing traffic", online, `{"result":1,"data":{"v4":1e999,"v6":0}}`, false, true},
		{"negative traffic", online, `{"result":"ok","data":{"v4":0,"v6":-1}}`, false, true},
		{"trailing script", online, `dr1003({"result":"ok","data":{"v4":0,"v6":0}});other()`, false, true},
		{"invalid JSONP", online, `other({"result":"ok","data":{"v4":0,"v6":0}})`, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			calls := 0
			client := &http.Client{Transport: portalRoundTrip(func(r *http.Request) (*http.Response, error) {
				calls++
				body := tc.status
				if r.Method != http.MethodGet || r.URL.Scheme != "http" || r.URL.Query().Get("callback") != "dr1003" {
					t.Fatalf("unexpected request")
				}
				if !strings.Contains(r.Header.Get("Cache-Control"), "no-cache") {
					t.Fatal("expected a revalidated session and usage")
				}
				switch calls {
				case 1:
					if r.URL.Host != "202.204.48.66" || r.URL.Path != "/drcom/chkstatus" || r.URL.Query().Has("account") {
						t.Fatal("expected device status")
					}
				case 2:
					if tc.flows == "" || r.URL.Host != "202.204.48.66:801" || r.URL.Path != "/eportal/portal/visitor/loadUserFlow" || r.URL.Query().Get("account") != "sample+user" {
						t.Fatal("unexpected flow lookup")
					}
					body = tc.flows
				default:
					t.Fatal("unexpected extra lookup")
				}
				return &http.Response{StatusCode: http.StatusOK, Body: io.NopCloser(strings.NewReader(body)), Header: make(http.Header)}, nil
			})}
			got, err := readCampusUsage(context.Background(), client)
			if (err != nil) != tc.fail {
				t.Fatalf("unexpected error: %v", err)
			}
			if tc.fail || tc.offline {
				if got != nil {
					t.Fatal("expected no account reading")
				}
				return
			}
			encoded, err := json.Marshal(got)
			if err != nil || len(got.AccountKey) != 64 || strings.Contains(string(encoded), "sample") ||
				string(encoded) != `{"accountKey":"`+got.AccountKey+`","ipv4MB":123.45,"ipv6MB":0,"balanceFen":532}` {
				t.Fatalf("unexpected usage %s, %v", encoded, err)
			}
		})
	}
}

func TestCampusUsageWithoutBalance(t *testing.T) {
	const account = "9007199254740993"
	var key string
	for _, status := range []string{
		`{"result":1,"uid":9007199254740993,"fsele":1,"fee":""}`,
		`{"result":1,"uid":"9007199254740993","fsele":"1","fee":null}`,
		`{"result":1,"uid":"9007199254740993","fsele":1,"fee":"2.25"}`,
		`{"result":1,"uid":"9007199254740993","fsele":"","fee":10000}`,
	} {
		client := &http.Client{Transport: portalRoundTrip(func(r *http.Request) (*http.Response, error) {
			body := status
			if r.URL.Path != "/drcom/chkstatus" {
				if r.URL.Query().Get("account") != account {
					t.Fatal("account changed during lookup")
				}
				body = `dr1003({"result":1,"data":{"v4":0,"v6":"12.34"}})`
			}
			return &http.Response{StatusCode: http.StatusOK, Body: io.NopCloser(strings.NewReader(body))}, nil
		})}
		got, err := readCampusUsage(context.Background(), client)
		if err != nil || got == nil || got.Fen != nil || got.IPv4MB != "0" || got.IPv6MB != "12.34" {
			t.Fatalf("expected usage with no balance for %s", status)
		}
		if got.AccountKey == "" || key != "" && got.AccountKey != key {
			t.Fatal("inconsistent account key")
		}
		key = got.AccountKey
	}
}

func TestCampusUsageRedactsTimeout(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	deadline, _ := ctx.Deadline()
	calls := 0
	client := &http.Client{Transport: portalRoundTrip(func(r *http.Request) (*http.Response, error) {
		calls++
		if got, ok := r.Context().Deadline(); !ok || !got.Equal(deadline) {
			t.Fatal("lookup lost the shared timeout")
		}
		if calls == 1 {
			body := `{"result":1,"uid":"sample-account","fee":12345,"fsele":1}`
			return &http.Response{StatusCode: http.StatusOK, Body: io.NopCloser(strings.NewReader(body))}, nil
		}
		return nil, context.DeadlineExceeded
	})}
	got, err := readCampusUsage(ctx, client)
	if calls != 2 || got != nil || err != errCampusUsage {
		t.Fatal("expected a single lookup and a redacted error with no partial reading")
	}
}
