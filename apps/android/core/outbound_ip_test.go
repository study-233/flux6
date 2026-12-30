package core

import (
	"net/http"
	"sync/atomic"
	"testing"
	"time"

	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

func TestHandleOutboundIpTakesTheFirstUsableAnswer(t *testing.T) {
	withProbeProxies(t, "node-a")
	slow := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		time.Sleep(400 * time.Millisecond)
		_, _ = w.Write([]byte("slow"))
	})
	empty := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	})
	quick := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte("ip=203.0.113.7"))
	})

	result := handleOutboundIp(&OutboundIpParams{
		ProxyName: "node-a",
		Urls:      []string{slow.URL, empty.URL, quick.URL},
		Timeout:   4000,
	})

	if result.Error != "" {
		t.Fatalf("error = %q, want none", result.Error)
	}
	if result.Body != "ip=203.0.113.7" {
		t.Errorf("body = %q, want the quick source's", result.Body)
	}
	if result.Url != quick.URL {
		t.Errorf("url = %q, want %q", result.Url, quick.URL)
	}
}

func TestHandleOutboundIpSkipsAnAnswerWithoutAnAddress(t *testing.T) {
	withProbeProxies(t, "node-a")
	limited := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`{"error":"rate limited"}`))
	})
	later := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		time.Sleep(200 * time.Millisecond)
		_, _ = w.Write([]byte(`{"ip":"2001:db8::7","country":"JP"}`))
	})

	result := handleOutboundIp(&OutboundIpParams{
		ProxyName: "node-a",
		Urls:      []string{limited.URL, later.URL},
		Timeout:   4000,
	})

	if result.Url != later.URL {
		t.Errorf("url = %q, want the source that named an address", result.Url)
	}
}

func TestOutboundAddressUsesOnlyTheReportedIP(t *testing.T) {
	cases := map[string]bool{
		"fl=12f\nip=203.0.113.7\nts=1700000000.1": true,
		`{"ip":"2001:db8::7","country":"JP"}`:     true,
		`{"ip":"::ffff:203.0.113.7"}`:             true,
		`a::after{content:""}`:                    false,
		`div::before,li::marker{color:#fff}`:      false,
		`::-webkit-scrollbar{width:0}`:            false,
		`<a href="http://127.0.0.1/login">`:       false,
		`{"error":"203.0.113.7"}`:                 false,
		`{"nested":{"ip":"2001:db8::7"}}`:         false,
		`{"ip":"2001:db8::7","success":false}`:    false,
		`{"ip":"2001:db8::7","error":"limited"}`:  false,
		`{"IP":"2001:db8::7"}`:                    false,
		`{"ip":"203.0.113.7"`:                     false,
		"server=203.0.113.7\nip=invalid":          false,
		"ip=2001:db8::7%en0":                      false,
		"ip=203.0.113.7\r\nloc=JP\r\n":            true,
	}
	for body, want := range cases {
		if got := outboundAddress(body).IsValid(); got != want {
			t.Errorf("outboundAddress(%q).IsValid() = %v, want %v", body, got, want)
		}
	}
	if addr := outboundAddress(`{"dns":"2001:db8::1","ip":"::ffff:203.0.113.7"}`); !addr.Is4() {
		t.Errorf("IPv4-mapped address classified as %v", addr)
	}
}

func TestOutboundAddressSkipsLocalAddresses(t *testing.T) {
	for _, body := range []string{
		"ip=192.168.1.1",
		`{"ip":"10.20.30.40"}`,
		"ip=172.16.0.9",
		"ip=100.64.12.34",
		`{"ip":"fd00::1"}`,
		`{"ip":"::ffff:192.168.1.1"}`,
	} {
		if addr := outboundAddress(body); addr.IsValid() {
			t.Errorf("outboundAddress(%q) = %v, want invalid", body, addr)
		}
	}
}

// Keep the loopback transport while exposing the leaf type through a selector.
type masqueProbeProxy struct{ constant.Proxy }

func (masqueProbeProxy) Type() constant.AdapterType { return constant.Masque }

