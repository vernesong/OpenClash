# Exercise the same YAML -> UCI -> YAML path used by the proxy editor.
require 'yaml'
require_relative '../../luci-app-openclash/root/usr/share/openclash/YAML'
require_relative '../../luci-app-openclash/root/usr/share/openclash/uci'

def UCI.log_line(*) end
def YAML.LOG(*) end

YAML.instance_variable_set(:@age_keys, {})
keys = YAML.age_keys
keys['A.b.YML'] = {publics: [], secrets: ['full']}
raise unless YAML.find_age_keys_for_filename('/tmp/A.b.YML')[:secrets] == ['full']
raise unless YAML.find_age_keys_for_filename('/tmp/A.b.yaml')[:secrets].empty?
keys['A.b'] = {publics: [], secrets: ['alias']}
raise unless YAML.find_age_keys_for_filename('/tmp/A.b.YML')[:secrets] == ['alias']
raise unless YAML.find_age_keys_for_filename('/tmp/A.b.YML.yaml')[:secrets] == ['full']

%w[A.yaml A.yml].each { |n| keys[n] = {publics: [n], secrets: [n]} }
%w[A.yaml A.yml].each do |n|
  raise 'mixed file keys' unless YAML.find_age_keys_for_filename(n) == keys[n]
end

provider = UCI.provider_lines('example', {'type' => 'http', 'path' => './other'}, 'test.yaml', [])
raise unless provider.grep(/option (type|path) /) == ["\toption type 'http'", "\toption path './proxy_provider/example.yaml'"]

def import(node)
  lines = UCI.node_lines(node, 'test.yaml', [])
  UCI.options(UCI.sections(lines.join("\n")).first)
end

