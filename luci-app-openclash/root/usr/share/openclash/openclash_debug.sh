#!/bin/sh
. /lib/functions.sh
. /usr/share/openclash/ruby.sh
. /usr/share/openclash/uci.sh

set_lock() {
   exec 9>"/tmp/lock/openclash_debug.lock" 2>/dev/null
   flock -n 9 2>/dev/null
}

ipk_v()
{
   if [ -x "/bin/opkg" ]; then
      echo $(opkg status "$1" 2>/dev/null |grep 'Version' |awk -F ': ' '{print $2}' 2>/dev/null)
   elif [ -x "/usr/bin/apk" ]; then
      echo $(apk list "$1" 2>/dev/null |grep 'installed' | grep -oE '\d+(\.\d+)*' | head -1)
   fi
}

diagnostic_log_summary() {
   awk '{
      line = tolower($0)
      if (line ~ /level=(fatal|panic|error)|\[(fatal|panic|error)\]/) errors++
      else if (line ~ /level=warn|\[warn(ing)?\]/) warnings++
      else if (line ~ /level=debug|\[debug\]/) debug++
      else if (line ~ /level=info|\[info\]/) info++
      else other++
   } END {
      printf "Total=%d Error=%d Warning=%d Info=%d Debug=%d Other=%d\n", NR, errors, warnings, info, debug, other
   }'
}

diagnostic_file_summary() {
   if [ -f "$1" ]; then
      awk 'NF && $1 !~ /^#/ { n++ } END { printf "有效行数 %d\n", n }' "$1"
   else
      echo "文件不存在"
   fi
}

set_lock || exit 1

umask 077
DEBUG_LOG=$(mktemp /tmp/openclash_debug.XXXXXX) || exit 1
trap 'rm -f "$DEBUG_LOG"' EXIT
trap 'exit 1' HUP INT TERM
LOGTIME=$(echo $(date "+%Y-%m-%d %H:%M:%S"))
enable_custom_dns=$(uci_get_config "enable_custom_dns")
enable_custom_clash_rules=$(uci_get_config "enable_custom_clash_rules")
ipv6_enable=$(uci_get_config "ipv6_enable")
ipv6_dns=$(uci_get_config "ipv6_dns")
enable_redirect_dns=$(uci_get_config "enable_redirect_dns")
disable_masq_cache=$(uci_get_config "disable_masq_cache")
proxy_mode=$(uci_get_config "proxy_mode")
intranet_allowed=$(uci_get_config "intranet_allowed")
enable_udp_proxy=$(uci_get_config "enable_udp_proxy")
enable_rule_proxy=$(uci_get_config "enable_rule_proxy")
en_mode=$(uci_get_config "en_mode")
RAW_CONFIG_FILE=$(uci_get_config "config_path")
CONFIG_FILE="/etc/openclash/$(uci_get_config "config_path" |awk -F '/' '{print $5}' 2>/dev/null)"
core_model=$(uci_get_config "core_version")
if [ -x "/bin/opkg" ]; then
   cpu_model=$(opkg status libc 2>/dev/null |grep 'Architecture' |awk -F ': ' '{print $2}' 2>/dev/null)
elif [ -x "/usr/bin/apk" ]; then
   cpu_model=$(apk list libc 2>/dev/null|awk '{print $2}')
fi
core_meta_version=$(/etc/openclash/core/clash_meta -v 2>/dev/null |awk -F ' ' '{print $3}' |head -1 2>/dev/null)
op_version=$(ipk_v "luci-app-openclash")
china_ip_route=$(uci_get_config "china_ip_route")
china_ip_route_domain_source=$(uci_get_config "china_ip_route_domain_source" || echo "mrs")
case "$china_ip_route_domain_source" in
   mrs|geosite) ;;
   *) china_ip_route_domain_source="mrs" ;;
