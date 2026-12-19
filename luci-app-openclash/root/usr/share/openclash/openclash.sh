#!/bin/sh
. /lib/functions.sh
. /usr/share/openclash/ruby.sh
. /usr/share/openclash/openclash_ps.sh
. /usr/share/openclash/log.sh
. /usr/share/openclash/openclash_curl.sh
. /usr/share/openclash/openclash_direct_download.sh
. /usr/share/openclash/uci.sh

# One global lock: an update runs Ruby checks, core validation and the firewall/DNS
# fallback, concurrent runs would multiply peak memory.

update_interval=0
[ "$2" = "loop" ] && update_interval="$3"
case "$update_interval" in
   ''|*[!0-9]*) update_interval=0 ;;
esac

subscribe_update_due()
{
   local now last
   now=$(date +%s)
   last=$(cat "$update_state" 2>/dev/null)
   case "$last" in
      ''|*[!0-9]*) last=0 ;;
   esac
   [ $((now - last)) -ge $((update_interval * 60)) ]
}
if [ "$update_interval" -gt 0 ] && [ -n "$1" ]; then
   update_state="/tmp/openclash_cfg_update_$(printf '%s' "$1" | md5sum | cut -c1-8)"
   subscribe_update_due || exit 0
   # the slot is taken before the lock so a queued job is visible to the restart decision
   job_start
   # loop jobs queue so a scheduled refresh is not dropped when another one runs
   job_lock "/tmp/lock/openclash_subs.lock"
   # another job may have finished this subscription while this one was waiting
   if ! subscribe_update_due; then
      job_done 0
      exit 0
   fi
else
   job_start
   job_lock "/tmp/lock/openclash_subs.lock"
fi

LOGTIME=$(echo $(date "+%Y-%m-%d %H:%M:%S"))
LOG_FILE="/tmp/openclash.log"
CRON_FILE="/etc/crontabs/root"
CONFIG_PATH=$(uci_get_config "config_path")
router_self_proxy=$(uci_get_config "router_self_proxy" || echo 1)
FW4=$(command -v fw4)
CLASH="/etc/openclash/clash"
CLASH_CONFIG="/etc/openclash"
restart=0
norestart=0
exit_code=0
[ "$2" = "norestart" ] && norestart=1

urlencode() {
   if [ "$#" -eq 1 ]; then
      echo "$(/usr/share/openclash/openclash_urlencode.lua "$1")"
   fi
}

config_test()
{
   if [ -f "$CLASH" ]; then
      LOG_OUT "Config File Download Successful, Test If There is Any Errors..."
      local test_status
      test_info=$("$CLASH" -t -d "$CLASH_CONFIG" -f "$CFG_FILE" -age-secret-key "$SECRET_KEY" 2>&1)
      test_status=$?
      local IFS=$'\n'
      for i in $test_info; do
         if [ -n "$(echo "$i" |grep "configuration file")" ]; then
            local info=$(echo "$i" |sed "s# ${CFG_FILE} #【${name}】#g")
            LOG_OUT "$info..."
         else
            echo "$i" >> "$LOG_FILE"
         fi
      done
      if [ "$test_status" -ne 0 ] || [ -n "$(echo "$test_info" |grep "test failed")" ]; then
         LOG_ERROR "Subscription failed core validation; existing configuration was kept"
         return 1
      fi
   fi
   return 0
}

yaml_sub_log_error()
{
   case "$1" in
      FILTER) LOG_ERROR "Filter Proxies Failed, existing configuration was kept" ;;
      EMPTY) LOG_ERROR "Subscription response is empty; existing configuration was kept" ;;
      INVALID) LOG_ERROR "Subscription is not a valid Clash configuration; existing configuration was kept" ;;
      NO_PROXIES) LOG_ERROR "Subscription has no proxies or proxy providers; existing configuration was kept" ;;
      *) LOG_ERROR "Ruby Works Abnormally, Please Check The Ruby Library Depends!" ;;
   esac
}

