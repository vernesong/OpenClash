# Extracts DNS/hosts from Clash configs and converts Surge/Stash/Shadowrocket/Loon modules into [YAML] overwrite modules.
# Usage:
#   ruby openclash_sub_overwrite.rb extract <output_file> <source_yaml> [...]
#   ruby openclash_sub_overwrite.rb process <output_file> <source_file> [...]
#   ruby openclash_sub_overwrite.rb check <source_file>
#   ruby openclash_sub_overwrite.rb normalize <module_file>
# Exit codes: 0 valid (check prints config|module), 3 no usable fields (extract), 4 invalid content, 5 mixed/multiple module contents.
require 'digest'

CONFIG_KEYS = %w[
    port socks-port redir-port tproxy-port mixed-port allow-lan bind-address mode log-level
    ipv6 external-controller external-ui secret interface-name routing-mark proxies
    proxy-groups proxy-providers rules rule-providers dns hosts tun sniffer listeners
    geodata-mode geox-url geo-auto-update global-client-fingerprint global-ua find-process-mode
].freeze

MIHOMO_RULE_TYPES = %w[
    DOMAIN DOMAIN-SUFFIX DOMAIN-KEYWORD DOMAIN-REGEX DOMAIN-WILDCARD
    GEOSITE GEOIP SRC-GEOIP IP-ASN SRC-IP-ASN IP-CIDR IP-CIDR6 SRC-IP-CIDR
    IP-SUFFIX SRC-IP-SUFFIX SRC-PORT DST-PORT IN-PORT DSCP
    PROCESS-NAME PROCESS-PATH PROCESS-NAME-REGEX PROCESS-PATH-REGEX
    PROCESS-NAME-WILDCARD PROCESS-PATH-WILDCARD NETWORK UID IN-TYPE IN-USER IN-NAME
    REMATCH-NAME SUB-RULE AND OR NOT MATCH
].freeze
# Stash overrides are Clash-based YAML and may carry rule-providers, so RULE-SET is valid there.
STASH_RULE_TYPES = (MIHOMO_RULE_TYPES + %w[RULE-SET]).freeze
# Mihomo always defines these policies, so converted module rules can target them without
# knowing the destination profile; rules pointing at profile-specific groups are dropped.
MIHOMO_BUILTIN_POLICIES = %w[DIRECT REJECT REJECT-DROP PASS COMPATIBLE GLOBAL].freeze

MIHOMO_MODULE_KEYS = %w[
    port socks-port redir-port tproxy-port mixed-port allow-lan bind-address mode log-level
    ipv6 external-controller external-ui secret interface-name routing-mark
    rules rule-providers dns hosts tun sniffer
    geodata-mode geox-url geo-auto-update global-client-fingerprint global-ua find-process-mode
    profile experimental ntp sub-rules tls
].freeze

MIHOMO_DNS_KEYS = %w[
    enable prefer-h3 ipv6 ipv6-timeout use-hosts use-system-hosts respect-rules
    nameserver fallback fallback-filter fallback-lazy-query listen listen-routing-mark
    enhanced-mode fake-ip-range fake-ip-range6 fake-ip-filter fake-ip-filter-mode
    fake-ip-disable-mapping fake-ip-ttl default-nameserver cache-algorithm cache-max-size
    nameserver-policy proxy-server-nameserver proxy-server-nameserver-policy
    direct-nameserver direct-nameserver-follow-policy
].freeze

MIHOMO_FALLBACK_FILTER_KEYS = %w[geoip geoip-code ipcidr domain geosite].freeze

MIHOMO_TUN_KEYS = %w[
    enable device stack dns-mode dns-hijack auto-route auto-detect-interface mtu gso gso-max-size
    inet6-address iproute2-table-index iproute2-rule-index auto-redirect
    auto-redirect-input-mark auto-redirect-output-mark auto-redirect-iproute2-fallback-rule-index
    loopback-address strict-route route-address route-address-set route-exclude-address
    route-exclude-address-set include-interface exclude-interface include-uid include-uid-range
    exclude-uid exclude-uid-range exclude-src-port exclude-src-port-range exclude-dst-port
    exclude-dst-port-range include-android-user include-package exclude-package
    include-mac-address exclude-mac-address endpoint-independent-nat udp-timeout icmp-timeout
    disable-icmp-forwarding congestion-controller file-descriptor inet4-route-address
    inet6-route-address inet4-route-exclude-address inet6-route-exclude-address
    recvmsgx sendmsgx processors-per-channel
].freeze

