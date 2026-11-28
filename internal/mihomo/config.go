package mihomo

import (
	"fmt"
	"net"
	"strings"

	"github.com/yourname/freev6/internal/warp"
)

var endpoints = []struct {
	Server string
	Port   int
}{
	{"2606:4700:103::1", 443}, {"2606:4700:103::1", 500},
	{"2606:4700:103::1", 1701}, {"2606:4700:103::1", 4500},
	{"2606:4700:103::1", 4443}, {"2606:4700:103::1", 8443}, {"2606:4700:103::1", 8095},
	{"2606:4700:103::2", 443}, {"2606:4700:103::2", 500},
	{"2606:4700:103::2", 1701}, {"2606:4700:103::2", 4500},
	{"2606:4700:103::2", 4443}, {"2606:4700:103::2", 8443}, {"2606:4700:103::2", 8095},
	{"2606:4700:104::1", 443}, {"2606:4700:104::1", 500},
	{"2606:4700:104::1", 1701}, {"2606:4700:104::1", 4500},
	{"2606:4700:104::1", 4443}, {"2606:4700:104::1", 8443}, {"2606:4700:104::1", 8095},
	{"2606:4700:104::2", 443}, {"2606:4700:104::2", 500},
	{"2606:4700:104::2", 1701}, {"2606:4700:104::2", 4500},
	{"2606:4700:104::2", 4443}, {"2606:4700:104::2", 8443}, {"2606:4700:104::2", 8095},
}