# Prepares a downloaded subscription and filters proxies; quiet=1 leaves failure logging to the caller via YAML_SUB_STATUS.
yaml_sub_prepare()
{
   local status include_pattern="" exclude_pattern="" quiet="${1:-0}"
   if [ -z "$subscribe_url_param" ] && { [ -n "$key_match_param" ] || [ -n "$key_ex_match_param" ]; }; then
      [ "$quiet" = "1" ] || LOG_OUT "Config File【$name】Start Picking Nodes..."
      include_pattern="$key_match_param"
      exclude_pattern="$key_ex_match_param"
   fi
   status=$(ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e 'puts YAML.prepare_subscription(*ARGV)' "$CFG_FILE" "$include_pattern" "$exclude_pattern" 2>/dev/null)
   if [ $? -ne 0 ]; then
      status="UNAVAILABLE"
   fi
   YAML_SUB_STATUS="$status"
   case "$status" in
      OK) return 0 ;;
      FILTER)
         [ "$quiet" = "1" ] || yaml_sub_log_error "$status"
         return 2
         ;;
      EMPTY|INVALID|NO_PROXIES)
         [ "$quiet" = "1" ] || yaml_sub_log_error "$status"
         return 1
         ;;
      *)
         [ "$quiet" = "1" ] || yaml_sub_log_error "$status"
         return 0 ;;
   esac
}

# Subscription addresses carry credentials, the log names only the host.
url_host()
{
   printf '%s' "$1" | sed -E 's|^[A-Za-z][A-Za-z0-9+.-]*://||; s|^[^/?#]*@||; s|[/?#].*$||'
}