MIHOMO_SNIFFER_KEYS = %w[
    enable override-destination sniffing force-domain skip-src-address skip-dst-address
    skip-domain port-whitelist force-dns-mapping parse-pure-ip sniff
].freeze

MIHOMO_SNIFFING_CONFIG_KEYS = %w[ports override-destination].freeze

MIHOMO_NTP_KEYS = %w[enable server port interval dialer-proxy write-to-system].freeze

MIHOMO_EXPERIMENTAL_KEYS = %w[fingerprints quic-go-disable-gso quic-go-disable-ecn dialer-ip4p-convert].freeze

MIHOMO_PROFILE_KEYS = %w[store-selected store-fake-ip smart-collector-size].freeze

MIHOMO_GEOX_URL_KEYS = %w[geoip mmdb asn geosite].freeze

MIHOMO_TLS_KEYS = %w[certificate private-key client-auth-type client-auth-cert ech-key custom-certifactes].freeze

MIHOMO_RULE_PROVIDER_KEYS = %w[type behavior path url proxy format interval size-limit payload header path-in-bundle].freeze

STASH_META_KEYS = %w[
    name desc category icon author homepage openUrl date version arguments arguments-version
].freeze

STASH_BODY_DETECT_KEYS = (CONFIG_KEYS + MIHOMO_MODULE_KEYS).uniq.freeze

def server_list(value)
    case value
    when Array
        value.reject { |item| item.nil? || (item.respond_to?(:empty?) && item.empty?) }
    when String
        value.empty? ? [] : [value]
    else
        value.nil? ? [] : [value]
    end
end

def merge_servers(base, extra)
    (base + extra).uniq
end

def merge_map(base, extra)
    extra.each do |key, value|
        if base.key?(key)
            current = base[key]
            if current.is_a?(Array) && value.is_a?(Array)
                base[key] = (current + value).uniq
            elsif current.is_a?(Hash) && value.is_a?(Hash)
                base[key] = merge_map(current, value)
            else
                base[key] = value
            end
        else
            base[key] = value
        end
    end
    base
end

def extract_configs(paths, loaded = {})
    default_nameservers = []
    proxy_servers = []
    proxy_policies = {}
    policies = {}
    nameservers = []
    hosts = {}

    paths.each do |path|
        config = loaded[path] || YAML.load_file(path)
        raise "invalid config: #{path}" unless config.is_a?(Hash)

        dns = config['dns']
        if dns.is_a?(Hash)
            default_nameservers = merge_servers(default_nameservers, server_list(dns['default-nameserver']))
            proxy_servers = merge_servers(proxy_servers, server_list(dns['proxy-server-nameserver']))
            proxy_policy = dns['proxy-server-nameserver-policy']
            merge_map(proxy_policies, proxy_policy) if proxy_policy.is_a?(Hash) && !proxy_policy.empty?
            policy = dns['nameserver-policy']
            merge_map(policies, policy) if policy.is_a?(Hash) && !policy.empty?
            nameservers = merge_servers(nameservers, server_list(dns['nameserver']))
        end

        host_map = config['hosts']
        merge_map(hosts, host_map) if host_map.is_a?(Hash) && !host_map.empty?
    end

    dns_block = {}
    dns_block['default-nameserver+'] = default_nameservers unless default_nameservers.empty?
    dns_block['proxy-server-nameserver+'] = proxy_servers unless proxy_servers.empty?
    dns_block['proxy-server-nameserver-policy+'] = proxy_policies unless proxy_policies.empty?
    dns_block['nameserver-policy+'] = policies unless policies.empty?
    dns_block['nameserver+'] = nameservers unless nameservers.empty?

    output = {}
    output['dns'] = dns_block unless dns_block.empty?
    output['hosts+'] = hosts unless hosts.empty?
    return '' if output.empty?

    yaml = YAML.dump(output, line_width: -1)
    yaml.sub(/\A---\s*\n/, '').rstrip + "\n"
end

def config_mapping?(config)
    config.is_a?(Hash) && !(config.keys.map(&:to_s) & CONFIG_KEYS).empty?
end

def load_hash(path)
    config = YAML.load_file(path)
    config.is_a?(Hash) ? config : nil
rescue StandardError
    nil
end

