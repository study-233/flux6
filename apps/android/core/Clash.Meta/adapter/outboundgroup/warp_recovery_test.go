package outboundgroup

import (
	"context"
	"sync"
	"testing"
	"time"

	C "github.com/metacubex/mihomo/constant"
	P "github.com/metacubex/mihomo/constant/provider"
	"github.com/stretchr/testify/require"
)

type warpSample struct{ latencySample }

func (*warpSample) Type() C.AdapterType { return C.Masque }
func (*warpSample) DialContext(context.Context, *C.Metadata) (C.Conn, error) {
	return nil, context.DeadlineExceeded
}
func (*warpSample) ListenPacketContext(context.Context, *C.Metadata) (C.PacketConn, error) {
	return nil, context.DeadlineExceeded
}

type warpProvider struct {
	*fakeProvider
	checked chan struct{}
}

func (p *warpProvider) HealthCheck() { p.checked <- struct{}{} }

func testWarpGroup(t *testing.T) (*URLTest, *warpSample, *warpSample, *warpProvider) {
	t.Helper()
	first := &warpSample{latencySample{namedProxy("a"), 10, true}}
	second := &warpSample{latencySample{namedProxy("b"), 100, true}}
	p := &warpProvider{&fakeProvider{name: "p", proxies: []C.Proxy{first, second}}, make(chan struct{}, 8)}
	group, err := NewURLTest(GroupCommonOption{Name: "♻️ 自动选择"}, URLTestOption{Tolerance: 50},
		namedProxy("COMPATIBLE"), []P.ProxyProvider{p})
	require.NoError(t, err)
	require.Equal(t, "a", group.Now())
	return group, first, second, p
}

func TestWarpConsecutiveDialFailures(t *testing.T) {
	g, a, _, _ := testWarpGroup(t)
	fail := func() {
		_, err := g.DialContext(context.Background(), &C.Metadata{})
		require.ErrorIs(t, err, context.DeadlineExceeded)
	}
	fail()
	fail()
	g.dialResult(a, nil, false)
	fail()
	g.dialResult(a, context.Canceled, false)
	g.dialResult(a, C.ErrNotSupport, false)
	fail()
	require.Equal(t, "a", g.Now())
	_, err := g.ListenPacketContext(context.Background(), &C.Metadata{})
	require.Error(t, err)
	require.Equal(t, "b", g.Now())
	for i := 0; i < 3; i++ {
		g.dialResult(a, context.DeadlineExceeded, true)
	}
	g.fastSingle.Reset()
	require.Equal(t, "b", g.Now())
	g.recovery.until["a"] = time.Now().Add(-time.Second)
	g.fastSingle.Reset()
	require.Equal(t, "a", g.Now())
}

func TestWarpPinnedAndExpiredFailures(t *testing.T) {
	g, a, _, _ := testWarpGroup(t)
	g.dialResult(a, context.DeadlineExceeded, false)
	g.recovery.first = time.Now().Add(-2 * time.Minute)
	for i := 0; i < 2; i++ {
		g.dialResult(a, context.DeadlineExceeded, false)
	}
	require.Equal(t, "a", g.Now())
	require.NoError(t, g.Set("a"))
	a.alive = false
	for i := 0; i < 6; i++ {
		g.dialResult(a, context.DeadlineExceeded, false)
	}
	require.Equal(t, "a", g.Now())
	g.ForceSet("")
	require.Equal(t, "b", g.Now())
}

func TestWarpNoFallbackStorm(t *testing.T) {
	g, a, b, p := testWarpGroup(t)
	b.alive = false
	var wg sync.WaitGroup
	for i := 0; i < 24; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			g.dialResult(a, context.DeadlineExceeded, false)
			g.Now()
		}()
	}
	wg.Wait()
	select {
	case <-p.checked:
	case <-time.After(time.Second):
		t.Fatal("no probe")
	}
	require.Empty(t, p.checked)
	require.Equal(t, "a", g.Now())
}