# The core downloads the account's subscription; the token goes over stdin.
config_download_managed()
{
   local core reply
   core="/etc/openclash/core/clash_meta"
   [ "$(uci_get_config "small_flash_memory")" = "1" ] && core="/tmp/etc/openclash/core/clash_meta"
   if ! "$core" -v 2>/dev/null | grep -q oix || ! "$core" oix managed-config --check >/dev/null 2>&1; then
      OIX_INSTALL_ONLY=1 /usr/share/openclash/openclash_core.sh Oix >/dev/null 2>&1
      if ! "$core" -v 2>/dev/null | grep -q oix || ! "$core" oix managed-config --check >/dev/null 2>&1; then
         LOG_ERROR "Config File【$name】Needs The oixCloud Core, Please Install It First"
         DOWNLOAD_RESULT=1
         return
      fi
   fi
   LOG_INFO "Config File【$name】Downloading Through The Core..."
   reply=$(printf '{"token":"%s","output":"%s"}' "$oix_token" "$CFG_FILE" | OIX_TEAM_MEMBER_ID="$oix_team_member_id" lua -e '
      local fs = require "luci.openclash"
      local json = require "luci.jsonc"
      local request = json.parse(io.read("*a"))
      request.team_member_id = os.getenv("OIX_TEAM_MEMBER_ID")
      local reply = fs.oix_current_config(request)
      if not reply then
         print("error=The oixCloud core is not installed or too old; install it from the Core settings and try again")
         os.exit(1)
      end
      if reply.error then
         print("error=" .. tostring(reply.error):gsub("[\r\n]", " "))
         os.exit(1)
      end
   ' 2>/dev/null)
   DOWNLOAD_RESULT=$?
   if [ "$DOWNLOAD_RESULT" -ne 0 ]; then
      LOG_OUT "Config File【$name】Download Failed:【$(printf '%s\n' "$reply" | sed -n 's/^error=//p')】"
      DOWNLOAD_RESULT=1
   fi
}

config_download()
{
RACE_VALIDATED=0
if [ -n "$oix_token" ]; then
   config_download_managed
   return
fi
local DEFER_ETAG_SAVE=1
LOG_TIP "Config File【$name】Downloading User-Agent【$sub_ua】..."
if [ -n "$sub_headers" ]; then
   LOG_TIP "Config File【$name】Custom Headers【$(echo "$sub_headers" | tr '\n' ',' | sed 's/,$//')】..."
fi
if [ -n "$subscribe_url_param" ] && [ -n "$c_address" ]; then
   LOG_INFO "Config File【$name】Downloading URL【$(url_host "$c_address")】..."
   DOWNLOAD_URL="${c_address}${subscribe_url_param}"
fi
if [ -z "$DOWNLOAD_URL" ]; then
   LOG_INFO "Config File【$name】Downloading URL【$(url_host "$subscribe_url")】..."
   DOWNLOAD_URL="${subscribe_url}"
fi
DOWNLOAD_PARAM="$sub_ua"
if direct_download_available; then
   config_download_race
else
   DOWNLOAD_FILE_CURL "$DOWNLOAD_URL" "$CFG_FILE" "$CONFIG_FILE" "$DOWNLOAD_PARAM" "$public_key" "$sub_headers"
   DOWNLOAD_RESULT=$?
fi
}

replace_subscription()
{
   if [ -z "$oix_token" ]; then
      mv -f "$1" "$CONFIG_FILE"
      return
   fi
   printf '%s\n' "$oix_token" | OIX_TEAM_MEMBER_ID="$oix_team_member_id" OIX_PENDING="$1" OIX_TARGET="$CONFIG_FILE" OIX_SECTION="$section" OIX_NAME="$name" lua -e '
      local fs = require "luci.openclash"
      local token = io.read("*l")
      local saved = fs.oix_with_session_lock(function()
         local uci = require "luci.model.uci".cursor()
         local section, pending = os.getenv("OIX_SECTION"), os.getenv("OIX_PENDING")
         if uci:get("openclash", "config", "oix_token") ~= token
            or (uci:get("openclash", "config", "oix_team_member_id") or "") ~= os.getenv("OIX_TEAM_MEMBER_ID")
            or uci:get("openclash", section, "name") ~= os.getenv("OIX_NAME") then return false end
         if pending ~= "" and not os.rename(pending, os.getenv("OIX_TARGET")) then return false end
         if uci:get("openclash", section, "address") ~= "oixcloud://managed" then
            if not uci:set("openclash", section, "address", "oixcloud://managed")
               or not uci:commit("openclash") then return "settings" end
         end
         return true
      end)
      os.exit(saved == "settings" and 2 or saved and 0 or 1)
   '
   case $? in
      0) return 0 ;;
      2) LOG_WARN "Configuration was saved, but settings could not be saved; check router storage and try again"; return 0 ;;
      *) return 1 ;;
   esac
}

config_su_check()
{
   LOG_OUT "Config File Test Successful, Check If There Is Any Update..."
   if [ -f "$CONFIG_FILE" ]; then
      cmp -s "$CONFIG_FILE" "$CFG_FILE"
      if [ "$?" -ne 0 ]; then
         LOG_OUT "Config File【$name】Are Updates, Start Replacing..."
      else
         if [ -n "$oix_token" ] && ! replace_subscription ""; then
            config_error
            return
         fi
         LOG_OUT "Config File【$name】No Change, Do Nothing!"
         [ -n "$NEW_ETAG" ] && SAVE_ETAG_TO_CACHE "$DOWNLOAD_URL" "$NEW_ETAG" "$CONFIG_FILE"
         rm -rf "$CFG_FILE"
         return
      fi
   else
      LOG_OUT "Config File【$name】Download Successful, Start To Create..."
   fi
   # Same-directory temp keeps the replacement atomic and preserves the file mode
   local temporary="${CONFIG_FILE}.tmp.$$"
   if ! cp "$CFG_FILE" "$temporary" || ! replace_subscription "$temporary"; then
      rm -f "$temporary"
      LOG_ERROR "Unable to save subscription; existing configuration was kept"
      config_error
      return
   fi
   rm -f "$CFG_FILE"
   [ -n "$NEW_ETAG" ] && SAVE_ETAG_TO_CACHE "$DOWNLOAD_URL" "$NEW_ETAG" "$CONFIG_FILE"
   LOG_OUT "Config File【$name】Update Successful!"
   if [ -z "$CONFIG_PATH" ] && [ -z "$oix_token" ]; then
      uci -q set openclash.config.config_path="$CONFIG_FILE"
      uci commit openclash
   fi
   local current_path="$CONFIG_PATH"
   if [ -n "$oix_token" ]; then
      current_path=$(uci_get_config "config_path")
      [ "$(uci_get_config "enable")" = 1 ] && pidof clash >/dev/null 2>&1 || return 0
   fi
   if [ "$CONFIG_FILE" = "$current_path" ] && [ "$norestart" -eq 0 ]; then
      restart=1
   fi
}

