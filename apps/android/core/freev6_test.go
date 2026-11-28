package core

import (
	"encoding/json"
	"net/netip"
	"os"
	"testing"

	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/config"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/rules"
	ruleCommon "github.com/metacubex/mihomo/rules/common"
	"github.com/yourname/freev6/mobileapi"
)

func TestFreeV6ProfileMatchesEmbeddedMasqueCore(t *testing.T) {
	data, err := os.ReadFile("../../../shared/fixtures/warp-credential.json")
	if err != nil {
		t.Fatal(err)
	}
	var fixture struct {
		Device json.RawMessage `json:"device"`
	}
	if err := json.Unmarshal(data, &fixture); err != nil {
		t.Fatal(err)
	}
	profile, err := renderFreeV6Profile(freeV6ProfileParams{
		Credentials: string(fixture.Device), CampusTargets: []string{"campus.example.edu"},
	})
	if err != nil {
		t.Fatal(err)
	}
	raw, err := config.UnmarshalRawConfig([]byte(profile))
	if err != nil {
		t.Fatal(err)
	}
	if !raw.IPv6 || !raw.DNS.IPv6 || len(raw.Proxy) != 28 {
		t.Fatal("Flux6 must retain IPv6 DNS and all 28 WARP endpoints")
	}
	for _, definition := range raw.Proxy {
		proxy, err := adapter.ParseProxy(definition)
		if err != nil {
			t.Fatalf("embedded core rejected generated MASQUE configuration: %v", err)
		}
		proxy.Close()
	}
}

func TestWarpRulesRouteSyntheticConnections(t *testing.T) {
	raw, err := mobileapi.CompileWarpRules(mobileapi.WarpRuleParams{Mode: "custom", Campus: []string{"campus.example", "10.1.0.0/16", "2001:db8::/48"}, Domains: []string{"blocked.campus.example"}})
	if err != nil {
		t.Fatal(err)
	}
	var compiled []C.Rule
	for _, line := range append(raw, "MATCH,WARP") {
		tp, payload, target, params := ruleCommon.ParseRulePayload(line, true)
		rule, err := rules.ParseRule(tp, payload, target, params, nil)
		if err != nil {
			t.Fatal(err)
		}
		compiled = append(compiled, rule)
	}
	for _, tt := range []struct{ host, ip, want string }{
		{"docs.blocked.campus.example", "", "REJECT"}, {"blocked.campus.example", "", "REJECT"},
		{"portal.campus.example", "", "DIRECT"}, {"", "10.1.2.3", "DIRECT"}, {"", "2001:db8::1", "DIRECT"},
		{"other.example", "", "WARP"},
	} {
		ip, _ := netip.ParseAddr(tt.ip)
		var got string
		for _, r := range compiled {
			if matches, target := r.Match(&C.Metadata{Host: tt.host, DstIP: ip}, C.RuleMatchHelper{}); matches {
				got = target
				break
			}
		}
		if got != tt.want {
			t.Errorf("%+v routed to %s", tt, got)
		}
	}
}
