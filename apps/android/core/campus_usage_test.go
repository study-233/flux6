package core

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"strings"
	"testing"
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
		{"offline", `dr1003({"result":0})`, "", true, false},
		{"invalid account", `dr1003({"result":1,"uid":" "})`, "", false, true},
		{"login page", "<html></html>", "", false, true},
		{"failed lookup", online, `dr1003({"result":0})`, false, true},
		{"missing IPv6", online, `dr1003({"result":"ok","data":{"v4":0}})`, false, true},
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