config_error()
{
   LOG_ERROR "【$name】Subscription update failed; existing configuration was kept"
   rm -rf "$CFG_FILE" 2>/dev/null
   exit_code=1
}

# Validates a race candidate in place; the caller's CFG_FILE stays unchanged.
validate_subscription_download()
{
   local candidate="$1" saved_cfg="$CFG_FILE" status
   CFG_FILE="$candidate"
   yaml_sub_prepare 1
   status=$?
   if [ "$status" -eq 0 ] && config_test; then
      CFG_FILE="$saved_cfg"
      return 0
   fi
   CFG_FILE="$saved_cfg"
   return 1
}

# Runs the proxy fetch and direct fetch concurrently; the first 0/2 result whose
# content validates wins and updates CFG_FILE/NEW_ETAG.
config_download_race()
{
   local race_dir proxy_dest direct_dest proxy_result direct_result proxy_pid direct_pid
   race_dir=$(mktemp -d /tmp/openclash-dl.XXXXXX) || return 1
   proxy_dest="$race_dir/proxy.cfg"
   direct_dest="$race_dir/direct.cfg"
   proxy_result="$race_dir/proxy.result"
   direct_result="$race_dir/direct.result"
   RACE_VALIDATED=0

   (
      DOWNLOAD_ID="proxy.$$"
      DEFER_ETAG_SAVE=1
      DOWNLOAD_FILE_CURL "$DOWNLOAD_URL" "$proxy_dest" "$CONFIG_FILE" "$sub_ua" "$public_key" "$sub_headers"
      rc=$?
      race_commit_result "$proxy_result" "$rc" "" "${NEW_ETAG:-}" ""
   ) &
   proxy_pid=$!

   (
      direct_download_subscription "$DOWNLOAD_URL" "$direct_dest" "$race_dir/direct.hdr" "$sub_ua" "$public_key" "$sub_headers"
      rc=$?
      etag=$(direct_read_etag "$race_dir/direct.hdr")
      race_commit_result "$direct_result" "$rc" "" "$etag" ""
   ) &
   direct_pid=$!

   race_wait_result "$proxy_result" "$direct_result" "$proxy_pid" "$direct_pid" validate_subscription_download "$proxy_dest" "$direct_dest"
   race_load_result "$RACE_WINNER_FILE"
   DOWNLOAD_RESULT="$RACE_RC"
   NEW_ETAG="$RACE_ETAG"
   if [ "$DOWNLOAD_RESULT" = "0" ] && [ -f "$RACE_WINNER_DEST" ]; then
      if mv -f "$RACE_WINNER_DEST" "$CFG_FILE"; then
         [ -n "$RACE_WINNER" ] && RACE_VALIDATED=1
      else
         DOWNLOAD_RESULT=1
      fi
   elif [ "$DOWNLOAD_RESULT" != "2" ]; then
      DOWNLOAD_RESULT=1
   fi
   rm -rf "$race_dir"
   return 0
}