func withMasqueProbe(t *testing.T) {
	t.Helper()
	leaf := masqueProbeProxy{namedProxy("leaf")}
	tunnel.UpdateProxies(map[string]constant.Proxy{
		"leaf": leaf, "group": selectorOver(t, "group", leaf),
	}, nil)
	t.Cleanup(func() { tunnel.UpdateProxies(nil, nil) })
}

func TestOutboundIpPrefersIPv6OnlyOnTheSameMasqueRoute(t *testing.T) {
	for _, tc := range []struct {
		name   string
		wantV6 bool
	}{
		{"same route", true},
		{"failed lookup", false},
		{"different chain", false},
		{"different version", false},
		{"direct", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			recordRoutes(t)
			stampRoute(1, 4)
			if tc.name == "direct" {
				withProbeProxies(t, "group")
			} else {
				withMasqueProbe(t)
			}
			first := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
				switch tc.name {
				case "different version":
					stampRoute(1, 5)
				case "different chain":
					tunnel.UpdateProxies(map[string]constant.Proxy{
						"leaf":  masqueProbeProxy{namedProxy("leaf")},
						"group": namedProxy("other"),
					}, nil)
				}
				_, _ = w.Write([]byte("ip=203.0.113.7\nloc=JP"))
			})
			var queried atomic.Bool
			second := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
				queried.Store(true)
				if tc.name == "failed lookup" {
					_, _ = w.Write([]byte(`{"ip":"2001:db8::7","success":false}`))
					return
				}
				_, _ = w.Write([]byte(`{"ip":"2001:db8::7","country_code":"JP"}`))
			})
			got := handleOutboundIp(&OutboundIpParams{
				ProxyName: "group", Urls: []string{first.URL, second.URL}, Timeout: 3000,
			})
			want := first.URL
			if tc.wantV6 {
				want = second.URL
			}
			if got.Url != want || got.CoreEpoch != 1 || got.RouteVersion != 4 {
				t.Errorf("answer = %+v, want %s on route 1/4", got, want)
			}
			if queried.Load() != (tc.name != "direct") {
				t.Errorf("unexpected alternate lookup = %v", queried.Load())
			}
		})
	}
}

func TestOutboundIpKeepsFreshIPv4WithinBudget(t *testing.T) {
	withMasqueProbe(t)
	first := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte("ip=203.0.113.9\nloc=JP"))
	})
	hanging := probeServer(t, func(w http.ResponseWriter, r *http.Request) {
		select {
		case <-r.Context().Done():
		case <-time.After(2 * time.Second):
		}
	})
	for _, budget := range []time.Duration{150 * time.Millisecond, 3 * time.Second} {
		start := time.Now()
		got := handleOutboundIp(&OutboundIpParams{
			ProxyName: "group", Urls: []string{first.URL, hanging.URL}, Timeout: budget.Milliseconds(),
		})
		if got.Url != first.URL || got.Body != "ip=203.0.113.9\nloc=JP" {
			t.Fatalf("answer = %+v, want this lookup's IPv4 response", got)
		}
		if elapsed := time.Since(start); elapsed > min(budget, outboundIpV6Grace)+200*time.Millisecond {
			t.Errorf("waited %s for IPv6 with budget %s", elapsed, budget)
		}
	}
}

func TestOutboundIpDoesNotKeepTryingAfterOneAlternate(t *testing.T) {
	withMasqueProbe(t)
	var count atomic.Int32
	server := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		if count.Add(1) == 1 {
			_, _ = w.Write([]byte("ip=203.0.113.9\nloc=JP"))
		} else {
			_, _ = w.Write([]byte(`{"error":"2001:db8::9"}`))
		}
	})
	got := handleOutboundIp(&OutboundIpParams{
		ProxyName: "group", Urls: []string{server.URL, server.URL, server.URL}, Timeout: 3000,
	})
	if got.Body != "ip=203.0.113.9\nloc=JP" || count.Load() != 2 {
		t.Errorf("answer = %+v after %d requests, want first answer after two", got, count.Load())
	}
}

