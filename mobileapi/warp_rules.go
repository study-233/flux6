package mobileapi

import (
	"errors"
	"net/netip"
	"strings"

	"github.com/yourname/freev6/internal/mihomo"
)

type WarpRuleParams struct {
	Campus  []string `json:"campus"`
	Mode    string   `json:"mode"`
	Domains []string `json:"domains"`
}

func CompileWarpRules(params WarpRuleParams) ([]string, error) {
	if len(params.Campus) > 128 || len(params.Domains) > 2048 {
		return nil, errors.New("too many routing entries")
	}
	var blocked []string
	switch params.Mode {
	case "builtin":
		var err error
		blocked, err = mihomo.DefaultBlacklist()
		if err != nil {
			return nil, err
		}
	case "custom":
		blocked = params.Domains
	case "off":
	default:
		return nil, errors.New("invalid blocklist mode")
	}
	for _, entries := range [][]string{params.Campus, blocked} {
		for _, entry := range entries {
			if _, err := netip.ParseAddr(strings.TrimSpace(entry)); err == nil {
				return nil, errors.New("use a domain or a campus CIDR")
			}
		}
	}
	return mihomo.RoutingRules(params.Campus, blocked)
}

func LegacyWarpProviderURLs() []string { return mihomo.LegacyWarpProviderURLs() }