server_key_match()
{
   local key_match key_word

   if [ -n "$(echo "$1" |grep "^ \{0,\}$")" ] || [ -n "$(echo "$1" |grep "^\t\{0,\}$")" ]; then
      return
   fi

   if [ -n "$(echo "$1" |grep "&")" ]; then
      key_word=$(echo "$1" |sed 's/&/ /g')
      for k in $key_word
      do
         if [ -z "$k" ]; then
            continue
         fi
         k="(?=.*$k)"
         key_match="$key_match$k"
      done
      key_match="^($key_match).*"
   else
      if [ -n "$1" ]; then
         key_match="($1)"
      fi
   fi

   if [ "$2" = "keyword" ]; then
      if [ -z "$key_match_param" ]; then
         key_match_param="$key_match"
      else
         key_match_param="$key_match_param|$key_match"
      fi
   elif [ "$2" = "ex_keyword" ]; then
        if [ -z "$key_ex_match_param" ]; then
         key_ex_match_param="$key_match"
      else
         key_ex_match_param="$key_ex_match_param|$key_match"
      fi
   fi
}

convert_custom_param()
{
   if ! (echo "$1" | grep -qE "^\w+=.+$") then
      return
   fi
   local p_name="${1%%=*}" p_value="${1#*=}"
   local encoded before rest previous
   encoded=$(urlencode "$p_value")
   case "$append_custom_params" in
      *"&$p_name="*)
         before=${append_custom_params%%"&$p_name="*}
         rest=${append_custom_params#*"&$p_name="}
         previous=${rest%%&*}
         append_custom_params="$before&$p_name=$previous\`$encoded${rest#"$previous"}"
         ;;
      *) append_custom_params="$append_custom_params&$p_name=$encoded" ;;
   esac
}

build_sub_headers()
{
   if [ -z "$sub_headers" ]; then
      sub_headers="$1"
   else
      sub_headers="$sub_headers
$1"
   fi
}

sub_overwrite_sync()
{
   local section="$1" name="$2" sub_ua="$3" reuse_url="$4" reuse_file="$5" rc
   [ -f "/usr/share/openclash/openclash_sub_overwrite.sh" ] || return 0
   sh /usr/share/openclash/openclash_sub_overwrite.sh sync "$section" "$name" "$sub_ua" "$reuse_url" "$reuse_file" >/dev/null 2>&1
   rc=$?
   if [ "$rc" -ne 0 ] && [ "$rc" -ne 2 ]; then
      LOG_WARN "【$name】Subscription Overwrite Module Sync Failed..."
      return 0
   fi
   [ "$rc" -eq 2 ] || return 0
   if [ "$norestart" -eq 0 ] && [ -n "$CONFIG_FILE" ] && [ "$CONFIG_FILE" = "$CONFIG_PATH" ]; then
      restart=1
   fi
}