func TestHandleOutboundIpCancelsTheLosers(t *testing.T) {
	withProbeProxies(t, "node-a")
	var cancelled atomic.Bool
	losing := probeServer(t, func(w http.ResponseWriter, r *http.Request) {
		select {
		case <-r.Context().Done():
			cancelled.Store(true)
		case <-time.After(3 * time.Second):
		}
	})
	winning := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte("ip=203.0.113.9"))
	})

	result := handleOutboundIp(&OutboundIpParams{
		ProxyName: "node-a",
		Urls:      []string{losing.URL, winning.URL},
		Timeout:   5000,
	})

	if result.Body != "ip=203.0.113.9" {
		t.Fatalf("body = %q, want the winning source's", result.Body)
	}
	deadline := time.Now().Add(2 * time.Second)
	for !cancelled.Load() && time.Now().Before(deadline) {
		time.Sleep(10 * time.Millisecond)
	}
	if !cancelled.Load() {
		t.Error("the losing request kept running, want it cancelled once the race was won")
	}
}

func TestHandleOutboundIpCancelsALookupFromAnOlderEpoch(t *testing.T) {
	recordRoutes(t)
	withMasqueProbe(t)
	reached := make(chan struct{}, 1)
	hanging := probeServer(t, func(w http.ResponseWriter, r *http.Request) {
		reached <- struct{}{}
		select {
		case <-r.Context().Done():
		case <-time.After(3 * time.Second):
		}
	})
	winning := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte("ip=203.0.113.9"))
	})

	stampRoute(1, 0)
	older := make(chan *OutboundIpResult, 1)
	go func() {
		older <- handleOutboundIp(&OutboundIpParams{ProxyName: "group", Urls: []string{winning.URL, hanging.URL}, Timeout: 5000})
	}()
	select {
	case <-reached:
	case <-time.After(2 * time.Second):
		t.Fatal("did not start the alternate lookup")
	}
	stampRoute(2, 0)
	handleOutboundIp(&OutboundIpParams{ProxyName: "group", Urls: []string{winning.URL}, Timeout: 5000})

	select {
	case answer := <-older:
		if answer.Error == "" || answer.CoreEpoch != 1 {
			t.Errorf("older lookup = %+v, want a failure stamped with its own epoch", answer)
		}
	case <-time.After(2 * time.Second):
		t.Fatal("the lookup from the older epoch kept running")
	}
}

func TestHandleOutboundIpLeavesALookupFromTheSameEpoch(t *testing.T) {
	recordRoutes(t)
	withProbeProxies(t, "node-a")
	reached := make(chan struct{}, 1)
	slow := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		reached <- struct{}{}
		time.Sleep(300 * time.Millisecond)
		_, _ = w.Write([]byte("ip=203.0.113.7"))
	})
	fast := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte("ip=203.0.113.9"))
	})

	stampRoute(1, 0)
	first := make(chan *OutboundIpResult, 1)
	go func() {
		first <- handleOutboundIp(&OutboundIpParams{ProxyName: "node-a", Urls: []string{slow.URL}, Timeout: 5000})
	}()
	<-reached
	handleOutboundIp(&OutboundIpParams{ProxyName: "node-a", Urls: []string{fast.URL}, Timeout: 5000})

	if answer := <-first; answer.Body != "ip=203.0.113.7" {
		t.Errorf("first lookup = %+v, want it to finish beside the second", answer)
	}
}

func TestHandleOutboundIpReportsWhenEverySourceFails(t *testing.T) {
	withProbeProxies(t, "node-a")
	broken := probeServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
	})

	result := handleOutboundIp(&OutboundIpParams{
		ProxyName: "node-a",
		Urls:      []string{broken.URL, broken.URL},
		Timeout:   3000,
	})

	if result.Error != probeErrorFailed {
		t.Errorf("error = %q, want %q", result.Error, probeErrorFailed)
	}
}

func TestHandleOutboundIpRejectsAnEmptySourceList(t *testing.T) {
	result := handleOutboundIp(&OutboundIpParams{ProxyName: "node-a", Timeout: 1000})
	if result.Error != probeErrorFailed {
		t.Errorf("error = %q, want %q", result.Error, probeErrorFailed)
	}
}