def load_config(path)
    config = load_hash(path)
    config_mapping?(config) ? config : nil
end

def read_text(path)
    text = File.binread(path)
    return nil if text.empty? || text.include?("\x00")
    text.force_encoding(Encoding::UTF_8)
    text = text.scrub('') unless text.valid_encoding?
    text.delete_prefix("\uFEFF")
end

def stash_override_hash?(data, text)
    return false unless data.is_a?(Hash)
    keys = data.keys.map(&:to_s)
    return true if keys.include?('arguments-version')
    return true if text && text =~ /#!\s*(?:replace|append)\b/i && !(keys & STASH_BODY_DETECT_KEYS).empty?
    meta = keys & STASH_META_KEYS
    return false if meta.empty?
    !(keys & STASH_BODY_DETECT_KEYS).empty?
end

def stash_override_path?(path)
    data = load_hash(path)
    return false unless data
    text = File.binread(path) rescue nil
    stash_override_hash?(data, text)
end

def external_module?(text)
    return false unless text
    return true if text.each_line.any? { |line| line =~ /\A\s*#!\s*(?:name|desc|homepage|author|icon|category|system|system_version|loon_version|source|arguments|arguments-desc|date|tag|type|requirement|openUrl)\s*[=:]/ }
    text.each_line.any? { |line| line =~ /\A\s*\[\s*(?:Rule|Host|Script|Rewrite|MITM|URL Rewrite|Header Rewrite|Body Rewrite|Map Local|Panel|Argument|IP Rewrite|SSID Setting|Ruleset\b[^\]]*)\s*\]\s*\z/i }
end

def external_module_path?(path)
    text = read_text(path)
    text ? external_module?(text) : false
end