sub_info_get()
{
   local section="$1" subscribe_url template_path subscribe_url_param template_path_encode key_match_param key_ex_match_param c_address de_ex_keyword sub_ua sub_headers append_custom_params SECRET_KEY public_key DOWNLOAD_URL DOWNLOAD_PARAM oix_token oix_team_member_id target_name target_base name_base reuse_url reuse_file ua_list ua_candidate ua_done sub_status last_yaml_status
   config_get "name" "$section" "name" "config"
   config_get "sub_convert" "$section" "sub_convert" "0"
   config_get "address" "$section" "address" ""
   config_get "keyword" "$section" "keyword" ""
   config_get "ex_keyword" "$section" "ex_keyword" ""
   config_get_bool "keyword_option" "$section" "keyword_option" "1"
   config_get "emoji" "$section" "emoji" ""
   config_get "udp" "$section" "udp" ""
   config_get "skip_cert_verify" "$section" "skip_cert_verify" ""
   config_get "sort" "$section" "sort" ""
   config_get "convert_address" "$section" "convert_address" "https://api.asailor.org/sub"
   config_get "template" "$section" "template" ""
   config_get "node_type" "$section" "node_type" ""
   config_get "rule_provider" "$section" "rule_provider" ""
   config_get "tfo" "$section" "tfo" ""
   config_get "tls13" "$section" "tls13" ""
   config_get "custom_template_url" "$section" "custom_template_url" ""
   config_get "de_ex_keyword" "$section" "de_ex_keyword" ""
   config_get "sub_ua" "$section" "sub_ua" "auto"
   config_list_foreach "$section" "sub_headers" build_sub_headers

   CONFIG_FILE="/etc/openclash/config/$name.yaml"
   CFG_FILE="/tmp/$name.yaml"

   if [ -n "$2" ]; then
      target_name="$2"
      target_base="${target_name##*/}"
      case "$target_base" in
         *.*) target_base="${target_base%.*}" ;;
      esac
      name_base="$name"
      case "$name_base" in
         *.yaml|*.yml) name_base="${name_base%.*}" ;;
      esac
      if [ "$target_name" != "$CONFIG_FILE" ] && [ "$target_name" != "$name" ] && [ "$target_name" != "$name_base" ] && [ "$target_base" != "$name_base" ]; then
         return
      fi
   fi

   if [ -n "$OPENCLASH_TARGET_CONFIG" ]; then
      case "$OPENCLASH_TARGET_CONFIG" in
         /etc/openclash/config/*)
            CONFIG_FILE="$OPENCLASH_TARGET_CONFIG"
            CFG_FILE="/tmp/${CONFIG_FILE##*/}"
            ;;
      esac
   fi

   # Older sign-ins used the smart suffix. Keep that file usable until the account page migrates it.
   if [ "$name" = "oixCloud" ] || [ "$name" = "oixCloud - smart" ]; then
      oix_token=$(uci_get_config "oix_token")
      oix_team_member_id=$(uci_get_config "oix_team_member_id")
      case "$oix_token" in
         *[!0-9a-f]*) oix_token="" ;;
      esac
      if [ -n "$oix_token" ]; then
         address="oixcloud://managed"
      elif [ -z "$address" ] || [ "$address" = "oixcloud://managed" ]; then
         if [ "$2" = "$name" ] || [ "$2" = "$CONFIG_FILE" ]; then
            LOG_ERROR "Config File【$name】Needs An oixCloud Sign-In, Nothing Was Updated"
            exit_code=1
         fi
         return
      fi
   fi

   if [ -z "$address" ]; then
      return
   fi

   SECRET_KEY=$(uci_get_age_secret_keys "$name" "${CONFIG_FILE##*/}") || { exit_code=1; return; }
   if [ -z "$oix_token" ]; then
      public_key=$(uci_age_key_lookup public "$name" "${CONFIG_FILE##*/}") || { exit_code=1; return; }
      if [ -z "$public_key" ] && [ -n "$SECRET_KEY" ]; then
         local core="/etc/openclash/core/clash_meta"
         [ "$(uci_get_config "small_flash_memory")" = "1" ] && core="/tmp/etc/openclash/core/clash_meta"
         public_key=$("$core" age convert "$SECRET_KEY" 2>/dev/null) || { exit_code=1; return; }
         [ -n "$public_key" ] || { exit_code=1; return; }
      fi
   fi

   if [ "$udp" = "true" ]; then
      udp="&udp=true"
   else
      udp=""
   fi

   if [ "$rule_provider" = "true" ]; then
      rule_provider="&expand=false&classic=true"
   else
      rule_provider=""
   fi

   if [ "$tfo" = "true" ]; then
      tfo="&tfo=true"
   else
      tfo=""
   fi

   if [ "$tls13" = "true" ]; then
      tls13="&tls13=true"
   else
      tls13=""
   fi

   if [ "$keyword_option" -eq 1 ]; then
      if [ ! -z "$keyword" ] || [ ! -z "$ex_keyword" ]; then
         config_list_foreach "$section" "keyword" server_key_match "keyword"
         config_list_foreach "$section" "ex_keyword" server_key_match "ex_keyword"
      fi

      if [ -n "$de_ex_keyword" ]; then
         for i in $de_ex_keyword;
         do
            if [ -z "$key_ex_match_param" ]; then
               key_ex_match_param="($i)"
            else
               key_ex_match_param="$key_ex_match_param|($i)"
            fi
         done
      fi
   fi
   if [ "${sub_convert:-0}" -eq 0 ]; then
      subscribe_url=$address
   elif [ "${sub_convert:-0}" -eq 1 ]; then
      while IFS= read -r line; do
         line=$(echo "$line" | tr -d '\r')
         subscribe_url=$([ -n "$subscribe_url" ] && echo "$subscribe_url|")$(urlencode "$line")
      done <<EOF