var ruleSets = []struct {
	Group string
	URL   string
}{
	{"🚀 节点选择", "https://raw.githubusercontent.com/cmliu/ACL4SSR/refs/heads/main/Clash/CFnat.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/LocalAreaNetwork.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/UnBan.list"},
	{"🛑 全球拦截", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/BanAD.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/GoogleCN.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/Ruleset/SteamCN.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/ProxyLite.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/cmliu/ACL4SSR/main/Clash/CMBlog.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/ChinaDomain.list"},
	{"🚀 节点选择", "https://raw.githubusercontent.com/ACL4SSR/ACL4SSR/master/Clash/ChinaCompanyIp.list"},
}

const (
	ModeRule   = "rule"
	ModeGlobal = "global"
	// ModeDirect = mihomo "Global direct connection": every connection goes
	// DIRECT, no rules matched. Developer-mode-only option in the GUI.
	ModeDirect      = "direct"
	PlatformWindows = "windows"
	PlatformDarwin  = "darwin"
)

type RenderOptions struct {
	CompactWarpRules bool
	// Empty preserves the established Windows configuration on every build host.
	Platform    string
	Mode        string
	CampusCIDRs []string
	Blacklist   []string
	DevMode     bool
	// ControllerSecret, when non-empty, becomes mihomo's external-controller
	// `secret` so only callers that know it can drive the API on 9090.
	// Empty leaves the rendered config byte-identical to pre-secret builds.
	ControllerSecret string
	// ChainProxies: imported user-owned outbounds appended to the config,
	// dialed through the selected MASQUE node and targeted by MATCH.
	// Empty keeps the rendered config byte-identical to non-chain builds.
	ChainProxies []ChainProxy
	// CloudNodes: 备用配置下发的出口节点。非空时不再渲染内置 28 个 WARP
	// 接入点，也不再要求 warp.Device（校园节点本身就是出口），分组全部由
	// 这些节点构成；规则、TUN、DNS、端口等骨架仍按本地生成。
	CloudNodes []ChainProxy
}

const configHeader = `# Cloudflare WARP over MASQUE - mihomo config
# needs mihomo Alpha
#
# contains 28 nodes
# take care of your private-key

mixed-port: 7890
allow-lan: false
log-level: error
external-controller: 127.0.0.1:9090
ipv6: true
unified-delay: true
tcp-concurrent: true
find-process-mode: 'always'

# 地理数据下载地址走大陆可达镜像（实测最快的 v6 入口；与
# internal/mihomo/geodata.go 的预置镜像链同族）。正常情况下启动前
# geosite/geoip/mmdb 已被 EnsureGeodata 预置，这里只在文件被删除
# 或 geo-auto-update 开启时生效。
geox-url:
  geoip: "https://v6.gh-proxy.org/https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geoip.dat"
  geosite: "https://v6.gh-proxy.org/https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geosite.dat"
  mmdb: "https://v6.gh-proxy.org/https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/country.mmdb"

profile:
  store-selected: true
  store-fake-ip: true

sniffer:
  enable: true
  sniff:
    HTTP:
      ports: [80, 8080-8880]
      override-destination: true
    TLS:
      ports: [443, 8443]
    QUIC:
      ports: [443, 8443]
  skip-domain:
    - '+.push.apple.com'
    - '+.apple.com'

dns:
  enable: true
  listen: 0.0.0.0:1053
  ipv6: true
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  fake-ip-filter:
    - '+.lan'
    - '+.local'
    - '*.msftconnecttest.com'
    - '*.msftncsi.com'
  default-nameserver:
    - 223.5.5.5
    - 119.29.29.29
    - 2606:4700:4700::1111
    - 2606:4700:4700::1001
    - 2400:3200::1
    - 2400:3200:baba::1
  nameserver:
    - https://223.5.5.5/dns-query
    - https://1.12.12.12/dns-query
    - 2606:4700:4700::1111
    - 2606:4700:4700::1001
    - 2400:3200::1
    - 2400:3200:baba::1
  proxy-server-nameserver:
    - https://223.5.5.5/dns-query
    - 2606:4700:4700::1111
    - 2400:3200::1
  nameserver-policy:
    'geosite:cn,private':
      - https://223.5.5.5/dns-query
      - https://1.12.12.12/dns-query
      - 2400:3200::1
      - 2400:3200:baba::1
    'geosite:geolocation-!cn':
      - https://1.1.1.1/dns-query
      - https://8.8.8.8/dns-query
      - 2606:4700:4700::1111
      - 2606:4700:4700::1001

`

func Render(w warp.Device) (string, error) {
	return RenderWithOptions(w, RenderOptions{Mode: ModeRule})
}

func RenderWithOptions(w warp.Device, options RenderOptions) (string, error) {
	if options.Platform != "" && options.Platform != PlatformWindows && options.Platform != PlatformDarwin {
		return "", fmt.Errorf("unsupported configuration platform %q", options.Platform)
	}
	cloud := len(options.CloudNodes) > 0
	// 校园模式下设备凭据完全用不上：网关由云端节点自己带，本地不需要
	// WARP 注册结果。空 Device 在校验阶段必须放行，否则学生永远启不了。
	if !cloud {
		for name, value := range map[string]string{"private key": w.PrivateKey, "peer public key": w.PeerPublicKey, "IPv4": w.IPv4, "IPv6": w.IPv6} {
			if strings.TrimSpace(value) == "" {
				return "", fmt.Errorf("missing %s", name)
			}
		}
	}
	if options.Mode == "" {
		options.Mode = ModeRule
	}
	if options.Mode != ModeRule && options.Mode != ModeGlobal && options.Mode != ModeDirect {
		return "", fmt.Errorf("unsupported mihomo mode %q", options.Mode)
	}
	policyRules, err := RoutingRules(options.CampusCIDRs, options.Blacklist)
	if err != nil {
		return "", err
	}

	var b strings.Builder
	header := configHeader
	if options.Platform == PlatformDarwin {
		header = strings.Replace(header, "listen: 0.0.0.0:1053", "listen: 127.0.0.1:1053", 1)
		catalog, err := PinnedGeodata()
		if err != nil {
			return "", err
		}
		for _, asset := range catalog.Assets {
			legacy := "https://v6.gh-proxy.org/https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/" + asset.SourceName
			header = strings.Replace(header, legacy, catalog.SourceURLs(asset)[0], 1)
		}
		// Mac prepares a complete pinned set before launch. The service must
		// verify its private copy; core-side automatic updates bypass that check.
		header = "geo-auto-update: false\n" + header
	}
	b.WriteString(header)
	if options.ControllerSecret != "" {
		// Top-level YAML key: placement is irrelevant to mihomo, keeping it
		// next to external-controller in the header would require splitting
		// the const template for no functional gain.
		fmt.Fprintf(&b, "secret: %q\n\n", options.ControllerSecret)
	}
	// device: 固定 TUN 适配器显示名，供 ICS 热点共享（internal/network/ics）
	// 按名识别 Flux6 的虚拟网卡，不依赖 mihomo 默认名。
	deviceLine, strictRouteLine := "  device: FreeV6TUN\n", "  strict-route: true\n"
	if options.Platform == PlatformDarwin {
		// Let mihomo allocate an available utun. Windows strict-route behavior
		// is not a substitute for the native service's DNS transaction.
		deviceLine, strictRouteLine = "", ""
	}
	fmt.Fprintf(&b, "mode: %s\n\ntun:\n  enable: true\n%s  stack: mixed\n  auto-route: true\n  auto-detect-interface: true\n%s  dns-hijack:\n    - any:53\n    - tcp://any:53\n\nproxies:\n", options.Mode, deviceLine, strictRouteLine)
	var names []string
	if cloud {
		// 校园模式：云端节点即出口，不渲染内置接入点，也不叠链式代理
		// （两种模式改的是同一个出口，叠加只会让"到底走的哪条"不可解释）。
		for _, node := range options.CloudNodes {
			names = append(names, node.Name)
			writeChainProxyBlock(&b, node.YAML)
		}
	} else {
		for _, endpoint := range endpoints {
			name := endpointName(endpoint.Server, endpoint.Port)
			names = append(names, name)
			fmt.Fprintf(&b, "  - name: %s\n    type: masque\n    server: \"%s\"\n    port: %d\n    private-key: %s\n    public-key: %s\n    ip: %s\n    ipv6: %s\n    mtu: 1280\n    udp: true\n    remote-dns-resolve: true\n    dns: [1.1.1.1, 2606:4700:4700::1111]\n", name, endpoint.Server, endpoint.Port, w.PrivateKey, w.PeerPublicKey, w.IPv4, w.IPv6)
		}
		// 链式代理：自带 dialer-proxy 的重发射块追加进同一 proxies 列表
		// （缩进对齐既有 2 空格项，混缩进是 YAML 解析错误）
		for _, chain := range options.ChainProxies {
			writeChainProxyBlock(&b, chain.YAML)
		}
	}

	b.WriteString("\nproxy-groups:\n")
	b.WriteString("  - name: 🚀 节点选择\n    type: select\n    proxies:\n      - ♻️ 自动选择\n      - 🔄 故障转移\n      - ☑️ 手动切换\n\n")
	if options.Platform == PlatformDarwin && len(options.ChainProxies) > 0 {
		fmt.Fprintf(&b, "  - name: GLOBAL\n    type: select\n    proxies:\n      - %s\n\n", ChainGroup)
	} else {
		b.WriteString("  - name: GLOBAL\n    type: select\n    proxies:\n      - ♻️ 自动选择\n      - 🔄 故障转移\n      - ☑️ 手动切换\n\n")
	}
	writeProxyGroup(&b, "☑️ 手动切换", "select", "", names)
	writeProxyGroup(&b, "♻️ 自动选择", "url-test", "    url: http://www.gstatic.com/generate_204\n    interval: 300\n    tolerance: 50\n    lazy: false\n", names)
	writeProxyGroup(&b, "🔄 故障转移", "fallback", "    url: http://www.gstatic.com/generate_204\n    interval: 180\n", names)
	if len(options.ChainProxies) > 0 {
		writeChainGroup(&b, options.ChainProxies)
	}
	b.WriteString("  - name: 🛑 全球拦截\n    type: select\n    proxies:\n      - REJECT\n\n")
	b.WriteString("  - name: 🐟 漏网之鱼\n    type: select\n    proxies:\n      - 🚀 节点选择\n      - ♻️ 自动选择\n\n")

	// 链式模式 = 全流量经自有代理：国内规则集原来只通向接入点（WARP
	// 出口），与 MATCH→链式 形成“国内走 WARP、其他走自有代理”的出口
	// 分裂，且规则集后台拉取还会绕链外联。链式启用时整体不渲染
	// providers 与 RULE-SET 规则，非豁免流量统一 MATCH→🔗。
	if len(options.ChainProxies) == 0 {
		b.WriteString("rule-providers:\n")
		for i, ruleSet := range ruleSets {
			if options.CompactWarpRules && ruleSet.Group == "🚀 节点选择" {
				continue
			}
			fmt.Fprintf(&b, "  rule%02d:\n    type: http\n    behavior: classical\n    format: text\n    interval: 86400\n    url: %s\n    path: ./ruleset/rule%02d.list\n", i, ruleSet.URL, i)
		}
	}
	b.WriteString("\nrules:\n")
	for _, rule := range policyRules {
		if options.DevMode && strings.HasSuffix(rule, ",REJECT") {
			continue
		}
		fmt.Fprintf(&b, "  - %s\n", rule)
	}
	if len(options.ChainProxies) == 0 {
		for i, ruleSet := range ruleSets {
			if options.CompactWarpRules && ruleSet.Group == "🚀 节点选择" {
				continue
			}
			fmt.Fprintf(&b, "  - RULE-SET,rule%02d,%s\n", i, ruleSet.Group)
		}
	}
	b.WriteString("  - GEOIP,LAN,DIRECT,no-resolve\n")
	// 链式启用时全部流量（白名单/黑名单除外）先过自有代理；
	// 未启用保持原状。
	matchTarget := "🚀 节点选择"
	if len(options.ChainProxies) > 0 {
		matchTarget = ChainGroup
	}
	fmt.Fprintf(&b, "  - MATCH,%s\n", matchTarget)
	if len(options.ChainProxies) > 0 || cloud {
		// UDP 泄露兜底（能力自适应，依赖 mihomo match() 的 skip-continue 语义）：
		// 命中 MATCH 后，若所选节点不支持 UDP（如 VLESS+WS，备用配置下发的
		// CF Worker 节点正是这种），mihomo 会跳过该规则继续向后找，最终落到
		// DIRECT —— 这正是真实 IP 经 QUIC/WebRTC 泄露的路径。把本规则放在
		// MATCH 之后：
		//   · 节点支持 UDP → MATCH 直接返回，根本走不到这里 → UDP 照常转发
		//     （兼容 hysteria/tuic 等支持 UDP 的节点）；
		//   · 节点不支持 UDP → MATCH 被跳过 → 此处 REJECT 干净拒绝，浏览器
		//     QUIC 失败自动回落 TCP 走节点 —— 底线：绝不直连泄露。
		// REJECT 适配器本身支持 UDP，不会再被 skip。
		//
		// 校园/备用配置同样需要这条：没有它，Chrome 对 CF 系站点的 HTTP/3
		// 请求会绕过节点直连，用户看到的就是"开了免流但出口还是本机 IP"。
		b.WriteString("  - NETWORK,UDP,REJECT\n")
	}
	return b.String(), nil
}

// RoutingRules builds the ordered domain and campus rules used by the profile editor and renderer.
func RoutingRules(campus, blocked []string) ([]string, error) {
	targets, err := normalizeCampusTargets(campus)
	if err != nil {
		return nil, err
	}
	domains, err := normalizeBlacklist(blocked)
	if err != nil {
		return nil, err
	}
	rules := make([]string, 0, len(domains)+len(targets))
	for _, domain := range domains {
		rules = append(rules, "DOMAIN-SUFFIX,"+domain+",REJECT")
	}
	for _, target := range targets {
		switch {
		case !strings.Contains(target, "/"):
			rules = append(rules, "DOMAIN-SUFFIX,"+target+",DIRECT")
		case strings.Contains(target, ":"):
			rules = append(rules, "IP-CIDR6,"+target+",DIRECT,no-resolve")
		default:
			rules = append(rules, "IP-CIDR,"+target+",DIRECT,no-resolve")
		}
	}
	return rules, nil
}

// ValidateCampusTarget accepts either an IP CIDR (10.0.0.0/8, 2001:db8::/48)
// or a bare domain (pku.edu.cn) whose subdomains are handled together with it.
func ValidateCampusTarget(value string) error {
	target := strings.TrimSpace(strings.ToLower(value))
	if target == "" {
		return fmt.Errorf("empty campus entry")
	}
	if strings.Contains(target, "/") {
		if _, _, err := net.ParseCIDR(target); err != nil {
			return fmt.Errorf("invalid campus CIDR %q: %w", target, err)
		}
		return nil
	}
	if !validDomain(target) {
		return fmt.Errorf("invalid campus domain %q", target)
	}
	return nil
}

func validDomain(domain string) bool {
	if len(domain) > 253 || !strings.Contains(domain, ".") ||
		strings.HasPrefix(domain, ".") || strings.HasSuffix(domain, ".") {
		return false
	}
	for _, label := range strings.Split(domain, ".") {
		if len(label) == 0 || len(label) > 63 {
			return false
		}
		for i := 0; i < len(label); i++ {
			char := label[i]
			if (char >= 'a' && char <= 'z') || (char >= '0' && char <= '9') {
				continue
			}
			if char == '-' && i > 0 && i < len(label)-1 {
				continue
			}
			return false
		}
	}
	return true
}

func normalizeCampusTargets(values []string) ([]string, error) {
	result := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		target := strings.TrimSpace(strings.ToLower(value))
		if target == "" {
			continue
		}
		if err := ValidateCampusTarget(target); err != nil {
			return nil, err
		}
		if seen[target] {
			continue
		}
		seen[target] = true
		result = append(result, target)
	}
	return result, nil
}