esac
common_ports=$(uci_get_config "common_ports")
router_self_proxy=$(uci_get_config "router_self_proxy")
core_type=$(uci_get_config "core_type" || echo "Dev")
da_password=$(uci_get_config "dashboard_password")
cn_port=$(uci_get_config "cn_port")
stack_type=$(uci_get_config "stack_type")
delay_start=$(uci_get_config "delay_start")
log_size=$(uci_get_config "log_size")
bypass_gateway_compatible=$(uci_get_config "bypass_gateway_compatible")
disable_quic_go_gso=$(uci_get_config "disable_quic_go_gso")
disable_tun_gso=$(uci_get_config "disable_tun_gso")
small_flash_memory=$(uci_get_config "small_flash_memory")
enable_meta_sniffer=$(uci_get_config "enable_meta_sniffer")
enable_respect_rules=$(uci_get_config "enable_respect_rules")
skip_proxy_address=$(uci_get_config "skip_proxy_address")
disable_udp_quic=$(uci_get_config "disable_udp_quic")
lan_ac_mode=$(uci_get_config "lan_ac_mode")
ipv6_mode=$(uci_get_config "ipv6_mode")
china_ip6_route=$(uci_get_config "china_ip6_route")
dnsmasq_default_resolvfile=$(uci_get_config "default_resolvfile")

