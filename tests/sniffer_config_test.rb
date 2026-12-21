# Run with ruby tests/sniffer_config_test.rb. This evaluates only the generator's
# Sniffer block and does not run OpenClash, write UCI, or touch any router files.
require 'yaml'

source = File.read(File.expand_path('../luci-app-openclash/root/usr/share/openclash/yml_change.sh', __dir__))
block = source[/^         if sniffer_mode == '1'\n.*?(?=\n\n         if en_mode_tun)/m]
abort 'Cannot locate the Sniffer generator block' unless block

def generate(block, config, mode, options = {})
  Object.const_set(:Value, Marshal.load(Marshal.dump(config)))
  sniffer_mode = mode
  fake_ip_mode = options.fetch(:dns_mode, 'fake-ip')
  sniffer_parse_pure_ip = options.fetch(:pure_ip, false)
  append_sniffer_config = options.key?(:custom)
  define_singleton_method(:safe_load_yaml) { |_path| options[:custom] }
  eval(block, binding)
  Value
ensure
  Object.send(:remove_const, :Value)
end

def assert(condition, message)
  abort message unless condition
end

[
  {},
  { 'sniffer' => nil },
  { 'sniffer' => { 'enable' => false } },
  { 'sniffer' => { 'enable' => true, 'override-destination' => false, 'skip-domain' => ['+.example.test'] } }
].each do |input|
  assert(generate(block, input, '2') == input, 'Follow Configuration File must preserve the source exactly')
  %w[0 invalid].each do |mode|
    output = generate(block, input, mode)
    expected = input.key?('sniffer') ? (input['sniffer'] || {}).merge('enable' => false) : nil
    assert(output['sniffer'] == expected && output.key?('sniffer') == input.key?('sniffer'), 'Off must retain existing behavior')
  end
end

on = generate(block, {}, '1', dns_mode: 'redir-host', pure_ip: true,
  custom: { 'sniffer' => { 'force-domain' => ['+.example.test'] } })['sniffer']
assert(on['enable'] == true && on['parse-pure-ip'] == true && on['force-dns-mapping'] == true, 'On must keep generated settings')
assert(on['sniff'].keys.sort == %w[HTTP QUIC TLS] && on['force-domain'] == ['+.example.test'], 'On must keep custom overrides')
puts 'PASS Sniffer source inheritance, compatibility with Off, and existing On overrides'