def export(section)
  guard = Object.new
  def guard.mark(*) end
  text = UCI.node_text(section.merge('config' => ''), 'test.yaml', guard)
  %w[version obfs-opts].each { |key| raise key if text.scan(/^    #{key}:/).size > 1 }
  YAML.safe_load(text).first
end

node = {'name' => 'demo', 'type' => 'hollow', 'server' => 'example.org', 'port' => 443, 'psk' => 'example-secret'}
(1..6).each do |version|
  ech = version == 4 ? {'ech-config' => 'AA=='} : {'ech-config-file' => '/etc/example'}
  opts = ech.merge('mode' => 'ech-tls', 'host' => 'old.example', 'transport' => 'tcp')
  section = import(node.merge('version' => version, 'obfs-opts' => opts))
  raise 'version missing' unless section['hollow_version'] == version.to_s
  raise 'host missing' unless section['host'] == 'old.example'
  raise 'wrong ECH source' unless section['hollow_ech_source'] == ech.keys.first
  section['host'] = 'new.example'
  result = export(section)
  raise 'version lost' unless result['version'] == version
  raise 'edited host or ECH lost' unless result['obfs-opts'] == opts.merge('host' => 'new.example')
  section.delete('host')
  raise 'host restored' if export(section)['obfs-opts'].key?('host')
end

# An empty placeholder for the other source must not overwrite the selected ECH.
[{'ech-config' => 'AA=='}, {'ech-config-file' => '/etc/ech config'}].each do |active|
  opts = {'mode' => 'ech-tls', 'ech-config' => '', 'ech-config-file' => ''}.merge(active)
  section = import(node.merge('obfs-opts' => opts))
  raise 'source overwritten' unless section['hollow_ech_source'] == active.keys.first
  raise 'ECH lost' unless export(section)['obfs-opts'] == active.merge('mode' => 'ech-tls')
  raise 'redundant mode' if section.key?('hollow_mode')
end
# Reject conflicts before either import can replace any sections.
require 'tempfile'
def UCI.package_text(*) @stored end
def UCI.import(_, _, body, *)
  @writes += 1
  return 'failed' if @fail
  @stored = body
  nil
end
UCI.instance_variable_set(:@writes, 0)
default = File.expand_path('../../luci-app-openclash/root/usr/share/openclash/res/default.yaml', __dir__)
raise 'default config rejected' unless YAML.valid_config_upload?(default, nil)
raise 'IPv6 changed' unless YAML.config_document(default)['skip-auth-prefixes'].include?('::1/128')
Tempfile.create('hollow') do |file|
  [
    {}, {'mode' => 'rule'}, {'proxy-groups' => 'bad'}, {'proxy-groups' => [node, nil]},
    {'proxy-groups' => [{'name' => ' ', 'type' => 'select'}]}, {'proxies' => 'bad'},
    {'proxies' => [node, {'name' => 'incomplete'}]}, {'proxies' => [{'name' => [], 'type' => 'test'}]},
    {'proxy-providers' => []}, {'proxy-providers' => {'demo' => {}}}
  ].each do |value|
    file.rewind
    file.truncate(0)
    file.write(YAML.dump(value))
    file.flush
    [true, false].each do |all|
      raise 'invalid import accepted' unless UCI.import_config(file.path, 'test.yaml', include_groups: all)['config']
    end
  end
  file.rewind
  file.truncate(0)
  invalid = node.merge('obfs-opts' => {'ech-config' => 'AA==', 'ech-config-file' => '/etc/ech'})
  file.write(YAML.dump({'proxies' => [invalid]}))
  file.flush
  raise 'conflicting ECH uploaded' if YAML.valid_config_upload?(file.path, nil)
  raise 'conflicting ECH subscribed' unless YAML.subscription_status(file.path) == 'INVALID'
  [true, false].each do |all|
    errors = UCI.import_config(file.path, 'test.yaml', include_groups: all)
    raise 'conflicting ECH sources accepted' unless errors['config'].to_s.include?('ECH')
  end
  base = "proxies: [{name: demo, type: direct}]\n"
  bad_groups = %w[proxies use].product(['demo', 'null', '[null]', '[{}]', '[[]]', "[' ']"]).map do |key, members|
    base + "proxy-groups: [{name: G, type: select, #{key}: #{members}}]"
  end
  (bad_groups + [base + "proxy-groups:", base + "'proxies': []", "proxies: [{name: a, name: b, type: direct}]",
   "proxies: []\n---\nbroken: [", "proxies: []\n---\nmode: rule",
   "proxies:", "proxy-groups: bad", "proxies: [{name: demo}]", "mode: !ruby/object:Example {}"]).each do |text|
    File.write(file.path, text)
    raise 'invalid subscription accepted' if YAML.subscription_status(file.path) == 'OK'
    raise 'invalid profile accepted' if YAML.valid_config_upload?(file.path, nil)
    raise 'invalid document imported' unless UCI.import_config(file.path, 'test.yaml', include_groups: true)['config']
  end
  File.write(file.path, "dns:\n  listen: :1053\nexternal-controller: :9090\nproxies: [{name: NO, type: direct}]")
  raise unless YAML.valid_config_upload?(file.path, nil) && YAML.subscription_status(file.path) == 'OK'
  config = YAML.config_document(file.path)
  raise unless config['dns']['listen'] == ':1053' && config['external-controller'] == ':9090'
  raise unless config['proxies'].first['name'] == 'NO'
  raise 'invalid input wrote records' unless UCI.instance_variable_get(:@writes).zero?
  old = %w[proxy_groups group_rename proxies proxy_providers].map do |kind|
    "config #{kind}\n\toption config 'test.yaml'\n\toption name 'old'\n"
  end.join + "config proxies\n\toption config 'other.yaml'\n"
  UCI.instance_variable_set(:@stored, old)
  File.write(file.path, "proxies:\nproxy-providers: {service: {type: http, url: 'https://example.org/list'}}")
  raise 'provider rejected' unless YAML.valid_config_upload?(file.path, nil)
  raise unless YAML.subscription_status(file.path) == 'OK'
  UCI.instance_variable_set(:@fail, true)
  raise if UCI.import_config(file.path, 'test.yaml', include_groups: true).empty?
  raise unless UCI.instance_variable_get(:@writes) == 1 && UCI.package_text == old
  UCI.instance_variable_set(:@fail, false)
  raise unless UCI.import_config(file.path, 'test.yaml').empty?
  raise unless UCI.package_text.scan("name 'old'").size == 2 && UCI.package_text.include?('service')
  File.write(file.path, "proxies: [{name: demo, type: direct}]\nproxy-groups: [{name: group, type: select, proxies: [demo]}]\nproxy-providers:")
  raise unless UCI.import_config(file.path, 'test.yaml', include_groups: true).empty?
  raise unless UCI.instance_variable_get(:@writes) == 3 && UCI.package_text.include?('other.yaml')
  raise unless UCI.package_text.include?('demo') && UCI.package_text.include?('group') && !UCI.package_text.include?("name 'old'")

  File.write(file.path, <<~YAML)
    proxies: [{name: NO, type: direct}, {name: 001, type: direct}]
    proxy-providers: {ON: {type: http, url: https://example.org/list}}
    proxy-groups: [{name: G, type: select, proxies: [NO, 001], use: [ON]}]
  YAML
  raise 'unquoted names rejected' unless UCI.import_config(file.path, 'test.yaml', include_groups: true).empty?
  raise 'lost group membership' unless UCI.package_text.scan("list groups '^G$'").size == 3
  %w[NO 001 ON].each { |name| raise unless UCI.package_text.include?("name '#{name}'") }
  File.write(file.path, <<~YAML)
    nodes: &nodes [NO, 001]
    sources: &sources [ON]
    proxies: [{name: NO, type: direct}, {name: 001, type: direct}]
    proxy-providers: {ON: {type: http, url: https://example.org/list}}
    proxy-groups: [{name: G, type: select, proxies: *nodes, use: *sources}]
  YAML
  raise unless UCI.import_config(file.path, 'test.yaml', include_groups: true).empty?
  raise 'lost aliased membership' unless UCI.package_text.scan("list groups '^G$'").size == 3
  original = File.read(file.path)
  raise if YAML.filter_subscription(file.path, '[', '') || File.read(file.path) != original
  raise unless YAML.filter_subscription(file.path, '^(NO|001)$', '^NO$')
  filtered = YAML.config_document(file.path)
  raise unless filtered['proxies'].map { |p| p['name'] } == ['001']
  raise unless filtered['proxy-groups'].first.values_at('proxies', 'use') == [['001'], ['ON']]
  raise unless filtered['proxy-providers']['ON']['exclude-filter'] == '(?i)^NO$'
  File.write(file.path, "defaults: &opts {type: direct, name: orig}\nproxies: [{<<: *opts, name: NO}]")
  raise unless YAML.filter_subscription(file.path, '^no$', '')
  original = File.read(file.path)
  raise if YAML.filter_subscription(file.path, '', 'NO') || File.read(file.path) != original
end

section = import(node.merge('version' => 4, 'obfs-opts' => {'ech-config' => 'AA=='}))
section['hollow_version'] = '6'
section['host'] = 'demo.example'
result = export(section)
raise 'version edit ignored' unless result['version'] == 6
raise 'implicit ECH mode' unless result['obfs-opts'] == {
  'mode' => 'ech-tls', 'host' => 'demo.example', 'ech-config' => 'AA=='
}

section['hollow_ech_source'] = 'ech-config-file'
section['hollow_ech'] = '/etc/ech config'
opts = export(section)['obfs-opts']
raise 'old ECH retained' if opts.key?('ech-config')
raise 'ECH file lost' unless opts['ech-config-file'] == '/etc/ech config'

snell = node.merge('type' => 'snell', 'version' => 4, 'obfs-opts' => {'mode' => 'tls', 'host' => 'snell.example'})
section = import(snell)
raise 'Snell TLS lost' unless export(section)['obfs-opts'] == snell['obfs-opts']
section['snell_version'] = '6'
raise 'Snell v6 has stale obfs' if export(section).key?('obfs-opts')
section = import(snell.merge('obfs-opts' => snell['obfs-opts'].merge('extension' => true), 'extra' => 'kept'))
section['host'] = 'new.example'
raise unless export(section)['obfs-opts'] == {'mode' => 'tls', 'host' => 'new.example', 'extension' => true}
section['other_parameters'] = '    obfs-opts: {host: old.example, mode: tls, extension: true}
    extra: kept'
section.delete('host')
raise unless export(section)['obfs-opts'] == {'mode' => 'tls', 'extension' => true}
section['obfs_snell'] = 'none'
raise if export(section).key?('obfs-opts')
section['obfs_snell'] = 'tls'
section['snell_version'] = '6'
result = export(section)
raise if result.key?('obfs-opts') || result['extra'] != 'kept'
shadow = {'mode' => 'shadow-tls', 'version' => 2, 'host' => 'old.example',
          'password' => 'example', 'alpn' => ['h2', 'http/1.1']}
[4, 6].each do |version|
  section = import(snell.merge('version' => version, 'obfs-opts' => shadow))
  section['host'] = 'new.example'
  raise 'Shadow-TLS lost' unless export(section)['obfs-opts'] == shadow.merge('host' => 'new.example')
  section['obfs_snell'] = 'none'
  raise 'disabled Shadow-TLS retained' if export(section).key?('obfs-opts')
end
['000000000001', 'example # literal', 'example: literal', "a'b\\c\"d"].each do |key|
  raise 'PSK changed' unless export(import(snell.merge('psk' => key)))['psk'] == key
end

# Exercise Apply with real fragments, without touching the router's /tmp files.
Dir.mktmpdir do |dir|
  %i[GROUPS_FILE PROVIDERS_FILE SERVERS_FILE].each do |key|
    UCI.send(:remove_const, key)
    UCI.const_set(key, File.join(dir, key.to_s))
  end
  UCI.send(:remove_const, :PROXY_FILE_KEYS)
  UCI.const_set(:PROXY_FILE_KEYS, [['proxies', UCI::SERVERS_FILE], ['proxy-providers', UCI::PROVIDERS_FILE],
                                  ['proxy-groups', UCI::GROUPS_FILE]])
  path = File.join(dir, 'test.yaml')
  apply = lambda do |text|
    File.write(path, text)
    raise 'invalid input' unless YAML.valid_config_upload?(path, nil) && YAML.subscription_status(path) == 'OK'
    raise 'import failed' unless UCI.import_config(path, 'test.yaml', include_groups: true).empty?
    UCI.write_groups(UCI::GROUPS_FILE, 'test.yaml', dir)
    UCI.write_proxies(path, 'test.yaml', dir)
    raise 'invalid output' unless YAML.subscription_status(path) == 'OK' && YAML.valid_config_upload?(path, nil)
    YAML.load_file(path)
  end
  plain = apply.call("proxies: [{name: A, type: direct}]\nrules: ['MATCH,A']\n")
  raise unless plain.fetch('proxy-groups', []) == [] && plain['rules'] == ['MATCH,A']
  text = <<~YAML
    sources: &sources {ON: {type: http, url: 'https://example.org/list'}}
    more: &more {ON: {type: http, url: 'https://example.org/other'}}
    proxies: [{name: NO, type: direct}]
    proxy-providers:
      <<: [*sources, *more]
      first: {type: inline, payload: [{name: 'NO', type: direct}]}
      second: {type: inline, payload: [{name: '002', type: direct}]}
      third: {type: http, url: 'https://example.org/3', health-check: {enable: false, lazy: true}}
      shared:
        type: inline
        payload:
          - &node {type: snell, name: X, server: example.org, port: 443, psk: '000000000001', obfs-opts: {mode: tls}}
          - {<<: *node, name: Y}
    proxy-groups: [{name: 001, type: select, proxies: [NO], use: [ON, first, second, third]}]
    rules: ['MATCH,001']
  YAML
  File.write(path, text)
  raise unless UCI.import_config(path, 'other.yaml', include_groups: true).empty?
  runtime = YAML.load_file_cached(path, File.join(dir, 'cache'))
  result = apply.call(text)
  [runtime, result].each do |profile|
    group = profile.fetch('proxy-groups').first
    raise 'group changed' unless group.values_at('name', 'proxies', 'use') == ['001', ['NO'], %w[ON first second third]]
    raise 'rule target lost' unless profile['rules'] == ['MATCH,001']
    providers = profile.fetch('proxy-providers')
    raise unless providers.fetch('ON')['url'] == 'https://example.org/list' && !providers['ON'].key?('health-check')
    raise unless providers.fetch('shared')['payload'].last.dig('obfs-opts', 'mode') == 'tls'
    raise unless providers.fetch('third')['health-check'] == {'enable' => false, 'lazy' => true}
    %w[first second].zip(%w[NO 002]).each do |key, name|
      raise unless providers.fetch(key) == {'type' => 'inline', 'payload' => [{'name' => name, 'type' => 'direct'}]}
    end
  end
end
puts 'Hollow, Snell and profile round trips passed'
