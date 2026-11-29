package outboundgroup

import (
	"context"
	"math"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	C "github.com/metacubex/mihomo/constant"
	P "github.com/metacubex/mihomo/constant/provider"

	"github.com/stretchr/testify/require"
)

type latencySample struct {
	C.Proxy
	delay uint16
	alive bool
}

func (p *latencySample) LastDelayForTestUrl(string) uint16 { return p.delay }
func (p *latencySample) AliveForTestUrl(string) bool       { return p.alive }

func TestURLTestKeepsHealthyRouteAcrossSamples(t *testing.T) {
	first := &latencySample{Proxy: namedProxy("first"), delay: 100, alive: true}
	second := &latencySample{Proxy: namedProxy("second"), delay: 120, alive: true}
	group, err := NewURLTest(GroupCommonOption{Name: "auto"}, URLTestOption{Tolerance: 50},
		namedProxy("COMPATIBLE"), []P.ProxyProvider{&fakeProvider{name: "p", proxies: []C.Proxy{first, second}}})
	require.NoError(t, err)
	require.Equal(t, "first", group.Now())

	for _, sample := range []struct {
		first, second uint16
		firstAlive    bool
		want          string
	}{
		{100, 90, true, "first"},
		{100, 50, true, "first"},
		{100, 49, true, "second"},
		{20, 60, true, "second"},
		{20, 80, true, "first"},
		{math.MaxUint16, 80, false, "second"},
		{65500, 65510, true, "second"},
	} {
		first.delay, first.alive, second.delay = sample.first, sample.firstAlive, sample.second
		group.fastSingle.Reset()
		require.Equal(t, sample.want, group.Now(), "sample %+v", sample)
	}
}

func TestURLTestReconsidersColdPickAfterItGetsItsOwnMeasurement(t *testing.T) {
	first := &latencySample{Proxy: namedProxy("first"), delay: math.MaxUint16, alive: true}
	second := &latencySample{Proxy: namedProxy("second"), delay: math.MaxUint16, alive: true}
	group, err := NewURLTest(GroupCommonOption{Name: "auto"}, URLTestOption{Tolerance: 50},
		namedProxy("COMPATIBLE"), []P.ProxyProvider{&fakeProvider{name: "p", proxies: []C.Proxy{first, second}}})
	require.NoError(t, err)
	require.Equal(t, "first", group.Now())

	first.delay, second.delay = 900, 100
	require.Equal(t, "first", group.Now())
	time.Sleep(unmeasuredPickHold)
	require.Equal(t, "second", group.Now())
}

func TestURLTestLeavesAnUnmeasuredPickOnceAMemberIsMeasured(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	}))
	defer server.Close()

	first, measured := namedProxy("first"), namedProxy("measured")
	group, err := NewURLTest(
		GroupCommonOption{Name: "auto", URL: server.URL},
		URLTestOption{},
		namedProxy("COMPATIBLE"),
		[]P.ProxyProvider{&fakeProvider{name: "p", proxies: []C.Proxy{first, measured}}},
	)
	require.NoError(t, err)
	require.Equal(t, "first", group.Now())

	_, err = measured.URLTest(context.Background(), server.URL, nil)
	require.NoError(t, err)

	require.Equal(t, "first", group.Now())

	time.Sleep(unmeasuredPickHold)
	require.Equal(t, "measured", group.Now())
}