// ValidateDomain reports whether value is a bare domain such as pku.edu.cn.
// Blacklist entries are domain-only: each blocks the domain and its subdomains.
func ValidateDomain(value string) error {
	target := strings.TrimSpace(strings.ToLower(value))
	if target == "" {
		return fmt.Errorf("empty domain")
	}
	if !validDomain(target) {
		return fmt.Errorf("invalid domain %q", target)
	}
	return nil
}

func normalizeBlacklist(values []string) ([]string, error) {
	result := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		target := strings.TrimSpace(strings.ToLower(value))
		if target == "" {
			continue
		}
		if err := ValidateDomain(target); err != nil {
			return nil, err
		}
		if seen[target] {
			continue
		}
		seen[target] = true
		result = append(result, target)
	}
	return result, nil
}

func writeProxyGroup(b *strings.Builder, name, groupType, options string, names []string) {
	fmt.Fprintf(b, "  - name: %s\n    type: %s\n", name, groupType)
	b.WriteString(options)
	b.WriteString("    proxies:\n")
	for _, proxyName := range names {
		fmt.Fprintf(b, "      - %s\n", proxyName)
	}
	b.WriteString("\n")
}

func endpointName(server string, port int) string {
	parts := strings.Split(server, ":")
	segment := parts[2]
	tail := parts[len(parts)-1]
	return fmt.Sprintf("%s-%s-%d", segment, tail, port)
}

// LegacyWarpProviderURLs identifies the numbered providers shipped in 0.2.0.
func LegacyWarpProviderURLs() []string {
	urls := make([]string, len(ruleSets))
	for i, provider := range ruleSets {
		urls[i] = provider.URL
	}
	return urls
}
