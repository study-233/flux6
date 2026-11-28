package mobileapi

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"runtime"
	"time"

	"github.com/yourname/freev6/internal/app"
	"github.com/yourname/freev6/internal/warp"
)

func RegisterWarp(ctx context.Context) (string, error) {
	client := warp.NewClient(&http.Client{Timeout: 20 * time.Second})
	name := "Flux6"
	switch runtime.GOOS {
	case "android":
		name = "Flux6 Android"
	case "darwin":
		name = "Flux6 macOS"
	case "windows":
		name = "Flux6 Windows"
	}
	credential, err := app.RegisterWarp(ctx, client, name, nil)
	if err != nil {
		return "", err
	}
	data, err := json.Marshal(credential.Device)
	return string(data), err
}

func RenderWarpProfile(credentials string, campusTargets []string) (string, error) {
	if len(credentials) > 32*1024 || len(campusTargets) > 128 {
		return "", errors.New("invalid Flux6 configuration size")
	}
	var device warp.Device
	if json.Unmarshal([]byte(credentials), &device) != nil || warp.ValidateDevice(device) != nil {
		return "", errors.New("invalid saved WARP credentials")
	}
	preferences := app.DefaultProxyPreferences()
	preferences.CampusCIDRs = append([]string{}, campusTargets...)
	configuration, err := app.PrepareClientWarpConfiguration(preferences, warp.TunnelCredentials{
		PrivateKey: device.PrivateKey, PeerPublicKey: device.PeerPublicKey,
		IPv4: device.IPv4, IPv6: device.IPv6,
	})
	if err != nil {
		return "", err
	}
	encoded, err := json.Marshal(configuration)
	if err != nil {
		return "", err
	}
	var profile map[string]any
	if err := json.Unmarshal(encoded, &profile); err != nil {
		return "", err
	}
	profile["ipv6"] = true
	profile["dns"] = map[string]any{
		"enable": true, "ipv6": true, "enhanced-mode": "fake-ip",
		"fake-ip-range": "198.18.0.1/16", "fake-ip-filter": []string{"*.lan", "*.local"},
		"nameserver": []string{"system", "https://[2606:4700:4700::1111]/dns-query"},
	}
	data, err := json.Marshal(profile)
	return string(data), err
}