if [ -z "$RAW_CONFIG_FILE" ] || [ ! -f "$RAW_CONFIG_FILE" ]; then
   for file_name in /etc/openclash/config/*
   do
      if [ -f "$file_name" ]; then
         RAW_CONFIG_FILE=$file_name
         CONFIG_NAME=$(echo "$RAW_CONFIG_FILE" |awk -F '/' '{print $5}' 2>/dev/null)
         CONFIG_FILE="/etc/openclash/$CONFIG_NAME"
         break
      fi
   done
fi

ts_cf()
{
   if [ "$1" = "0" ] || [ -z "$1" ]; then
      echo "停用"
   else
      echo "启用"
   fi
}

ts_re()
{
   if [ -z "$1" ]; then
      echo "未安装"
   else
      echo "已安装 ($1)"
  fi
}

dns_re()
{
   if [ "$1" = "1" ]; then
      echo "Dnsmasq 转发"
   elif [ "$1" = "2" ]; then
      echo "Firewall 转发"
   else
      echo "停用"
   fi
}

ipv6_mode_name()
{
   case "$1" in
      0) echo "TProxy 模式" ;;
      1) echo "Redirect 模式" ;;
      2) echo "TUN 模式" ;;
      3) echo "Mix 混合模式" ;;
      *) echo "未知" ;;
   esac
}

cat > "$DEBUG_LOG" <<-EOF
# OpenClash 调试日志

> 生成时间: $LOGTIME
> 插件版本: ${op_version:-未知}
> 隐私提示: 上传此日志前请注意检查、屏蔽公网IP、节点、密码等相关敏感信息

## 系统信息

| 项目 | 值 |
|------|----|
| 主机型号 | $(cat /tmp/sysinfo/model 2>/dev/null) |
| 固件版本 | $(cat /usr/lib/os-release 2>/dev/null |grep OPENWRT_RELEASE 2>/dev/null |awk -F '"' '{print $2}' 2>/dev/null) |
| LuCI版本 | $(ipk_v "luci") |
| 内核版本 | $(uname -r 2>/dev/null) |
| 处理器架构 | $cpu_model |
| 系统运行时间 | $(uptime 2>/dev/null) |
| IPV6-DHCP | $(uci -q get dhcp.lan.dhcpv6 || echo "未配置") |
| DNS劫持 | $(dns_re "$enable_redirect_dns") |
| TFO 黑洞超时（秒） | $(cat /proc/sys/net/ipv4/tcp_fastopen_blackhole_timeout_sec 2>/dev/null || echo "不支持") |
| br_netfilter 网桥回调 | IPv4=$(cat /proc/sys/net/bridge/bridge-nf-call-iptables 2>/dev/null || echo "未加载") IPv6=$(cat /proc/sys/net/bridge/bridge-nf-call-ip6tables 2>/dev/null || echo "未加载") |

### 磁盘与内存

\`\`\`bash
# df -h / /tmp /etc/openclash
$(df -h / /tmp /etc/openclash 2>/dev/null)
\`\`\`

\`\`\`bash
# free -m
$(free -m 2>/dev/null)
\`\`\`

\`\`\`bash
# cat /proc/meminfo | grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree)'
$(cat /proc/meminfo 2>/dev/null | grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree)')
\`\`\`

### Dnsmasq 配置

\`\`\`bash
# Dnsmasq 数值设置
$(for opt in noresolv localservice rebind_protection filter_aaaa cachesize port; do
   value=$(uci -q get "dhcp.@dnsmasq[0].$opt")
   case "$value" in ''|*[!0-9]*) continue ;; esac
   printf '%s=%s\n' "$opt" "$value"
done)
\`\`\`
EOF

cat >> "$DEBUG_LOG" <<-EOF

## 依赖检查

| 依赖 | 状态 |
|------|------|
| dnsmasq-full | $(ts_re "$(ipk_v "dnsmasq-full")") |
| dnsmasq-full(ipset) | $(ts_re "$(dnsmasq --version |grep -v no-ipset |grep ipset)") |
| dnsmasq-full(nftset) | $(ts_re "$(dnsmasq --version |grep nftset)") |
| curl | $(ts_re "$(ipk_v "curl")") |
| ca-bundle | $(ts_re "$(ipk_v "ca-bundle")") |
| ipset | $(ts_re "$(ipk_v "ipset")") |
| ip-full | $(ts_re "$(ipk_v "ip-full")") |
| ruby | $(ts_re "$(ipk_v "ruby")") |
| ruby-yaml | $(ts_re "$(ipk_v "ruby-yaml")") |
| ruby-psych | $(ts_re "$(ipk_v "ruby-psych")") |
| ruby-pstore | $(ts_re "$(ipk_v "ruby-pstore")") |
| ruby功能测试 | $(ruby -e "require 'yaml'; YAML.load('test: ok'); puts '正常'" 2>/dev/null || echo "异常") |
| kmod-tun(TUN模式) | $(ts_re "$(ipk_v "kmod-tun")") |
| luci-compat | $(ts_re "$(ipk_v "luci-compat")") |
| kmod-inet-diag | $(ts_re "$(ipk_v "kmod-inet-diag")") |
| unzip | $(ts_re "$(ipk_v "unzip")") |
EOF
if [ -n "$(command -v fw4)" ]; then
cat >> "$DEBUG_LOG" <<-EOF
| kmod-nft-tproxy | $(ts_re "$(ipk_v kmod-nft-tproxy)") |
EOF
else
cat >> "$DEBUG_LOG" <<-EOF
| iptables-mod-tproxy | $(ts_re "$(ipk_v "iptables-mod-tproxy")") |
| kmod-ipt-tproxy | $(ts_re "$(ipk_v "kmod-ipt-tproxy")") |
| iptables-mod-extra | $(ts_re "$(ipk_v "iptables-mod-extra")") |
| kmod-ipt-extra | $(ts_re "$(ipk_v "kmod-ipt-extra")") |
| kmod-ipt-nat | $(ts_re "$(ipk_v "kmod-ipt-nat")") |
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

### 内核模块加载状态

\`\`\`bash
# lsmod | grep -E 'tun|tproxy|inet_diag'
$(lsmod | grep -E 'tun|tproxy|inet_diag' 2>/dev/null || echo "无相关模块")
\`\`\`
EOF

#core
cat >> "$DEBUG_LOG" <<-EOF

## 内核检查

| 项目 | 值 |
|------|----|
EOF
if pidof clash >/dev/null; then
cat >> "$DEBUG_LOG" <<-EOF
| 运行状态 | 运行中 |
| 运行内核 | $core_type |
| 进程pid | $(pidof clash) |
| 运行用户 | $(ps |grep "/etc/openclash/clash" |grep -v grep |awk '{print $2}' 2>/dev/null) |
EOF
else
cat >> "$DEBUG_LOG" <<-EOF
| 运行状态 | 未运行 |
EOF
fi
if [ "$core_model" = "0" ]; then
   core_model="未选择架构"
fi
cat >> "$DEBUG_LOG" <<-EOF
| 已选择的架构 | $core_model |
| Meta 内核版本 | $core_meta_version |
EOF

if [ ! -f "/etc/openclash/core/clash_meta" ]; then
cat >> "$DEBUG_LOG" <<-EOF
| Meta 内核文件 | 不存在 |
EOF
else
cat >> "$DEBUG_LOG" <<-EOF
| Meta 内核文件 | 存在 |
EOF
fi
if [ ! -x "/etc/openclash/core/clash_meta" ]; then
cat >> "$DEBUG_LOG" <<-EOF
| Meta 内核运行权限 | 否 |
EOF
else
cat >> "$DEBUG_LOG" <<-EOF
| Meta 内核运行权限 | 正常 |
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## GEO 数据文件

\`\`\`bash
# ls -lh /etc/openclash/Country.mmdb /etc/openclash/GeoIP.dat /etc/openclash/GeoSite.dat /etc/openclash/ASN.mmdb
$(ls -lh /etc/openclash/Country.mmdb /etc/openclash/GeoIP.dat /etc/openclash/GeoSite.dat /etc/openclash/ASN.mmdb 2>/dev/null)
\`\`\`

## 模型、缓存文件状态

| 文件 | 状态 |
|------|------|
| Model.bin | $(ls -lh /etc/openclash/Model.bin 2>/dev/null || echo "不存在") |
| cache.db | $(ls -lh /etc/openclash/cache.db 2>/dev/null || echo "不存在") |

## 冲突插件检测

\`\`\`bash
# 仅显示匹配到的插件名
$(ps | awk '!/awk/ {for (i=1;i<=NF;i++) if (match($i,/passwall|ssr-plus|bypass|helloworld/)) seen[substr($i,RSTART,RLENGTH)]=1}
   END {for (plugin in seen) {print plugin; found=1} if (!found) print "未检测到冲突插件"}')
\`\`\`
EOF

cat >> "$DEBUG_LOG" <<-EOF

## 插件设置

| 设置项 | 值 |
|--------|----|
| 当前配置文件 | $([ -f "$RAW_CONFIG_FILE" ] && echo 存在 || echo 不存在) |
| 启动配置文件 | $([ -f "$CONFIG_FILE" ] && echo 存在 || echo 不存在) |
| 运行模式 | $en_mode |
| TUN/混合标记 | $(case "$en_mode_tun" in 1) echo "全TUN";; 2) echo "混合";; *) echo "未启用";; esac) |
| 默认代理模式 | $proxy_mode |
| UDP流量转发 | $(ts_cf "$enable_udp_proxy") |
| IPv6 UDP流量转发 | $(ts_cf "$enable_v6_udp_proxy") |
| TProxy 端口 | $(uci_get_config "tproxy_port" || echo 7895) |
| 自定义DNS | $(ts_cf "$enable_custom_dns") |
| IPV6代理 | $(ts_cf "$ipv6_enable") |
| IPV6-DNS解析 | $(ts_cf "$ipv6_dns") |
| 禁用Dnsmasq缓存 | $(ts_cf "$disable_masq_cache") |
| 自定义规则 | $(ts_cf "$enable_custom_clash_rules") |
| 仅允许内网 | $(ts_cf "$intranet_allowed") |
| 仅代理命中规则流量 | $(ts_cf "$enable_rule_proxy") |
| 仅允许常用端口流量 | $(ts_cf "$common_ports") |
| 绕过中国大陆IP | $(ts_cf "$china_ip_route") |
| 中国大陆域名数据源 | $china_ip_route_domain_source |
| 路由本机代理 | $(ts_cf "$router_self_proxy") |
| TUN堆栈类型 | ${stack_type:-mips} |
| 启动延迟 | ${delay_start:-0}秒 |
| 日志大小 | ${log_size:-1024}KB |
| 旁路由兼容 | $(ts_cf "$bypass_gateway_compatible") |
| 禁用quic-go GSO | $(ts_cf "$disable_quic_go_gso") |
| 禁用TUN GSO | $(ts_cf "$disable_tun_gso") |
| 小闪存模式 | $(ts_cf "$small_flash_memory") |
| 域名嗅探 | $(ts_cf "$enable_meta_sniffer") |
| DNS代理 | $(ts_cf "$enable_respect_rules") |
| 绕过服务器地址 | $(ts_cf "$skip_proxy_address") |
| 禁用QUIC | $(ts_cf "$disable_udp_quic") |
| 访问控制模式 | $([ "$lan_ac_mode" = "1" ] && echo "White" || echo "Black") |
| IPv6模式 | $(ipv6_mode_name "$ipv6_mode") |
| 绕过IPv6区域 | $(ts_cf "$china_ip6_route") |

EOF

cat >> "$DEBUG_LOG" <<-EOF

## Cron 定时任务

\`\`\`bash
# crontab -l | grep -i openclash
$(crontab -l 2>/dev/null | awk 'tolower($0) ~ /openclash/ && $1 !~ /^#/ {n++} END {print "任务数量", n+0}')
\`\`\`

## 覆写模块设置

\`\`\`bash
# 覆写选项数量
$(uci -q show 'openclash.@overwrite[0]' | awk '/^openclash\.@overwrite\[0\]\./ {n++} END {print "选项数量", n+0}')
\`\`\`

EOF

if [ "$enable_custom_clash_rules" -eq 1 ]; then
cat >> "$DEBUG_LOG" <<-EOF

## 自定义规则 一 （优先匹配）

\`\`\`bash
# diagnostic_file_summary /etc/openclash/custom/openclash_custom_rules.list
EOF
diagnostic_file_summary /etc/openclash/custom/openclash_custom_rules.list >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

## 自定义规则 二 （扩展匹配）

\`\`\`bash
# diagnostic_file_summary /etc/openclash/custom/openclash_custom_rules_2.list
EOF
diagnostic_file_summary /etc/openclash/custom/openclash_custom_rules_2.list >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## 配置文件

\`\`\`yaml
# 配置摘要，仅保留开关、端口与项目数量
EOF
summary_config="$CONFIG_FILE"
[ -f "$summary_config" ] || summary_config="$RAW_CONFIG_FILE"
ruby_read "$summary_config" ".each_with_object({}) { |(k,v),out|
  if %w[ipv6 allow-lan unified-delay tcp-concurrent].include?(k) && [true,false].include?(v)
    out[k] = v
  elsif %w[port socks-port mixed-port tproxy-port redir-port].include?(k) && Integer === v
    out[k] = v
  elsif %w[proxies proxy-groups proxy-providers rules rule-providers listeners].include?(k) && (Array === v || Hash === v)
    out[k + '-count'] = v.size
  end
}.to_yaml" 2>/dev/null >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

#custom overwrite
cat >> "$DEBUG_LOG" <<-EOF

## 自定义覆写设置

\`\`\`bash
# diagnostic_file_summary /etc/openclash/custom/openclash_custom_overwrite.sh
EOF
diagnostic_file_summary /etc/openclash/custom/openclash_custom_overwrite.sh >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

#firewall
cat >> "$DEBUG_LOG" <<-EOF

## 自定义防火墙设置

\`\`\`bash
# diagnostic_file_summary /etc/openclash/custom/openclash_custom_firewall_rules.sh
EOF
diagnostic_file_summary /etc/openclash/custom/openclash_custom_firewall_rules.sh >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

if [ -n "$(command -v fw4)" ]; then
cat >> "$DEBUG_LOG" <<-EOF

## NFTABLES 防火墙设置

\`\`\`bash
# nft list chain inet fw4 (all chains)
EOF
   for nft in "input" "forward" "dstnat" "srcnat" "nat_output" "mangle_prerouting" "mangle_output"; do
      nft list chain inet fw4 "$nft" >> "$DEBUG_LOG" 2>/dev/null && echo "" >> "$DEBUG_LOG"
   done >/dev/null 2>&1
   for nft in "openclash" "openclash_mangle" "openclash_mangle_output" "openclash_output" "openclash_post" "openclash_wan_input" "openclash_dns_hijack" "openclash_dns_redirect" "openclash_v6" "openclash_mangle_v6" "openclash_mangle_output_v6" "openclash_output_v6" "openclash_post_v6" "openclash_wan6_input"; do
      nft list chain inet fw4 "$nft" >> "$DEBUG_LOG" 2>/dev/null && echo "" >> "$DEBUG_LOG"
   done >/dev/null 2>&1
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
else
cat >> "$DEBUG_LOG" <<-EOF

## IPTABLES 防火墙设置

### IPv4 NAT chain

\`\`\`bash
# iptables-save -t nat
EOF
iptables-save -t nat >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### IPv4 Mangle chain

\`\`\`bash
# iptables-save -t mangle
EOF
iptables-save -t mangle >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### IPv4 Filter chain

\`\`\`bash
# iptables-save -t filter
EOF
iptables-save -t filter >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### IPv6 NAT chain

\`\`\`bash
# ip6tables-save -t nat
EOF
ip6tables-save -t nat >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### IPv6 Mangle chain

\`\`\`bash
# ip6tables-save -t mangle
EOF
ip6tables-save -t mangle >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### IPv6 Filter chain

\`\`\`bash
# ip6tables-save -t filter
EOF
ip6tables-save -t filter >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

#br_netfilter & tproxy
cat >> "$DEBUG_LOG" <<-EOF

## br_netfilter 与 TPROXY 状态

> \`bridge-nf-call-*\` 为 1 时 br_netfilter 会提前接管网桥流量，nft/iptables 的 TPROXY 可能挂不上套接字（IPv6 表现为证书错误，IPv4 表现为连接超时）；OpenClash 使用 TPROXY 时启动阶段会把它置 0，因此这里的值若仍为 1，通常是启动后被 Docker、QSDK \`qca-nss-ecm\` 或 \`sysctl.d\` 改回去了（该开关同时决定 nft \`ip\`/\`inet\` 族是否看到网桥帧，fw4 与 fw3 一样受它控制；nft \`bridge\` 族不受影响）

### 网桥回调开关

\`\`\`bash
# cat /proc/sys/net/bridge/bridge-nf-call-iptables /proc/sys/net/bridge/bridge-nf-call-ip6tables
EOF
if [ -e "/proc/sys/net/bridge/bridge-nf-call-iptables" ]; then
   brnf4=$(cat /proc/sys/net/bridge/bridge-nf-call-iptables 2>/dev/null)
   brnf6=$(cat /proc/sys/net/bridge/bridge-nf-call-ip6tables 2>/dev/null)
   echo "IPv4: ${brnf4}" >> "$DEBUG_LOG"
   echo "IPv6: ${brnf6}" >> "$DEBUG_LOG"
   if [ "$brnf4" != "0" ] || [ "$brnf6" != "0" ]; then
      echo "提示: 存在非 0 值，透明代理（TPROXY）可能失效，可执行 openclash restart 让插件重新置 0，或用下面的 sysctl 来源定位是谁改回的" >> "$DEBUG_LOG"
   fi
else
   echo "br_netfilter 未加载" >> "$DEBUG_LOG"
fi
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### 模块与 sysctl 来源

\`\`\`bash
# lsmod | grep -Ei 'br_netfilter|tproxy'
# grep -rIn 'bridge-nf-call' /etc/sysctl.conf /etc/sysctl.d/
EOF
lsmod 2>/dev/null | grep -Ei 'br_netfilter|tproxy' >> "$DEBUG_LOG"
grep -rIn 'bridge-nf-call' /etc/sysctl.conf /etc/sysctl.d/ >> "$DEBUG_LOG" 2>/dev/null
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### 网桥 per-bridge 开关

\`\`\`bash
# ip -d link show type bridge
EOF
ip -d link show type bridge > /tmp/openclash_brnf_bridge.log 2>/dev/null
if [ -s "/tmp/openclash_brnf_bridge.log" ]; then
   cat /tmp/openclash_brnf_bridge.log >> "$DEBUG_LOG"
else
   echo "（当前 ip 命令不支持读取 per-bridge 开关，可用 ip link set dev <网桥> type bridge nf_call_iptables 0/1 手动设置）" >> "$DEBUG_LOG"
fi
rm -f /tmp/openclash_brnf_bridge.log
tproxy_port=$(uci_get_config "tproxy_port")
[ -z "$tproxy_port" ] && tproxy_port="7895"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### 端口监听与原端口(443)连接

\`\`\`bash
# netstat -lntup | grep -E ':(${tproxy_port}|443) '
# netstat -tnp | grep -E ':443 ' | head -20
EOF
netstat -lntup 2>/dev/null | grep -E ":(${tproxy_port}|443) " >> "$DEBUG_LOG"
netstat -tnp 2>/dev/null | grep -E ':443 ' | head -20 >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

### iptables TPROXY 规则计数

\`\`\`bash
# iptables -t mangle -vnL openclash
# ip6tables -t mangle -vnL openclash
EOF
iptables -t mangle -vnL openclash >> "$DEBUG_LOG" 2>/dev/null
ip6tables -t mangle -vnL openclash >> "$DEBUG_LOG" 2>/dev/null
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

if [ -n "$(command -v fw4)" ]; then
cat >> "$DEBUG_LOG" <<-EOF

## NFT Sets 状态

\`\`\`bash
# nft list sets inet fw4
EOF
nft list sets inet fw4 2>/dev/null | sed -n '/^table inet fw4 {/,/^}/p' | awk '
/elements = \{/ { in_el=1; el=0; trunc=0; indent=""; elem_indent=$0; sub(/[^[:space:]].*/, "", elem_indent); print; if (/[[:space:]]+\}[[:space:]]*$/) in_el=0; next }
in_el && /\}/ { in_el=0; if (trunc) { print indent "..."; print elem_indent "}" } else print; next }
in_el {
    if (!indent) { match($0, /^[[:space:]]*/); indent = substr($0, 1, RLENGTH) }
    n = split($0, a, ","); el += n
    if (el > 10 && !trunc) { trunc=1; next }
    if (trunc) next
    print
}
!in_el {
    print
    if (/^[[:space:]]+\}$/) print ""
}
' >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
else
cat >> "$DEBUG_LOG" <<-EOF

