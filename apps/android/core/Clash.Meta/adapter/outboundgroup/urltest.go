package outboundgroup

import (
	"context"
	"encoding/json"
	"errors"
	"math"
	"sync"
	"time"

	"github.com/metacubex/mihomo/common/callback"
	N "github.com/metacubex/mihomo/common/net"
	"github.com/metacubex/mihomo/common/singledo"
	"github.com/metacubex/mihomo/common/utils"
	C "github.com/metacubex/mihomo/constant"
	P "github.com/metacubex/mihomo/constant/provider"
)

const unmeasuredPickHold = time.Second

type URLTestOption struct {
	Tolerance uint16 `group:"tolerance,omitempty"`
}

type urlTestPick struct {
	proxy      C.Proxy
	unmeasured bool
}

type URLTest struct {
	*GroupBase
	pickMu         sync.Mutex
	recovery       warpRecovery
	selected       string
	testUrl        string
	expectedStatus string
	tolerance      uint16
	disableUDP     bool
	fastNode       C.Proxy
	fastSingle     *singledo.Single[urlTestPick]
}

func (u *URLTest) Now() string {
	return u.fast(false).Name()
}

func (u *URLTest) Set(name string) error {
	var p C.Proxy
	for _, proxy := range u.GetProxies(false) {
		if proxy.Name() == name {
			p = proxy
			break
		}
	}
	if p == nil {
		return errors.New("proxy not exist")
	}
	u.ForceSet(name)
	return nil
}

func (u *URLTest) ForceSet(name string) {
	u.pickMu.Lock()
	defer u.pickMu.Unlock()
	u.recovery = warpRecovery{}
	u.selected = name
	u.fastSingle.Reset()
}

// DialContext implements C.ProxyAdapter
func (u *URLTest) DialContext(ctx context.Context, metadata *C.Metadata) (c C.Conn, err error) {
	proxy := u.fast(true)
	c, err = proxy.DialContext(ctx, metadata)
	if err != nil {
		u.dialResult(proxy, err, false)
		return c, err
	}
	c.AppendToChains(u)
	if N.NeedHandshake(c) {
		c = callback.NewFirstWriteCallBackConn(c, func(err error) {
			u.dialResult(proxy, err, true)
		})
	} else {
		u.dialResult(proxy, nil, false)
	}

	return c, err
}

// ListenPacketContext implements C.ProxyAdapter
func (u *URLTest) ListenPacketContext(ctx context.Context, metadata *C.Metadata) (C.PacketConn, error) {
	proxy := u.fast(true)
	pc, err := proxy.ListenPacketContext(ctx, metadata)
	if err == nil {
		pc.AppendToChains(u)
	}
	u.dialResult(proxy, err, false)

	return pc, err
}

// Unwrap implements C.ProxyAdapter
func (u *URLTest) Unwrap(metadata *C.Metadata, touch bool) C.Proxy {
	return u.fast(touch)
}

func (u *URLTest) healthCheck() {
	u.fastSingle.Reset()
	u.GroupBase.healthCheck()
	u.fastSingle.Reset()
}