$address
EOF
      if [ -n "${template:-}" ]; then
         if [ "$template" != "0" ]; then
            template_path=$(grep "^$template," /usr/share/openclash/res/sub_ini.list | awk -F ',' '{print $3}' 2>/dev/null)
         else
            template_path=$custom_template_url
         fi
      fi
      config_list_foreach "$section" "custom_params" convert_custom_param
      [ -n "$key_match_param" ] && key_match_param="$(urlencode "(?i)$key_match_param")"
      [ -n "$key_ex_match_param" ] && key_ex_match_param="$(urlencode "(?i)$key_ex_match_param")"
      template_param=""
      if [ -n "$template_path" ]; then
         template_path_encode=$(urlencode "$template_path")
         template_param="&config=$template_path_encode"
      fi
      subscribe_url_param="?target=clash&new_name=true&url=$subscribe_url$template_param&include=$key_match_param&exclude=$key_ex_match_param&emoji=$emoji&list=false&sort=$sort$udp&scv=$skip_cert_verify&append_type=$node_type&fdn=true$rule_provider$tfo$tls13$append_custom_params"
      c_address="$convert_address"
   else
      subscribe_url=$address
   fi

   LOG_OUT "Start Updating Config File【$name】..."

   ua_done=0
   sub_status=0
   last_yaml_status=""
   if [ -n "$oix_token" ]; then
      ua_list="$sub_ua"
   else
      ua_list=$(ua_candidates "$sub_ua")
   fi
   while IFS= read -r ua_candidate; do
      [ -n "$ua_candidate" ] || continue
      sub_ua="$ua_candidate"
      config_download
      if [ "$DOWNLOAD_RESULT" -eq 2 ]; then
         ua_done=2
         break
      fi
      if [ "$DOWNLOAD_RESULT" -eq 0 ]; then
         if [ "${RACE_VALIDATED:-0}" = "1" ]; then
            last_yaml_status="${YAML_SUB_STATUS:-OK}"
            ua_done=1
            break
         fi
         yaml_sub_prepare 1
         sub_status=$?
         last_yaml_status="${YAML_SUB_STATUS:-}"
         if [ "$sub_status" -eq 0 ]; then
            if config_test; then
               ua_done=1
               break
            fi
            last_yaml_status=""
         elif [ "$sub_status" -eq 2 ]; then
            break
         fi
         rm -f "$CFG_FILE"
      fi
   done <<EOF
$ua_list
EOF
   if [ "$ua_done" = "1" ]; then
      config_su_check
   elif [ "$ua_done" = "2" ]; then
      LOG_OUT "Config File【$name】No Change, Do Nothing!"
   else
      [ -n "$last_yaml_status" ] && yaml_sub_log_error "$last_yaml_status"
      config_error
   fi

   reuse_url=""
   reuse_file=""
   if [ "${DOWNLOAD_RESULT:-}" = "0" ] || [ "${DOWNLOAD_RESULT:-}" = "2" ]; then
      reuse_url="$address"
      reuse_file="$CONFIG_FILE"
   fi
   sub_overwrite_sync "$section" "$name" "$sub_ua" "$reuse_url" "$reuse_file"
}

#分别获取订阅信息进行处理
config_load "openclash"
config_foreach sub_info_get "config_subscribe" "$1"
# the interval counts from the end of this update and must be written before the
# work lock is dropped, otherwise a queued loop job can read a stale state
[ "$update_interval" -gt 0 ] && [ -n "$1" ] && date +%s > "$update_state"
job_done "$restart"

# the caller (luci) judges the update result by this exit code
exit "$exit_code"
