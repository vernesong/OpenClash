#!/bin/sh
. /lib/functions.sh
. /usr/share/openclash/ruby.sh
. /usr/share/openclash/log.sh
. /usr/share/openclash/uci.sh

LOG_FILE="/tmp/openclash.log"
github_address_mod=$(uci_get_config "github_address_mod" || echo 0)
urltest_address_mod=$(uci_get_config "urltest_address_mod" || echo 0)
tolerance=$(uci_get_config "tolerance" || echo 0)
urltest_interval_mod=$(uci_get_config "urltest_interval_mod" || echo 0)

yml_other_set()
{
   # The program below takes its values from the environment.
   local oc_arg=0 oc_value
   for oc_value in "$@"; do
      oc_arg=$((oc_arg + 1))
      export "OC_ARG_$oc_arg=$oc_value"
   done
   export OC_github_address_mod="$github_address_mod"
   export OC_tolerance="$tolerance"
   export OC_urltest_address_mod="$urltest_address_mod"
   export OC_urltest_interval_mod="$urltest_interval_mod"
   ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e "
   begin
      Value = YAML.load_file_cached(ENV['OC_ARG_2'].to_s, '/tmp/yaml_change_marshal');
   rescue Exception => e
      YAML.LOG_ERROR('Load File Failed,【' + e.message + '】');
   end;

   begin
      thread_pool = [];
      # GEOIP replace
      geoip_pattern = /^GEOIP,([A-Za-z]{2}),([^,]+)(,.*)?/;
      match_pattern = /(^MATCH.*|^FINAL.*)/;
      thread_pool << YAML::Inline.new{
         #BT/P2P DIRECT Rules
         begin
            if ENV['OC_ARG_3'].to_s == '1' then
               if system('grep -qai category-public-tracker /etc/openclash/GeoSite.dat >/dev/null 2>&1') then
                  bt_rules = ['GEOSITE,category-public-tracker,DIRECT'];
               else
                  bt_rules = [
                     'DOMAIN-SUFFIX,awesome-hd.me,DIRECT',
                     'DOMAIN-SUFFIX,broadcasthe.net,DIRECT',
                     'DOMAIN-SUFFIX,chdbits.co,DIRECT',
                     'DOMAIN-SUFFIX,classix-unlimited.co.uk,DIRECT',
                     'DOMAIN-SUFFIX,empornium.me,DIRECT',
                     'DOMAIN-SUFFIX,gazellegames.net,DIRECT',
                     'DOMAIN-SUFFIX,hdchina.org,DIRECT',
                     'DOMAIN-SUFFIX,hdsky.me,DIRECT',
                     'DOMAIN-SUFFIX,icetorrent.org,DIRECT',
                     'DOMAIN-SUFFIX,jpopsuki.eu,DIRECT',
                     'DOMAIN-SUFFIX,keepfrds.com,DIRECT',
                     'DOMAIN-SUFFIX,madsrevolution.net,DIRECT',
                     'DOMAIN-SUFFIX,m-team.cc,DIRECT',
                     'DOMAIN-SUFFIX,nanyangpt.com,DIRECT',
                     'DOMAIN-SUFFIX,ncore.cc,DIRECT',
                     'DOMAIN-SUFFIX,open.cd,DIRECT',
                     'DOMAIN-SUFFIX,ourbits.club,DIRECT',
                     'DOMAIN-SUFFIX,passthepopcorn.me,DIRECT',
                     'DOMAIN-SUFFIX,privatehd.to,DIRECT',
                     'DOMAIN-SUFFIX,redacted.ch,DIRECT',
                     'DOMAIN-SUFFIX,springsunday.net,DIRECT',
                     'DOMAIN-SUFFIX,tjupt.org,DIRECT',
                     'DOMAIN-SUFFIX,totheglory.im,DIRECT',
                     'DOMAIN-SUFFIX,smtp,DIRECT',
                     'DOMAIN-KEYWORD,announce,DIRECT',
                     'DOMAIN-KEYWORD,torrent,DIRECT',
                     'DOMAIN-KEYWORD,tracker,DIRECT'
                  ];
               end;

               Value['rules'] = bt_rules + Value['rules'].to_a;

               match_group=Value['rules'].grep(match_pattern)[0];
               if not match_group.nil? then
                  common_port_group = (match_group.split(',')[-1] =~ /^no-resolve$|^src$/) ? match_group.split(',')[-2] : match_group.split(',')[-1];
                  if not common_port_group.nil? then
                     ruby_add_index = Value['rules'].index(Value['rules'].grep(match_pattern).first);
                     ruby_add_index ||= -1;

                     process_rules = [
                        'PROCESS-NAME,aria2c,DIRECT',
                        'PROCESS-NAME,BitComet,DIRECT',
                        'PROCESS-NAME,fdm,DIRECT',
                        'PROCESS-NAME,NetTransport,DIRECT',
                        'PROCESS-NAME,qbittorrent,DIRECT',
                        'PROCESS-NAME,Thunder,DIRECT',
                        'PROCESS-NAME,transmission-daemon,DIRECT',
                        'PROCESS-NAME,transmission-qt,DIRECT',
                        'PROCESS-NAME,uTorrent,DIRECT',
                        'PROCESS-NAME,WebTorrent,DIRECT',
                        'PROCESS-NAME,Folx,DIRECT',
                        'PROCESS-NAME,Transmission,DIRECT',
                        'PROCESS-NAME,WebTorrent Helper,DIRECT',
                        'PROCESS-NAME,v2ray,DIRECT',
                        'PROCESS-NAME,ss-local,DIRECT',
                        'PROCESS-NAME,ssr-local,DIRECT',
                        'PROCESS-NAME,ss-redir,DIRECT',
                        'PROCESS-NAME,ssr-redir,DIRECT',
                        'PROCESS-NAME,ss-server,DIRECT',
                        'PROCESS-NAME,trojan-go,DIRECT',
                        'PROCESS-NAME,xray,DIRECT',
                        'PROCESS-NAME,hysteria,DIRECT',
                        'PROCESS-NAME,singbox,DIRECT',
                        'PROCESS-NAME,UUBooster,DIRECT',
                        'PROCESS-NAME,uugamebooster,DIRECT',
                        'DST-PORT,80,' + common_port_group,
                        'DST-PORT,443,' + common_port_group
                     ];

                     process_rules.reverse.each{|rule| Value['rules'].insert(ruby_add_index, rule)};
                  end;
               end;

               Value['rules'].to_a.collect!{|x|
                  x.to_s.gsub(geoip_pattern, 'GEOIP,\1,DIRECT\3').gsub(match_pattern, 'MATCH,DIRECT')
               };
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Set BT/P2P DIRECT Rules Failed,【' + e.message + '】');
         end;

         begin
            CUSTOM_RULE = File::exist?('/etc/openclash/custom/openclash_custom_rules.list') ? YAML.load_file('/etc/openclash/custom/openclash_custom_rules.list') : {};
            CUSTOM_RULE_2 = File::exist?('/etc/openclash/custom/openclash_custom_rules_2.list') ? YAML.load_file('/etc/openclash/custom/openclash_custom_rules_2.list') : {};

            CONFIG_GROUP = (['DIRECT', 'REJECT', 'GLOBAL', 'REJECT-DROP', 'PASS', 'COMPATIBLE'] +
            (Value['proxy-groups'].is_a?(Array) ? Value['proxy-groups'].select { |x| x.is_a?(Hash) }.map { |x| x['name'] } : []) +
            (Value['proxies'].is_a?(Array) ? Value['proxies'].select { |x| x.is_a?(Hash) }.map { |x| x['name'] } : []) +
            (Value['sub-rules'].is_a?(Hash) ? Value['sub-rules'].keys : []) +
            (CUSTOM_RULE.is_a?(Hash) && CUSTOM_RULE['sub-rules'].is_a?(Hash) ? CUSTOM_RULE['sub-rules'].keys : []) +
            (CUSTOM_RULE_2.is_a?(Hash) && CUSTOM_RULE_2['sub-rules'].is_a?(Hash) ? CUSTOM_RULE_2['sub-rules'].keys : [])).uniq;
         rescue Exception => e
            CONFIG_GROUP = ['DIRECT', 'REJECT', 'GLOBAL', 'REJECT-DROP', 'PASS', 'COMPATIBLE'];
         end;
         CONFIG_GROUP_HASH = CONFIG_GROUP.map{|x| [x, true]}.to_h;

         #Custom Rules
         begin
            if ENV['OC_ARG_1'].to_s == '1' then
               custom_files = [
                  { file: '/etc/openclash/custom/openclash_custom_rules.list', position: 'top' },
                  { file: '/etc/openclash/custom/openclash_custom_rules_2.list', position: 'bottom' }
               ];

                  # 在开始对 custom_files 进行插入之前，记录当前 rules 中 GEOIP、MATCH、DST-PORT,80 的原始规则文本（锚点）
                  anchors_orig = {}
                  if Value.has_key?('rules') and not Value['rules'].to_a.empty? then
                     anchors_orig[:dst80_rule] = Value['rules'].grep(/DST-PORT,80/).last
                     anchors_orig[:match_rule] = Value['rules'].grep(match_pattern).first
                     anchors_orig[:geo_rule] = Value['rules'].grep(geoip_pattern).first
                  else
                     anchors_orig[:dst80_rule] = nil
                     anchors_orig[:match_rule] = nil
                     anchors_orig[:geo_rule] = nil
                  end;

               custom_data_cache = {};
               custom_files.each{|file_info|
                  if File::exist?(file_info[:file]) then
                     custom_data = custom_data_cache.fetch(file_info[:file]){ custom_data_cache[file_info[:file]] = YAML.load_file(file_info[:file]); };
                     next unless custom_data;

                     rules_array = case custom_data.class.to_s
                        when 'Hash'
                           custom_data['rules'].to_a if custom_data['rules'].class.to_s == 'Array'
                        when 'Array'
                           custom_data
                        when 'String'
                           YAML.LOG_WARN(file_info[:position] == 'top' ? 'Skiped The Priority Custom Rules File Because The Content Is Not YAML' : 'Skiped The Extended Custom Rules File Because The Content Is Not YAML');
                           []
                        else
                           []
                     end;

                     rule_providers_array = case custom_data.class.to_s
                        when 'Hash'
                           custom_data['rule-providers'].to_a if custom_data['rule-providers'].class.to_s == 'Hash'
                        else
                           []
                     end;

                     if rule_providers_array and not rule_providers_array.empty? then
                        Value['rule-providers'] ||= {};
                        Value['rule-providers'] = Value['rule-providers'].merge!(custom_data['rule-providers']);
                     end;

                     next unless rules_array and not rules_array.empty?;

                     ipv4_regex = /^(\d{1,3}\.){3}\d{1,3}$/;
                     ipv6_regex = /^(([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}|([0-9a-fA-F]{1,4}:){1,7}:|([0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}|([0-9a-fA-F]{1,4}:){1,5}(:[0-9a-fA-F]{1,4}){1,2}|([0-9a-fA-F]{1,4}:){1,4}(:[0-9a-fA-F]{1,4}){1,3}|([0-9a-fA-F]{1,4}:){1,3}(:[0-9a-fA-F]{1,4}){1,4}|([0-9a-fA-F]{1,4}:){1,2}(:[0-9a-fA-F]{1,4}){1,5}|[0-9a-fA-F]{1,4}:((:[0-9a-fA-F]{1,4}){1,6})|:((:[0-9a-fA-F]{1,4}){1,7}|:)|fe80:(:[0-9a-fA-F]{0,4}){0,4}%[0-9a-zA-Z]+|::(ffff(:0{1,4})?:)?((25[0-5]|(2[0-4]|1?[0-9])?[0-9])\.){3}(25[0-5]|(2[0-4]|1?[0-9])?[0-9])|([0-9a-fA-F]{1,4}:){1,4}:((25[0-5]|(2[0-4]|1?[0-9])?[0-9])\.){3}(25[0-5]|(2[0-4]|1?[0-9])?[0-9]))$/;
                     cidr_regex = /\/\d+$/;
                     rule_suffix_regex = /^no-resolve$|^src$/;

                     ip_rule_types = ['IP-CIDR', 'IP-CIDR6', 'SRC-IP-CIDR', 'SRC-IP-CIDR6', 'IP-SUFFIX', 'SRC-IP-SUFFIX'];
                     transformed_rules = rules_array.map{|x|
                        x = x.to_s;
                        parts = x.split(',');
                        if parts.length >= 2 && ip_rule_types.include?(parts[0].strip.upcase) then
                           ip_part = parts[1].strip;
                           if ip_part !~ cidr_regex then
                              # IPv4
                              if ip_part =~ ipv4_regex then
                                 octets = ip_part.split('.');
                                 valid_ipv4 = octets.all? { |octet| octet.to_i >= 0 && octet.to_i <= 255 };
                                 if valid_ipv4 then
                                    parts[1] = ip_part + '/32';
                                    x = parts.join(',');
                                 end;
                              # IPv6
                              elsif ip_part =~ ipv6_regex then
                                 parts[1] = ip_part + '/128';
                                 x = parts.join(',');
                              end;
                           end;
                        end;
                        x;
                     };

                     valid_rules = transformed_rules.select{|x|
                        next false if x.strip.empty?;
                        RULE_GROUP = ((x.split(',')[-1] =~ rule_suffix_regex) ? x.split(',')[-2] : x.split(',')[-1]).strip;
                        if CONFIG_GROUP_HASH[RULE_GROUP] then
                           true;
                        else
                           YAML.LOG_WARN('Skiped The Custom Rule Because Group & Proxy Not Found:【' + x + '】');
                           false;
                        end;
                     };

                     if Value.has_key?('rules') and not Value['rules'].to_a.empty? then
                        if file_info[:position] == 'top' then
                           Value['rules'] = valid_rules + Value['rules'];
                        else
                           ruby_add_index = nil;
                           if anchors_orig[:dst80_rule]
                              ruby_add_index = Value['rules'].rindex(anchors_orig[:dst80_rule])
                           end;
                           if ruby_add_index.nil? and anchors_orig[:match_rule]
                              ruby_add_index = Value['rules'].rindex(anchors_orig[:match_rule])
                           end;
                           if ruby_add_index.nil? and anchors_orig[:geo_rule]
                              ruby_add_index = Value['rules'].rindex(anchors_orig[:geo_rule])
                           end;
                           ruby_add_index ||= -1;

                           if ruby_add_index == -1 then
                              Value['rules'] = Value['rules'] + valid_rules;
                           else
                              Value['rules'] = Value['rules'][0...ruby_add_index] + valid_rules + Value['rules'][ruby_add_index..-1];
                           end;
                        end;
                        Value['rules'] = Value['rules'].uniq;
                     else
                        Value['rules'] = valid_rules.uniq;
                     end;
                  end;
               };

               # SUB-RULE
               ['sub-rules'].each{|key|
                  custom_files.each{|file_info|
                     if File::exist?(file_info[:file]) then
                        custom_data = custom_data_cache.fetch(file_info[:file]){ custom_data_cache[file_info[:file]] = YAML.load_file(file_info[:file]); };
                        if custom_data.is_a?(Hash) then
                           if not custom_data[key].to_a.empty? and custom_data[key].class.to_s == 'Hash' then
                              if Value.has_key?(key) and not Value[key].to_a.empty? then
                                 Value[key] = Value[key].merge!(custom_data[key]);
                              else
                                 Value[key] = custom_data[key];
                              end;
                           end;
                        end;
                     end;
                  };
               };
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Set Custom Rules Failed,【' + e.message + '】');
         end;

         #Router Self Proxy Rule
         begin
            if ENV['OC_ARG_4'].to_s == '0' and ENV['OC_ARG_6'].to_s != '2' and ENV['OC_ARG_7'].to_s == 'fake-ip' and not ENV['OC_ARG_5'].to_s.empty? then
               router_rule = 'SRC-IP-CIDR,' + ENV['OC_ARG_5'].to_s + '/32,DIRECT';
               if Value.has_key?('rules') and not Value['rules'].to_a.empty? then
                  if not Value['rules'].to_a.include?(router_rule) then
                     Value['rules']=Value['rules'].to_a.insert(0, router_rule);
                  end;
               else
                  Value['rules']=[router_rule];
               end;
            elsif Value.has_key?('rules') and not Value['rules'].to_a.empty? then
               Value['rules'].delete('SRC-IP-CIDR,' + ENV['OC_ARG_5'].to_s + '/32,DIRECT');
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Set Router Self Proxy Rule Failed,【' + e.message + '】');
         end;
      };

      thread_pool << YAML::Inline.new{
         threads = [];

         #provider CDN
         begin
            provider_configs = {'proxy-providers' => 'proxy_provider', 'rule-providers' => 'rule_provider'};
            provider_configs.each do |provider_type, path_prefix|
               if Value.key?(provider_type) && Value[provider_type].is_a?(Hash) then
                  Value[provider_type].each{|name, config|
                     next unless config.is_a?(Hash);
                     threads << YAML::Inline.new {
                        # CDN
                        if ENV['OC_github_address_mod'].to_s != '0' and config['url'] then
                           if config['url'] =~ /^https:\/\/raw.githubusercontent.com/ then
                              if ENV['OC_github_address_mod'].to_s == 'https://cdn.jsdelivr.net/' or
                                 ENV['OC_github_address_mod'].to_s == 'https://fastly.jsdelivr.net/' or
                                 ENV['OC_github_address_mod'].to_s == 'https://testingcf.jsdelivr.net/' then
                                 url_parts = config['url'].split('/');
                                 url_suffix = (url_parts[3] and url_parts[4]) ? config['url'].split(url_parts[2] + '/' + url_parts[3] + '/' + url_parts[4] + '/')[1] : nil;
                                 if url_suffix then
                                    config['url'] = ENV['OC_github_address_mod'].to_s + 'gh/' + url_parts[3] + '/' + url_parts[4] + '@' + url_suffix;
                                 end;
                              else
                                 config['url'] = ENV['OC_github_address_mod'].to_s + config['url'];
                              end;
                           elsif config['url'] =~ /^https:\/\/(raw.|gist.)(githubusercontent.com|github.com)/ then
                              config['url'] = ENV['OC_github_address_mod'].to_s + config['url'];
                           end;
                        end;
                     };
                  };
               end;
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Edit Provider CDN Failed,【' + e.message + '】');
         end;

         # tolerance
         begin
            if ENV['OC_tolerance'].to_s.to_i > 0 and Value.key?('proxy-groups') and Value['proxy-groups'].is_a?(Array) then
               Value['proxy-groups'].each{|group|
                  next unless group.is_a?(Hash);
                  threads << YAML::Inline.new {
                     if group['type'] == 'url-test' then
                        group['tolerance'] = ENV['OC_tolerance'].to_s.to_i;
                     end;
                  };
               };
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Edit URL-Test Group Tolerance Option Failed,【' + e.message + '】');
         end;

         # URL-Test interval
         begin
            if ENV['OC_urltest_interval_mod'].to_s.to_i > 0 then
               if Value.key?('proxy-groups') and Value['proxy-groups'].is_a?(Array) then
                  Value['proxy-groups'].each{|group|
                     next unless group.is_a?(Hash);
                     threads << YAML::Inline.new {
                        if ['url-test', 'fallback', 'load-balance', 'smart'].include?(group['type']) then
                           group['interval'] = ENV['OC_urltest_interval_mod'].to_s.to_i;
                        end;
                     };
                  };
               end;
               if Value['proxy-providers'].is_a?(Hash) then
                  Value['proxy-providers'].each{|name, provider|
                     next unless provider.is_a?(Hash);
                     threads << YAML::Inline.new {
                        if provider['health-check'].is_a?(Hash) and provider['health-check']['enable'] then
                           provider['health-check']['interval'] = ENV['OC_urltest_interval_mod'].to_s.to_i;
                        end;
                     };
                  };
               end;
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Edit URL-Test Interval Failed,【' + e.message + '】');
         end;

         # health-check url
         begin
            if ENV['OC_urltest_address_mod'].to_s != '0' and not ENV['OC_urltest_address_mod'].to_s.empty? then
               if Value['proxy-providers'].is_a?(Hash) then
                  Value['proxy-providers'].each{|name, provider|
                     next unless provider.is_a?(Hash);
                     threads << YAML::Inline.new {
                        if provider['health-check'].is_a?(Hash) and provider['health-check']['enable'] then
                           provider['health-check']['url'] = ENV['OC_urltest_address_mod'].to_s;
                        end;
                     };
                  };
               end;
               if Value.key?('proxy-groups') and Value['proxy-groups'].is_a?(Array) then
                  Value['proxy-groups'].each{|group|
                     next unless group.is_a?(Hash);
                     threads << YAML::Inline.new {
                        if ['url-test', 'fallback', 'load-balance', 'smart'].include?(group['type']) then
                           group['url'] = ENV['OC_urltest_address_mod'].to_s;
                        end;
                     };
                  };
               end;
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Edit URL-Test URL Failed,【' + e.message + '】');
         end;

         # smart auto switch
         begin
            if (ENV['OC_ARG_8'].to_s == '1' or ENV['OC_ARG_9'].to_s == '1' or ENV['OC_ARG_11'].to_s != '0' or ENV['OC_ARG_12'].to_s != '0' or ENV['OC_ARG_12'].to_s == '1' or ENV['OC_ARG_13'].to_s == '1' or ENV['OC_ARG_14'].to_s != '0') and Value.key?('proxy-groups') and Value['proxy-groups'].is_a?(Array) then
               Value['proxy-groups'].each{|group|
                  next unless group.is_a?(Hash);
                  threads << YAML::Inline.new {
                     if ENV['OC_ARG_8'].to_s == '1' and ['url-test', 'load-balance'].include?(group['type']) then
                        group['type'] = 'smart';
                     end;
                     if group['type'] == 'smart' then
                        if ENV['OC_ARG_9'].to_s == '1' then
                           group['collectdata'] = true;
                           group['sample-rate'] = ENV['OC_ARG_10'].to_s.to_f;
                        end;
                        if ENV['OC_ARG_11'].to_s != '0'then
                           group['policy-priority'] = ENV['OC_ARG_11'].to_s;
                        end;
                        if ENV['OC_ARG_12'].to_s == '1' then
                           group['uselightgbm'] = true;
                        end;
                        if ENV['OC_ARG_13'].to_s == '1' then
                           group['prefer-asn'] = true;
                        end;
                        if ENV['OC_ARG_14'].to_s != '0' then
                           group['tolerance'] = ENV['OC_ARG_14'].to_s.to_i;
                        end;
                     end;
                  };
               };
            end;
         rescue Exception => e
            YAML.LOG_ERROR('Setting Smart Auto Switch Failed,【' + e.message + '】');
         end;

         threads.each(&:join);
      };

      thread_pool.each(&:join);

   rescue Exception => e
      YAML.LOG_ERROR('Config File Overwrite Failed,【%s】' % [e.message]);
   else
      begin
         YAML.dump(Value, ENV['OC_ARG_2'].to_s);
      rescue Exception => e
         YAML.LOG_ERROR('Write file failed:【%s】' % [e.message]);
      end;
   ensure
      File.delete('/tmp/yaml_change_marshal') rescue nil;
   end" 2>/dev/null >> $LOG_FILE
}

yml_other_set "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" "${10}" "${11}" "${12}" "${13}" "${14}"