func (u *URLTest) fast(touch bool) C.Proxy {
	// Remember whether the pick was provisional. A slow first member can get
	// its own measurement before the hold expires, alongside faster members.
	u.fastSingle.ForgetAfter(unmeasuredPickHold, func(pick urlTestPick) bool {
		return pick.unmeasured || pick.proxy.LastDelayForTestUrl(u.testUrl) == math.MaxUint16
	})
	pick, _, shared := u.fastSingle.Do(func() (urlTestPick, error) {
		u.pickMu.Lock()
		defer u.pickMu.Unlock()
		proxies := u.GetProxies(touch)
		if u.selected != "" {
			for _, proxy := range proxies {
				if !u.warpMember(proxy) && !proxy.AliveForTestUrl(u.testUrl) {
					continue
				}
				if proxy.Name() == u.selected {
					u.fastNode = proxy
					return urlTestPick{proxy: proxy}, nil
				}
			}
		}

		now := time.Now()
		fast := proxies[0]
		minDelay := math.MaxUint16 + 1
		var current C.Proxy
		var currentDelay int
		for _, proxy := range proxies {
			if u.fastNode != nil && proxy.Name() == u.fastNode.Name() && u.warpMember(proxy) {
				// When no alternative is eligible, keep the last route until a probe succeeds.
				if minDelay > math.MaxUint16 {
					fast = proxy
				}
			}
			if now.Before(u.recovery.until[proxy.Name()]) || !proxy.AliveForTestUrl(u.testUrl) {
				continue
			}

			delay := int(proxy.LastDelayForTestUrl(u.testUrl))
			if u.fastNode != nil && proxy.Name() == u.fastNode.Name() {
				current, currentDelay = proxy, delay
			}
			if delay < minDelay {
				fast = proxy
				minDelay = delay
			}
		}
		// An unmeasured member can hold its place only until a measured one is available.
		if current != nil && (currentDelay == minDelay || currentDelay != math.MaxUint16 && currentDelay <= minDelay+int(u.tolerance)) {
			fast = current
		}
		if u.fastNode != fast {
			u.recovery.failures = 0
		}
		u.fastNode = fast
		return urlTestPick{proxy: fast, unmeasured: minDelay >= math.MaxUint16}, nil
	})
	if shared && touch { // a shared fastSingle.Do() may cause providers untouched, so we touch them again
		u.Touch()
	}

	return pick.proxy
}

// SupportUDP implements C.ProxyAdapter
func (u *URLTest) SupportUDP() bool {
	if u.disableUDP {
		return false
	}
	return u.fast(false).SupportUDP()
}

// IsL3Protocol implements C.ProxyAdapter
func (u *URLTest) IsL3Protocol(metadata *C.Metadata) bool {
	return u.fast(false).IsL3Protocol(metadata)
}

// MarshalJSON implements C.ProxyAdapter
func (u *URLTest) MarshalJSON() ([]byte, error) {
	all := []string{}
	for _, proxy := range u.GetProxies(false) {
		all = append(all, proxy.Name())
	}
	u.pickMu.Lock()
	fixed := u.selected
	u.pickMu.Unlock()
	return json.Marshal(map[string]any{
		"type":           u.Type().String(),
		"now":            u.Now(),
		"all":            all,
		"testUrl":        u.testUrl,
		"expectedStatus": u.expectedStatus,
		"fixed":          fixed,
		"hidden":         u.Hidden(),
		"icon":           u.Icon(),
		"emptyFallback":  u.EmptyFallback().Name(),
	})
}

func (u *URLTest) Providers() []P.ProxyProvider {
	return u.providers
}

func (u *URLTest) Proxies() []C.Proxy {
	return u.GetProxies(false)
}

func (u *URLTest) URLTest(ctx context.Context, url string, expectedStatus utils.IntRanges[uint16]) (map[string]uint16, error) {
	return u.GroupBase.URLTest(ctx, u.testUrl, expectedStatus)
}

func NewURLTest(option GroupCommonOption, urlTestOption URLTestOption, emptyFallback C.Proxy, providers []P.ProxyProvider) (*URLTest, error) {
	if emptyFallback == nil {
		return nil, errors.New("empty fallback proxy not exist")
	}
	urlTest := &URLTest{
		GroupBase: NewGroupBase(GroupBaseOption{
			Name:           option.Name,
			Type:           C.URLTest,
			Hidden:         option.Hidden,
			Icon:           option.Icon,
			Filter:         option.Filter,
			ExcludeFilter:  option.ExcludeFilter,
			ExcludeType:    option.ExcludeType,
			TestTimeout:    option.TestTimeout,
			MaxFailedTimes: option.MaxFailedTimes,
			EmptyFallback:  emptyFallback,
			Providers:      providers,
			UsePosition:    option.UsePosition,
		}),
		fastSingle:     singledo.NewSingle[urlTestPick](time.Second * 10),
		disableUDP:     option.DisableUDP,
		testUrl:        option.URL,
		expectedStatus: option.ExpectedStatus,
		tolerance:      urlTestOption.Tolerance,
	}

	return urlTest, nil
}