## IPSET状态

\`\`\`bash
# ipset list
EOF
for set in $(ipset list -n 2>/dev/null); do
   ipset list "$set" 2>/dev/null | awk -v max=10 '
   /^Members:/ { in_members=1; count=0; print; next }
   in_members {
       if (/^[[:space:]]*[^[:space:]]/) {
           count++
           if (count <= max) { print; next }
           else if (count == max+1) { print "..."; next }
           else { next }
       }
   }
   { print }
   '
   echo ""
done >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## 路由表状态

EOF
echo "### IPv4" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# route -n" >> "$DEBUG_LOG"
route -n >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip route list" >> "$DEBUG_LOG"
ip route list >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip route list table 354" >> "$DEBUG_LOG"
ip route list table 354 >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip rule show" >> "$DEBUG_LOG"
ip rule show >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "### IPv6" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# route -A inet6" >> "$DEBUG_LOG"
route -A inet6 >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip -6 route list" >> "$DEBUG_LOG"
ip -6 route list >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip -6 route list table 354" >> "$DEBUG_LOG"
ip -6 route list table 354 >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
echo "\`\`\`bash" >> "$DEBUG_LOG"
echo "# ip -6 rule show" >> "$DEBUG_LOG"
ip -6 rule show >> "$DEBUG_LOG" 2>/dev/null
echo "\`\`\`" >> "$DEBUG_LOG"

if [ "$en_mode" != "fake-ip" ] && [ "$en_mode" != "redir-host" ]; then
cat >> "$DEBUG_LOG" <<-EOF

## Tun设备状态

\`\`\`bash
# ip tuntap list
EOF
ip tuntap list >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## 端口占用状态

\`\`\`bash
# netstat -nlp | grep clash
EOF
netstat -nlp |grep clash >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

## 网络接口状态

\`\`\`bash
# 接口和地址数量
EOF
ip link show 2>/dev/null | awk '/^[0-9]+:/ {n++; if (/state UP/) up++} END {printf "Interfaces=%d Up=%d\n", n, up}' >> "$DEBUG_LOG"
ip addr show 2>/dev/null | awk '$1=="inet" {v4++} $1=="inet6" {v6++} END {printf "IPv4=%d IPv6=%d\n", v4, v6}' >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

cat >> "$DEBUG_LOG" <<-EOF

## 测试本机DNS查询(www.baidu.com)

\`\`\`bash
# nslookup www.baidu.com
EOF
nslookup www.baidu.com >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

## 测试内核DNS查询(www.instagram.com)

\`\`\`bash
# openclash_debug_dns.lua www.instagram.com
EOF
/usr/share/openclash/openclash_debug_dns.lua "www.instagram.com" >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

cat >> "$DEBUG_LOG" <<-EOF

## DNS 解析文件

### **Dnsmasq 当前默认 resolv 文件**

\`\`\`bash
EOF
if [ -s "$dnsmasq_default_resolvfile" ]; then echo "已配置"; else echo "无有效文件"; fi >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

if [ -s "/tmp/resolv.conf.auto" ]; then
cat >> "$DEBUG_LOG" <<-EOF

### /tmp/resolv.conf.auto

\`\`\`bash
# DNS 服务器数量
EOF
awk '$1=="nameserver" {n++} END {print "nameservers", n+0}' /tmp/resolv.conf.auto >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

if [ -s "/tmp/resolv.conf.d/resolv.conf.auto" ]; then
cat >> "$DEBUG_LOG" <<-EOF

### /tmp/resolv.conf.d/resolv.conf.auto

\`\`\`bash
# DNS 服务器数量
EOF
awk '$1=="nameserver" {n++} END {print "nameservers", n+0}' /tmp/resolv.conf.d/resolv.conf.auto >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## 测试本机网络连接(www.baidu.com)

\`\`\`bash
# curl -SsI -m 5 www.baidu.com
EOF
curl -SsI -m 5 www.baidu.com -o /dev/null -w 'HTTP %{http_code} (%{time_total}s)\n' >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

LICENSE_URL="https://raw.githubusercontent.com/vernesong/OpenClash/refs/heads/master/LICENSE"
cat >> "$DEBUG_LOG" <<-EOF

## 测试本机网络下载([raw.githubusercontent.com]($LICENSE_URL))

\`\`\`bash
# curl -SsIL -m 3 --retry 2 $LICENSE_URL
EOF
curl -SsIL -m 3 --retry 2 "$LICENSE_URL" -o /dev/null -w 'HTTP %{http_code} (%{time_total}s)\n' >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

if pidof clash >/dev/null; then
cat >> "$DEBUG_LOG" <<-EOF

## Mihomo API 健康检查

\`\`\`text
# curl -Ss -m 3 -H "Authorization: Bearer [password]" http://127.0.0.1:[cn_port]/version
EOF
curl -Ss -m 3 -H "Authorization: Bearer ${da_password}" http://127.0.0.1:${cn_port}/version -o /dev/null -w 'HTTP %{http_code} (%{time_total}s)\n' >> "$DEBUG_LOG" 2>/dev/null
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF
fi

cat >> "$DEBUG_LOG" <<-EOF

## 最近 100 行运行日志统计

\`\`\`bash
# 按日志级别统计
EOF

tail -n 100 "/tmp/openclash.log" 2>/dev/null | diagnostic_log_summary >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`

