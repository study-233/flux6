package outboundgroup

import (
	"context"
	"errors"
	"time"

	C "github.com/metacubex/mihomo/constant"
)

// Protected by URLTest.pickMu alongside the selection that produced the dials.
type warpRecovery struct {
	failures int
	first    time.Time
	until    map[string]time.Time
	recheck  time.Time
}

func (u *URLTest) warpMember(p C.Proxy) bool {
	return u.Name() == "♻️ 自动选择" && p.Type() == C.Masque
}

func (u *URLTest) dialResult(p C.Proxy, err error, handshake bool) {
	if !u.warpMember(p) {
		if err != nil {
			u.onDialFailed(p.Type(), err, u.healthCheck)
		} else if handshake {
			u.onDialSuccess()
		}
		return
	}
	if errors.Is(err, context.Canceled) || errors.Is(err, C.ErrNotSupport) {
		return
	}
	u.pickMu.Lock()
	defer u.pickMu.Unlock()
	if u.selected != "" || u.fastNode != p {
		return
	}
	r := &u.recovery
	if err == nil {
		r.failures = 0
		delete(r.until, p.Name())
		return
	}
	now := time.Now()
	if r.failures == 0 || now.Sub(r.first) > time.Minute {
		r.first, r.failures = now, 0
	}
	r.failures++
	if r.failures < 3 {
		return
	}
	r.failures = 0
	if r.until == nil {
		r.until = make(map[string]time.Time)
	}
	r.until[p.Name()] = now.Add(time.Minute)
	u.fastSingle.Reset()

	// Reuse the provider's health checks only if there is no known alternative.
	// Never retry the caller's traffic, change selectors or restart a session.
	if now.Before(r.recheck) {
		return
	}
	for _, other := range u.GetProxies(false) {
		if !now.Before(r.until[other.Name()]) && other.AliveForTestUrl(u.testUrl) {
			return
		}
	}
	r.recheck = now.Add(time.Minute)
	go u.healthCheck()
}