def openclash_module?(text)
    return false unless text
    text.each_line.any? { |line| line =~ /\A\s*\[(?:General|Overwrite|YAML)\]\s*\z/i } ||
        text.each_line.any? { |line| line =~ /\A\s*#!\s*(?:NAME|DESC|CONFIG|CRON|ENV)\s*[=:]/ }
end

def module_content?(path)
    text = read_text(path)
    return false unless text
    openclash_module?(text) || external_module?(text) ||
        text.each_line.any? { |line| line =~ /\A\s*#![A-Za-z][A-Za-z0-9_]*\s*[=:]/ }
end

def split_rule_fields(text)
    fields = []
    depth = 0
    start = 0
    text.each_char.with_index do |ch, idx|
        case ch
        when '('
            depth += 1
        when ')'
            depth -= 1 if depth > 0
        when ','
            if depth == 0
                fields << text[start...idx].strip
                start = idx + 1
            end
        end
    end
    fields << text[start..-1].to_s.strip
    fields
end

def strip_inline_comment(text)
    text.sub(/\s+(?:\/\/|#|;).*\z/, '').strip
end

# Literal keys that start with "+" or end with an operator would be read as [YAML] merge
# operators by the config merger (for example the mihomo nameserver-policy pattern
# +.cloud-nodes.com or the array prepend "+rules"). The merger accepts <key> to escape such
# names; keep the operator outside the brackets so the literal key reaches mihomo unchanged.
def module_key(key, op = nil)
    key = key.to_s
    escaped = key.start_with?('+', '<') || key.match?(/[+!*\-]\z/) ? "<#{key}>" : key
    case op
    when :prepend then "+#{escaped}"
    when :append then "#{escaped}+"
    when :replace then "#{escaped}!"
    else escaped
    end
end

# Converts one rule line. Only policies Mihomo always defines survive: a module written for
# another client may target proxy groups absent from the destination profile. Surge/Loon/
# Shadowrocket RULE-SET lines with an inline http(s) ruleset become a classical text provider.
def convert_rule(line, rule_types = MIHOMO_RULE_TYPES, rule_providers = nil)
    text = line.to_s.strip
    return nil if text.empty? || text.start_with?('#', ';', '//')
    text = strip_inline_comment(text)
    return nil if text.empty?
    fields = split_rule_fields(text)
    return nil if fields.length < 2
    type = fields[0].upcase
    type = 'MATCH' if type == 'FINAL'
    type = 'DST-PORT' if type == 'DEST-PORT'
    if type == 'RULE-SET' && rule_providers
        return nil if fields.length < 3
        policy = fields[2].to_s.upcase
        return nil unless MIHOMO_BUILTIN_POLICIES.include?(policy)
        url = strip_quoted_token(fields[1].to_s)
        return nil unless url.match?(%r{\Ahttps?://}i)
        name = "oc_rs_#{Digest::SHA1.hexdigest(url)[0, 12]}"
        rule_providers[name] ||= {
            'type' => 'http',
            'behavior' => 'classical',
            'format' => 'text',
            'url' => url,
            'path' => "./ruleset/#{name}.list",
            'interval' => 86400
        }
        params = fields[3..].to_a.map { |item| item.to_s.downcase }.select { |item| item == 'no-resolve' || item == 'src' }
        return (['RULE-SET', name, policy] + params).join(',')
    end
    return nil unless rule_types.include?(type)
    if type == 'MATCH'
        policy = fields[1].to_s.upcase
        return nil if policy.empty? || !MIHOMO_BUILTIN_POLICIES.include?(policy)
        return "MATCH,#{policy}"
    end
    return nil if fields[1].to_s.empty?
    fields << 'DIRECT' if fields.length == 2
    fields[2] = fields[2].to_s.upcase
    return nil if fields[2].empty?
    return nil unless MIHOMO_BUILTIN_POLICIES.include?(fields[2])
    ([type] + fields[1..]).join(',')
end

def convert_host_line(line)
    text = line.to_s.strip
    return nil if text.empty? || text.start_with?('#', ';', '//')
    text = strip_inline_comment(text)
    eq = text.index('=')
    return nil unless eq
    name = text[0...eq].strip
    value = text[(eq + 1)..-1].to_s.strip
    name = name[1...-1] if name.length >= 2 && ((name.start_with?('"') && name.end_with?('"')) || (name.start_with?("'") && name.end_with?("'")))
    value = value[1...-1] if value.length >= 2 && ((value.start_with?('"') && value.end_with?('"')) || (value.start_with?("'") && value.end_with?("'")))
    return nil if name.empty? || value.empty?
    return nil if (name + value).match?(/\{\{\{|\$\{|%INSERT%|%APPEND%/i)
    return nil if value.start_with?('script:', 'policy:')
    [name, value]
end

def strip_quoted_token(token)
    token = token.to_s.strip
    return token unless token.length >= 2
    if (token.start_with?('"') && token.end_with?('"')) || (token.start_with?("'") && token.end_with?("'"))
        token[1...-1].strip
    else
        token
    end
end

def split_dns_tokens(value)
    text = strip_inline_comment(value.to_s)
    text = text.sub(/\A%(?:APPEND|INSERT)%\s*/i, '')
    text.split(',').map { |item| strip_quoted_token(item) }.reject(&:empty?)
end

def add_mihomo_h3_param(url)
    base, fragment = url.split('#', 2)
    parts = fragment ? fragment.split('&').reject(&:empty?) : []
    parts.reject! { |part| part.start_with?('h3=') }
    parts << 'h3=true'
    "#{base}##{parts.join('&')}"
end

def add_default_url_port(url, port)
    scheme, rest = url.split('://', 2)
    return url unless rest
    idx = rest.index(/[\/?#]/)
    authority = idx ? rest[0...idx] : rest
    tail = idx ? rest[idx..-1] : ''
    return url if authority.empty? || authority.include?('@')
    if authority.start_with?('[')
        close = authority.index(']')
        return url unless close
        return url unless authority[(close + 1)..-1].to_s.empty?
    else
        return url if authority.include?(':')
    end
    "#{scheme}://#{authority}:#{port}#{tail}"
end

def convert_encrypted_dns_url(token, default_scheme = 'https')
    text = strip_quoted_token(token)
    return nil if text.empty? || text.casecmp('off') == 0
    text = "#{default_scheme}://#{text}" unless text.include?('://')
    scheme, rest = text.split('://', 2)
    return nil unless rest && !rest.empty?
    case scheme.downcase
    when 'h3'
        add_mihomo_h3_param("https://#{rest}")
    when 'https', 'http', 'tls', 'tcp'
        "#{scheme.downcase}://#{rest}"
    when 'quic'
        "quic://#{rest}"
    end
end

# system is skipped because OpenClash dnsmasq redirect points dnsmasq upstream to the core DNS port, so /etc/resolv.conf 127.0.0.1 would loop back into mihomo.
def convert_plain_dns_token(token)
    text = strip_quoted_token(token)
    return nil if text.empty? || text.casecmp('system') == 0
    return convert_encrypted_dns_url(text) if text.include?('://')
    text
end

def convert_doq_dns_url(token)
    text = strip_quoted_token(token)
    return nil if text.empty? || text.casecmp('off') == 0
    if text.include?('://')
        scheme, rest = text.split('://', 2)
        return nil unless rest && !rest.empty?
        return nil unless scheme.downcase == 'quic'
        url = "quic://#{rest}"
    else
        url = "quic://#{text}"
    end
    add_default_url_port(url, 784)
end

def convert_doh3_dns_url(token)
    text = strip_quoted_token(token)
    return nil if text.empty? || text.casecmp('off') == 0
    text = "https://#{text}" unless text.include?('://')
    scheme, rest = text.split('://', 2)
    return nil unless rest && !rest.empty?
    case scheme.downcase
    when 'h3', 'http', 'https'
        add_mihomo_h3_param("https://#{rest}")
    end
end

def append_dns_servers(list, field, value)
    split_dns_tokens(value).each do |token|
        normalized = case field
                     when 'dns-server'
                         convert_plain_dns_token(token)
                     when 'encrypted-dns-server', 'doh-server'
                         convert_encrypted_dns_url(token)
                     when 'doq-server'
                         convert_doq_dns_url(token)
                     when 'doh3-server'
                         convert_doh3_dns_url(token)
                     end
        list << normalized if normalized
    end
end

def module_output(name, desc, body)
    out = +''
    name = name.to_s.strip.gsub(/\s+/, ' ')
    desc = desc.to_s.strip.gsub(/\s+/, ' ')
    out << "#!NAME = #{name}\n" unless name.empty?
    out << "#!DESC = #{desc}\n" unless desc.empty?
    return out if body.empty?
    out << "[YAML]\n"
    yaml = YAML.dump(body, line_width: -1)
    yaml = yaml.sub(/\A---\s*\n/, '')
    out << yaml
    out << "\n" unless out.end_with?("\n")
    out
end

def convert_ini_module(text)
    name = ''
    desc = ''
    section = nil
    rules = []
    rule_providers = {}
    hosts = {}
    dns_servers = []
    ipv6 = nil
    text.to_s.delete_prefix("\uFEFF").each_line do |raw|
        stripped = raw.chomp.delete_suffix("\r").strip
        if (meta = stripped.match(/\A#!\s*([A-Za-z][A-Za-z0-9_-]*)\s*[=:]\s*(.*)\z/))
            key = meta[1].downcase
            value = meta[2].strip
            name = value if key == 'name' && name.empty?
            desc = value if key == 'desc' && desc.empty?
            next
        end
        if (header = stripped.match(/\A\[([^\]]+)\]\z/))
            section = header[1].strip.downcase
            next
        end
        next if stripped.empty? || stripped.start_with?('#', ';', '//')
        case section
        when 'rule'
            rule = convert_rule(stripped, MIHOMO_RULE_TYPES, rule_providers)
            rules << rule if rule
        when 'host'
            pair = convert_host_line(stripped)
            hosts[module_key(pair[0])] = pair[1] if pair
        when 'general'
            next unless stripped.include?('=')
            key, value = stripped.split('=', 2)
            key = key.strip.downcase
            value = strip_inline_comment(value.to_s)
            case key
            when 'dns-server', 'encrypted-dns-server', 'doh-server', 'doq-server', 'doh3-server'
                append_dns_servers(dns_servers, key, value)
            when 'ipv6'
                normalized = value.downcase
                ipv6 = true if normalized == 'true'
                ipv6 = false if normalized == 'false'
            end
        end
    end
    body = {}
    body['rule-providers'] = rule_providers unless rule_providers.empty?
    body['+rules'] = rules.uniq unless rules.empty?
    body['hosts'] = hosts unless hosts.empty?
    body['dns'] = { 'nameserver+' => dns_servers.uniq } unless dns_servers.empty?
    body['ipv6'] = ipv6 unless ipv6.nil?
    module_output(name, desc, body)
end

def stash_markers(text)
    markers = {}
    root = Psych.parse(text)&.root
    return markers unless root
    lines = text.lines
    stack = [[root, []]]
    until stack.empty?
        node, path = stack.pop
        next unless node.is_a?(Psych::Nodes::Mapping)
        node.children.each_slice(2) do |key_node, value_node|
            next unless key_node.is_a?(Psych::Nodes::Scalar)
            key = key_node.value
            start_line = key_node.start_line.to_i
            line = nil
            if start_line >= 1 && lines[start_line - 1] && lines[start_line - 1].include?(key)
                line = lines[start_line - 1]
            else
                line = lines[start_line]
            end
            if line && (m = line.match(/#!\s*(replace|append)\b/i))
                markers[path + [key]] = m[1].downcase.to_sym
            end
            stack << [value_node, path + [key]] if value_node.is_a?(Psych::Nodes::Mapping)
        end
    end
    markers
rescue StandardError
    {}
end

def stash_transform(value, path, markers, ops_enabled = true, keys_parsed = true)
    case value
    when Hash
        result = {}
        value.each do |k, v|
            key = k.to_s
            child_path = path + [key]
            op = ops_enabled ? markers[child_path] : nil
            child_ops = ops_enabled
            child_ops = false if op == :replace
            child_ops = false if op == :append && v.is_a?(Hash)
            child_ops = false if child_path.first == 'rule-providers' || child_path.first == 'sub-rules'
            out_op = nil
            out_op = :replace if ops_enabled && (op == :replace || v.nil?)
            out_op = :append if out_op.nil? && ops_enabled && op == :append
            out_op = :prepend if out_op.nil? && ops_enabled && v.is_a?(Array)
            child_parsed = keys_parsed && out_op.nil? && v.is_a?(Hash)
            transformed = stash_transform(v, child_path, markers, child_ops, child_parsed)
            out_key = keys_parsed ? module_key(key, out_op) : key
            result[out_key] = transformed
        end
        result
    when Array
        value.map { |item| stash_transform(item, path, markers, ops_enabled, false) }
    else
        value
    end
end

def filter_hash_keys(value, allowed)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |k, v|
        key = k.to_s
        next unless allowed.include?(key)
        result[key] = v
    end
    result.empty? ? nil : result
end

def filter_stash_dns(value)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |k, v|
        key = k.to_s
        next unless MIHOMO_DNS_KEYS.include?(key)
        if key == 'fallback-filter'
            sub = filter_hash_keys(v, MIHOMO_FALLBACK_FILTER_KEYS)
            result[key] = sub if sub
        else
            result[key] = v
        end
    end
    result.empty? ? nil : result
end

def filter_stash_sniffer(value)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |k, v|
        key = k.to_s
        next unless MIHOMO_SNIFFER_KEYS.include?(key)
        if key == 'sniff'
            next unless v.is_a?(Hash)
            sniff = {}
            v.each do |proto, cfg|
                sub = filter_hash_keys(cfg, MIHOMO_SNIFFING_CONFIG_KEYS)
                sniff[proto.to_s] = sub if sub
            end
            result[key] = sniff unless sniff.empty?
        else
            result[key] = v
        end
    end
    result.empty? ? nil : result
end

def filter_stash_hosts(value)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |k, v|
        key = k.to_s
        case v
        when String
            result[key] = v
        when Array
            items = v.select { |item| item.is_a?(String) }
            result[key] = items unless items.empty?
        end
    end
    result.empty? ? nil : result
end

def filter_stash_rule_providers(value)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |name, cfg|
        sub = filter_hash_keys(cfg, MIHOMO_RULE_PROVIDER_KEYS)
        result[name.to_s] = sub if sub
    end
    result.empty? ? nil : result
end

def filter_stash_sub_rules(value)
    return nil unless value.is_a?(Hash)
    result = {}
    value.each do |name, rules|
        next unless rules.is_a?(Array)
        converted = rules.filter_map { |item| item.is_a?(String) ? convert_rule(item, STASH_RULE_TYPES) : nil }.uniq
        result[name.to_s] = converted unless converted.empty?
    end
    result.empty? ? nil : result
end

def filter_stash_body(data)
    body = {}
    data.each do |k, v|
        key = k.to_s
        next if STASH_META_KEYS.include?(key)
        next unless MIHOMO_MODULE_KEYS.include?(key)
        case key
        when 'rules'
            next unless v.is_a?(Array)
            rules = v.filter_map { |item| item.is_a?(String) ? convert_rule(item, STASH_RULE_TYPES) : nil }.uniq
            body[key] = rules unless rules.empty?
        when 'hosts'
            hosts = filter_stash_hosts(v)
            body[key] = hosts if hosts
        when 'dns'
            dns = filter_stash_dns(v)
            body[key] = dns if dns
        when 'tun'
            filtered = filter_hash_keys(v, MIHOMO_TUN_KEYS)
            body[key] = filtered if filtered
        when 'sniffer'
            sniffer = filter_stash_sniffer(v)
            body[key] = sniffer if sniffer
        when 'ntp'
            filtered = filter_hash_keys(v, MIHOMO_NTP_KEYS)
            body[key] = filtered if filtered
        when 'experimental'
            filtered = filter_hash_keys(v, MIHOMO_EXPERIMENTAL_KEYS)
            body[key] = filtered if filtered
        when 'profile'
            filtered = filter_hash_keys(v, MIHOMO_PROFILE_KEYS)
            body[key] = filtered if filtered
        when 'geox-url'
            filtered = filter_hash_keys(v, MIHOMO_GEOX_URL_KEYS)
            body[key] = filtered if filtered
        when 'tls'
            filtered = filter_hash_keys(v, MIHOMO_TLS_KEYS)
            body[key] = filtered if filtered
        when 'rule-providers'
            providers = filter_stash_rule_providers(v)
            body[key] = providers if providers
        when 'sub-rules'
            sub_rules = filter_stash_sub_rules(v)
            body[key] = sub_rules if sub_rules
        else
            next if v.is_a?(Hash) || v.is_a?(Array)
            body[key] = v
        end
    end
    body
end

def convert_stash_override(data, text)
    name = data['name'].is_a?(String) ? data['name'] : ''
    desc = data['desc'].is_a?(String) ? data['desc'] : ''
    markers = stash_markers(text.to_s)
    module_output(name, desc, stash_transform(filter_stash_body(data), [], markers))
end

command = ARGV.shift
if command == 'check'
    source = ARGV.shift
    abort "usage: #{$0} check <source>" unless source && ARGV.empty?
    if external_module_path?(source) || stash_override_path?(source)
        puts 'module'
        exit 0
    elsif load_config(source)
        puts 'config'
        exit 0
    elsif module_content?(source)
        puts 'module'
        exit 0
    end
    exit 4
end

if command == 'normalize'
    path = ARGV.shift
    abort "usage: #{$0} normalize <source>" unless path && ARGV.empty?
    begin
        text = read_text(path)
        exit 0 unless text
        # Converted modules keep #!NAME/#!DESC above [YAML]; external_module? also matches
        # those headers, so leave an existing [YAML] body untouched instead of re-converting.
        exit 0 if text.each_line.any? { |line| line =~ /\A\s*\[YAML\]\s*\z/i }
        out = nil
        if external_module?(text)
            out = convert_ini_module(text)
        else
            data = load_hash(path)
            if stash_override_hash?(data, text)
                out = convert_stash_override(data, text)
            else
                exit 0
            end
        end
        File.binwrite(path, out)
    rescue StandardError
        exit 4
    end
    exit 0
end

output_path = ARGV.shift
abort "usage: #{$0} extract|process <output_file> <source> [...]" unless %w[extract process].include?(command) && output_path && !ARGV.empty?

if command == 'extract'
    begin
        block = extract_configs(ARGV)
    rescue StandardError
        exit 4
    end
    exit 3 if block.empty?
    File.write(output_path, block)
    exit 0
end

configs = {}
kinds = ARGV.map do |path|
    if external_module_path?(path)
        :external_module
    elsif stash_override_path?(path)
        :stash_override
    elsif (config = load_config(path))
        configs[path] = config
        :config
    elsif module_content?(path)
        :module
    else
        :invalid
    end
end

exit 4 if kinds.include?(:invalid)
exit 5 if kinds.uniq.length > 1
exit 5 if kinds.first != :config && ARGV.length > 1

begin
    case kinds.first
    when :config
        block = extract_configs(ARGV, configs)
        content = block.empty? ? '' : "[YAML]\n" + block
        File.write(output_path, content)
        puts 'config'
    when :stash_override
        path = ARGV.first
        text = read_text(path) || ''
        data = load_hash(path) || {}
        File.write(output_path, convert_stash_override(data, text))
        puts 'converted'
    when :external_module
        text = read_text(ARGV.first) || ''
        File.write(output_path, convert_ini_module(text))
        puts 'converted'
    else
        File.binwrite(output_path, File.binread(ARGV.first))
        puts 'module'
    end
rescue StandardError
    exit 4
end
exit 0