EOF
cat >> "$DEBUG_LOG" <<-EOF

## 活动连接统计

\`\`\`bash
# openclash_debug_getcon.lua
EOF
/usr/share/openclash/openclash_debug_getcon.lua >> "$DEBUG_LOG"
echo "" >> "$DEBUG_LOG"
cat >> "$DEBUG_LOG" <<-EOF
\`\`\`
EOF

sed -i -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/[MAC]/g' "$DEBUG_LOG" 2>/dev/null || exit 1
sed -i -E 's/(([0-9]{1,3}\.){2})[0-9]{1,3}\.[0-9]{1,3}/\1*\.*/g' "$DEBUG_LOG" 2>/dev/null || exit 1

sed -i -E 's/::[0-9a-fA-F]{1,4}:(([0-9]{1,3}\.){3}[0-9]{1,3})/::*:\1/g' "$DEBUG_LOG" 2>/dev/null || exit 1
sed -i -E 's/([0-9a-fA-F]{1,4}):[0-9a-fA-F]{1,4}:[0-9a-fA-F]{1,4}:[0-9a-fA-F]{1,4}:[0-9a-fA-F]{1,4}(:[0-9a-fA-F]{1,4}){3}/\1:*:*:*:*\2/g' "$DEBUG_LOG" 2>/dev/null || exit 1
sed -i -E 's/([0-9a-fA-F]{1,4})(:[0-9a-fA-F]{1,4}){0,5}::([0-9a-fA-F]{1,4}(:[0-9a-fA-F]{1,4})*)?/\1:*::*/g' "$DEBUG_LOG" 2>/dev/null || exit 1

sed -i 's/Downloading URL【[^】]*】/Downloading URL【*】/g' "$DEBUG_LOG" 2>/dev/null || exit 1

mv -f "$DEBUG_LOG" /tmp/openclash_debug_summary.log || exit 1
