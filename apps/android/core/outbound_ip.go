package core

import (
	"context"
	"encoding/json"
	"net/netip"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/metacubex/http"
	"github.com/metacubex/mihomo/constant"
)

const (
	// Racing every source at once would take every probe slot.
	outboundIpConcurrency = 3
	outboundIpStagger     = 800 * time.Millisecond
	outboundIpV6Grace     = 500 * time.Millisecond

	outboundIpMaxBody = 4096

	// Kept in step with browserUa in lib/common/constant.dart.
	browserUserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
)

type OutboundIpParams struct {
	ProxyName string   `json:"proxy-name"`
	Urls      []string `json:"urls"`
	Timeout   int64    `json:"timeout"`
}

type OutboundIpResult struct {
	Url          string     `json:"url"`
	Body         string     `json:"body"`
	Delay        int64      `json:"delay"`
	Chains       []string   `json:"chains"`
	Error        string     `json:"error,omitempty"`
	CoreEpoch    uint64     `json:"core-epoch"`
	RouteVersion uint64     `json:"route-version"`
	Hits         []RouteHit `json:"hits"`
	NodeHits     []RouteHit `json:"node-hits,omitempty"`
}

// Url is the source that was asked, not where it redirected. Dart owns the
// sources and parses the winning raw body, including the country metadata.
func handleOutboundIp(params *OutboundIpParams) *OutboundIpResult {
	epoch, version := routeStamp()
	hits := &hitRecorder{}
	failure := func(kind string) *OutboundIpResult {
		return &OutboundIpResult{Error: kind, CoreEpoch: epoch, RouteVersion: version, Hits: hits.list()}
	}
	if len(params.Urls) == 0 {
		return failure(probeErrorFailed)
	}

	timeout := timeoutFromMillis(params.Timeout, defaultProbeTimeout)
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	defer claimOutboundIp(epoch, cancel)()

	answers := make(chan *OutboundIpResult, len(params.Urls))
	next := 0
	inFlight := 0
	start := func() {
		if next >= len(params.Urls) || inFlight >= outboundIpConcurrency || ctx.Err() != nil {
			return
		}
		url := params.Urls[next]
		next++
		inFlight++
		go func() {
			answers <- probeOutboundIpSource(ctx, url, params.ProxyName, timeout, hits)
		}()
	}

	start()

	stagger := time.NewTicker(outboundIpStagger)
	defer stagger.Stop()
	var best *OutboundIpResult
	var grace <-chan time.Time
race:
	for inFlight > 0 {
		select {
		case answer := <-answers:
			inFlight--
			var addr netip.Addr
			if answer != nil {
				addr = outboundAddress(answer.Body)
			}
			if best != nil {
				if addr.Is6() && best.CoreEpoch == answer.CoreEpoch && best.RouteVersion == answer.RouteVersion &&
					slices.Equal(best.Chains, answer.Chains) {
					best = answer
					break race
				}
				continue
			}
			if !addr.IsValid() {
				start()
				continue
			}
			best = answer
			if !addr.Is4() || !masqueExit(answer.Chains) {
				break race
			}
			// A dual-stack exit can report either family. Keep this fresh IPv4
			// answer while existing probes (or just one alternate) finish.
			stagger.Stop()
			grace = time.After(outboundIpV6Grace)
			if inFlight == 0 {
				start()
			}
		case <-stagger.C:
			start()
		case <-grace:
			break race
		case <-ctx.Done():
			break race
		}
	}
	if current, _ := routeStamp(); current != epoch || ctx.Err() == context.Canceled {
		return failure(probeErrorFailed)
	}
	if best != nil {
		return best
	}
	return failure(probeErrorKind(ctx.Err()))
}

func masqueExit(chains []string) bool {
	if len(chains) == 0 {
		return false
	}
	leaf := lookupProxy(chains[0])
	return leaf != nil && leaf.Type() == constant.Masque
}

var (
	outboundIpClaimsMu sync.Mutex
	outboundIpClaims   = map[*context.CancelFunc]uint64{}
)

// Only an older epoch's lookup is stale; two targets of one epoch can share a request.
func claimOutboundIp(epoch uint64, cancel context.CancelFunc) func() {
	claim := &cancel
	outboundIpClaimsMu.Lock()
	for other, otherEpoch := range outboundIpClaims {
		if otherEpoch < epoch {
			(*other)()
			delete(outboundIpClaims, other)
		}
	}
	outboundIpClaims[claim] = epoch
	outboundIpClaimsMu.Unlock()
	return func() {
		outboundIpClaimsMu.Lock()
		delete(outboundIpClaims, claim)
		outboundIpClaimsMu.Unlock()
	}
}

func probeOutboundIpSource(ctx context.Context, url string, proxyName string, timeout time.Duration, hits *hitRecorder) *OutboundIpResult {
	result := runProbe(ctx, probeRequest{
		method:    http.MethodGet,
		url:       url,
		proxyName: proxyName,
		headers:   map[string]string{"User-Agent": browserUserAgent},
		timeout:   timeout,
		maxBody:   outboundIpMaxBody,
		recorder:  hits,
	})
	if result == nil || result.Error != "" || result.StatusCode != http.StatusOK {
		return nil
	}
	return &OutboundIpResult{
		Url:          url,
		Body:         result.Body,
		Delay:        result.Delay,
		Chains:       result.Chains,
		CoreEpoch:    result.CoreEpoch,
		RouteVersion: result.RouteVersion,
		Hits:         result.hits,
		NodeHits:     nodeHits(result.Chains, proxyName, result.hits),
	}
}

// The hits as if the node the answer left through had been asked for: a load
// balancer above it is the exit of the target, never of the node.
func nodeHits(chains []string, proxyName string, hits []RouteHit) []RouteHit {
	if len(chains) == 0 || chains[0] == proxyName {
		return nil
	}
	node := chains[0]
	var through []RouteHit
	for _, hit := range hits {
		through = withHit(through, RouteHit{Host: hit.Host, Proxy: node, Exit: resolveExit(hit.Host, node)})
	}
	return through
}

// RFC 6598 space for carrier-grade NAT, which IsPrivate leaves out.
var sharedAddressSpace = netip.MustParsePrefix("100.64.0.0/10")

// An error page or an unrelated JSON field can contain a public IP too.
func outboundAddress(body string) netip.Addr {
	var ip string
	if strings.HasPrefix(strings.TrimSpace(body), "{") {
		var fields map[string]any
		if json.Unmarshal([]byte(body), &fields) != nil || fields["success"] == false ||
			(fields["error"] != nil && fields["error"] != false && fields["error"] != "") {
			return netip.Addr{}
		}
		ip, _ = fields["ip"].(string)
	} else {
		for line := range strings.Lines(body) {
			line = strings.TrimRight(line, "\r\n")
			if line == "" {
				continue
			}
			key, value, ok := strings.Cut(line, "=")
			if !ok || key == "" {
				return netip.Addr{}
			}
			if key == "ip" {
				ip = value
			}
		}
	}
	addr, _ := netip.ParseAddr(ip)
	addr = addr.Unmap()
	if !addr.IsGlobalUnicast() || addr.Zone() != "" || addr.IsPrivate() || sharedAddressSpace.Contains(addr) {
		return netip.Addr{}
	}
	return addr
}
