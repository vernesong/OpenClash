# Extracts dns and hosts fields from subscription configs into a [YAML] overwrite block.
# Usage:
#   ruby openclash_sub_overwrite.rb extract <output_file> <source_yaml> [...]
#   ruby openclash_sub_overwrite.rb process <output_file> <source_file> [...]
#   ruby openclash_sub_overwrite.rb check <source_file>
# Exit codes: 0 valid (check prints config|module), 3 no usable fields (extract), 4 invalid content, 5 mixed/multiple module contents.

CONFIG_KEYS = %w[
    port socks-port redir-port tproxy-port mixed-port allow-lan bind-address mode log-level
    ipv6 external-controller external-ui secret interface-name routing-mark proxies
    proxy-groups proxy-providers rules rule-providers dns hosts tun sniffer listeners
    geodata-mode geox-url geo-auto-update global-client-fingerprint global-ua find-process-mode
].freeze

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
    proxy_servers = []
    policies = {}
    nameservers = []
    hosts = {}

    paths.each do |path|
        config = loaded[path] || YAML.load_file(path)
        raise "invalid config: #{path}" unless config.is_a?(Hash)

        dns = config['dns']
        if dns.is_a?(Hash)
            proxy_servers = merge_servers(proxy_servers, server_list(dns['proxy-server-nameserver']))
            policy = dns['nameserver-policy']
            merge_map(policies, policy) if policy.is_a?(Hash) && !policy.empty?
            nameservers = merge_servers(nameservers, server_list(dns['nameserver']))
        end

        host_map = config['hosts']
        merge_map(hosts, host_map) if host_map.is_a?(Hash) && !host_map.empty?
    end

    dns_block = {}
    dns_block['proxy-server-nameserver+'] = proxy_servers unless proxy_servers.empty?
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

def load_config(path)
    config = YAML.load_file(path)
    config_mapping?(config) ? config : nil
rescue StandardError
    nil
end

def module_content?(path)
    text = File.binread(path)
    return false if text.empty? || text.include?("\x00")
    return true if text =~ /^[ \t]*\[(?:General|Overwrite|YAML)\][ \t]*\r?$/
    text =~ /^[ \t]*#![A-Za-z][A-Za-z0-9_]*[ \t]*[=:]/
end

command = ARGV.shift
if command == 'check'
    source = ARGV.shift
    abort "usage: #{$0} check <source>" unless source && ARGV.empty?
    if load_config(source)
        puts 'config'
        exit 0
    elsif module_content?(source)
        puts 'module'
        exit 0
    end
    exit 4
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
    config = load_config(path)
    if config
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
exit 5 if kinds.first == :module && ARGV.length > 1

if kinds.first == :config
    begin
        block = extract_configs(ARGV, configs)
    rescue StandardError
        exit 4
    end
    content = block.empty? ? '' : "[YAML]\n" + block
    File.write(output_path, content)
    puts 'config'
    exit 0
end

File.binwrite(output_path, File.binread(ARGV.first))
puts 'module'
exit 0
