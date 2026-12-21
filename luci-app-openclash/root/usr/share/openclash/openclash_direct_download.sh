#!/bin/sh

# Shared direct-download helpers for the concurrent proxy/direct race. Direct
# requests run as gid 65534 (which the OpenClash output rules bypass, matching
# the core's own nogroup traffic) and resolve real addresses through the core
# DNS query API instead of dnsmasq's fake-ip answers.

. /usr/share/openclash/openclash_ps.sh
. /usr/share/openclash/log.sh

DIRECT_CURL_LUA="/usr/share/openclash/openclash_direct_curl.lua"
SUB_UA_LIST_FILE="/usr/share/openclash/res/sub_ua.list"

direct_download_available()
{
   local self_proxy="${router_self_proxy:-}"
   if [ -z "$self_proxy" ]; then
      self_proxy=$(uci_get_config "router_self_proxy" 2>/dev/null || echo 1)
   fi
   [ "$self_proxy" = "1" ] && pidof clash >/dev/null 2>&1
}

# Shared with the LuCI page and controller through res/sub_ua.list; auto tries one
# combined User-Agent built from all concrete entries first, then each entry in order.
# The preset file is the only source of built-in UA values.
ua_candidates()
{
   local ua="$1" line combined="" found=0
   case "$ua" in
      ''|auto)
         if [ -r "$SUB_UA_LIST_FILE" ]; then
            while IFS= read -r line || [ -n "$line" ]; do
               line="${line%%#*}"
               line="${line#"${line%%[![:space:]]*}"}"
               line="${line%"${line##*[![:space:]]}"}"
               if [ -n "$line" ] && [ "$line" != "auto" ]; then
                  combined="${combined:+$combined }$line"
                  found=1
               fi
            done < "$SUB_UA_LIST_FILE"
            if [ "$found" = 1 ]; then
               printf '%s\n' "$combined"
               while IFS= read -r line || [ -n "$line" ]; do
                  line="${line%%#*}"
                  line="${line#"${line%%[![:space:]]*}"}"
                  line="${line%"${line##*[![:space:]]}"}"
                  if [ -n "$line" ] && [ "$line" != "auto" ]; then
                     printf '%s\n' "$line"
                  fi
               done < "$SUB_UA_LIST_FILE"
            fi
         fi
         ;;
      *)
         printf '%s\n' "$ua"
         ;;
   esac
}

core_dns_query()
{
   local host="$1" type="$2" port secret
   port=$(uci -q get openclash.config.cn_port 2>/dev/null)
   [ -n "$port" ] || port=9090
   secret=$(uci -q get openclash.config.dashboard_password 2>/dev/null)
   curl -s -m 3 -H "Authorization: Bearer $secret" \
      "http://127.0.0.1:$port/dns/query?name=$host&type=$type" 2>/dev/null
}

core_dns_resolve()
{
   local host="$1" answer ips
   answer=$(core_dns_query "$host" A)
   ips=$(printf '%s' "$answer" | jsonfilter -e '@.Answer[*].data' 2>/dev/null | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$')
   if [ -z "$ips" ]; then
      answer=$(core_dns_query "$host" AAAA)
      ips=$(printf '%s' "$answer" | jsonfilter -e '@.Answer[*].data' 2>/dev/null | grep -E '^[0-9A-Fa-f:]+$')
   fi
   printf '%s\n' "$ips" | awk 'NF && !seen[$0]++'
}

direct_is_ip_literal()
{
   case "$1" in
      *:*) return 0 ;;
   esac
   printf '%s' "$1" | grep -Eq '^[0-9]{1,3}(\.[0-9]{1,3}){3}$'
}

direct_split_url()
{
   local url="$1" rest raw_authority authority path
   DIRECT_SCHEME="${url%%://*}"
   rest="${url#*://}"
   raw_authority="${rest%%[/?#]*}"
   path="${rest#"$raw_authority"}"
   case "$path" in
      '') path="/" ;;
      \?*) path="/$path" ;;
      \#*) path="/" ;;
   esac
   authority="${raw_authority##*@}"
   DIRECT_AUTHORITY="$authority"
   DIRECT_PATH="$path"
   DIRECT_HOST="$authority"
   DIRECT_PORT=""
   case "$authority" in
      \[*\]:*) DIRECT_HOST="${authority%]:*}"; DIRECT_HOST="${DIRECT_HOST#[}"; DIRECT_PORT="${authority##*]:}" ;;
      \[*\]) DIRECT_HOST="${authority#[}"; DIRECT_HOST="${DIRECT_HOST%]}" ;;
      *:*) DIRECT_HOST="${authority%%:*}"; DIRECT_PORT="${authority##*:}" ;;
   esac
   if [ -z "$DIRECT_PORT" ]; then
      if [ "$DIRECT_SCHEME" = "https" ]; then DIRECT_PORT=443; else DIRECT_PORT=80; fi
   fi
}

direct_curl_fetch()
{
   local url="$1" dest="$2" hdr_out="$3" ua="$4" hdr_extra="${5:-}"
   local cur_url="$url" attempt=0 raw_code code curl_rc loc base dir err_tmp ips ip h
   err_tmp="${dest}.err.$$"
   rm -f "$dest" "$hdr_out" "$err_tmp"
   while [ "$attempt" -lt 10 ]; do
      attempt=$((attempt + 1))
      direct_split_url "$cur_url"
      case "$DIRECT_SCHEME" in
         http|https) ;;
         *)
            DIRECT_ERROR="Unsupported URL scheme"
            DIRECT_HTTP_CODE="000"
            rm -f "$dest" "$hdr_out" "$err_tmp"
            return 1
            ;;
      esac
      set -- -sS --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 \
         -H "User-Agent: $ua" -D "$hdr_out" -o "$dest" -w '%{http_code}'
      if [ -n "$hdr_extra" ] && [ -f "$hdr_extra" ]; then
         while IFS= read -r h || [ -n "$h" ]; do
            [ -n "$h" ] || continue
            set -- "$@" -H "$h"
         done < "$hdr_extra"
      fi
      if ! direct_is_ip_literal "$DIRECT_HOST"; then
         ips=$(core_dns_resolve "$DIRECT_HOST")
         if [ -z "$ips" ]; then
            DIRECT_ERROR="DNS resolution failed for $DIRECT_HOST"
            DIRECT_HTTP_CODE="000"
            rm -f "$dest" "$hdr_out" "$err_tmp"
            return 1
         fi
         for ip in $ips; do
            case "$ip" in
               *:*) set -- "$@" --resolve "$DIRECT_HOST:$DIRECT_PORT:[$ip]" ;;
               *) set -- "$@" --resolve "$DIRECT_HOST:$DIRECT_PORT:$ip" ;;
            esac
         done
      fi
      rm -f "$hdr_out" "$err_tmp"
      raw_code=$(lua "$DIRECT_CURL_LUA" "$@" "$cur_url" 2>"$err_tmp")
      curl_rc=$?
      code=$(printf '%s\n' "$raw_code" | tr -d '\r' | grep -E '^[0-9]{3}$' | tail -n 1)
      [ -n "$code" ] || code=000
      DIRECT_HTTP_CODE="$code"
      if [ "$curl_rc" -eq 0 ] && [ "$code" = "200" ] && [ -s "$dest" ]; then
         rm -f "$err_tmp"
         return 0
      fi
      if [ "$curl_rc" -eq 0 ] && [ "$code" = "304" ]; then
         rm -f "$dest" "$err_tmp"
         return 2
      fi
      case "$code" in
         301|302|303|307|308)
            loc=$(grep -i '^location:' "$hdr_out" 2>/dev/null | tail -n 1 | sed 's/^[Ll]ocation:[[:space:]]*//' | tr -d '\r\n')
            if [ -z "$loc" ]; then
               DIRECT_ERROR="Redirect without Location"
               rm -f "$dest" "$hdr_out" "$err_tmp"
               return 1
            fi
            case "$loc" in
               http://*|https://*) cur_url="$loc" ;;
               //*) cur_url="$DIRECT_SCHEME:$loc" ;;
               /*) cur_url="$DIRECT_SCHEME://$DIRECT_AUTHORITY$loc" ;;
               *)
                  base="${DIRECT_PATH%%[?#]*}"
                  dir="${base%/*}"
                  [ -n "$dir" ] || dir="/"
                  cur_url="$DIRECT_SCHEME://$DIRECT_AUTHORITY$dir/$loc"
                  ;;
            esac
            rm -f "$dest" "$hdr_out"
            continue
            ;;
      esac
      DIRECT_ERROR=$(tail -n 1 "$err_tmp" 2>/dev/null | tr -d '\r')
      [ -n "$DIRECT_ERROR" ] || DIRECT_ERROR="HTTP status $code"
      rm -f "$dest" "$hdr_out" "$err_tmp"
      return 1
   done
   DIRECT_ERROR="Too many redirects"
   DIRECT_HTTP_CODE="000"
   rm -f "$dest" "$hdr_out" "$err_tmp"
   return 1
}

direct_download_subscription()
{
   local url="$1" dest="$2" hdr_out="$3" ua="$4" age_key="$5" custom_headers="$6" hfile="" rc
   if [ -n "$age_key" ] || [ -n "$custom_headers" ]; then
      hfile="${dest}.headers.$$"
      rm -f "$hfile"
      if [ -n "$age_key" ]; then
         printf 'X-Age-Public-Key: %s\n' "$age_key" > "$hfile"
      else
         : > "$hfile"
      fi
      if [ -n "$custom_headers" ]; then
         printf '%s\n' "$custom_headers" | tr -d '\r' >> "$hfile"
      fi
   fi
   direct_curl_fetch "$url" "$dest" "$hdr_out" "$ua" "$hfile"
   rc=$?
   [ -n "$hfile" ] && rm -f "$hfile"
   return "$rc"
}

direct_etag_header_value()
{
   local etag_path="$1" url="$2" cached_etag cached_url cached_hash file_hash
   [ -n "$etag_path" ] && [ -e "$etag_path" ] || return 0
   cached_etag=$(GET_ETAG_BY_PATH "$etag_path" 2>/dev/null)
   cached_url=$(GET_ETAG_URL_BY_PATH "$etag_path" 2>/dev/null)
   cached_hash=$(GET_ETAG_HASH_BY_PATH "$etag_path" 2>/dev/null)
   [ -n "$cached_etag" ] && [ -n "$cached_hash" ] || return 0
   if [ -n "$cached_url" ] && [ "$cached_url" != "$url" ]; then return 0; fi
   file_hash=$(md5sum "$etag_path" 2>/dev/null)
   file_hash=${file_hash%% *}
   [ -n "$file_hash" ] && [ "$cached_hash" = "$file_hash" ] || return 0
   printf 'If-None-Match: "%s"\n' "$cached_etag"
}

direct_read_etag()
{
   local hdr_file="$1"
   [ -s "$hdr_file" ] || return 0
   grep -i '^etag:' "$hdr_file" 2>/dev/null | tail -n 1 | cut -d' ' -f2- | tr -d '\r\n' | sed 's/^"//;s/"$//'
}

direct_curl_fetch_file()
{
   local url="$1" ua="$2" dest="$3" etag_path="$4" hfile="" etag_line rc state_tmp
   CURL_ERROR=""
   CURL_HTTP_CODE=""
   CURL_ETAG=""
   rm -f "${dest}.hdr"
   etag_line=$(direct_etag_header_value "$etag_path" "$url")
   if [ -n "$etag_line" ]; then
      hfile="${dest}.headers.$$"
      printf '%s\n' "$etag_line" > "$hfile"
   fi
   if [ -n "$OC_PROGRESS_STATE" ]; then
      rm -f "$OC_PROGRESS_STATE"
      state_tmp="$OC_PROGRESS_STATE.tmp.$$"
      printf '%s\n' "$dest" > "$state_tmp" && mv -f "$state_tmp" "$OC_PROGRESS_STATE"
   fi
   direct_curl_fetch "$url" "$dest" "${dest}.hdr" "$ua" "$hfile"
   rc=$?
   [ -n "$hfile" ] && rm -f "$hfile"
   CURL_HTTP_CODE="$DIRECT_HTTP_CODE"
   if [ "$rc" -eq 2 ]; then
      rm -f "$dest" "${dest}.hdr"
      return 2
   fi
   if [ "$rc" -ne 0 ]; then
      CURL_ERROR="$DIRECT_ERROR"
      [ -n "$CURL_ERROR" ] || CURL_ERROR="direct download failed"
      if [ -n "$CURL_HTTP_CODE" ] && [ "$CURL_HTTP_CODE" != "200" ] && [ "$CURL_HTTP_CODE" != "000" ] && ! printf '%s' "$CURL_ERROR" | grep -q "$CURL_HTTP_CODE"; then
         CURL_ERROR="$CURL_ERROR (HTTP $CURL_HTTP_CODE)"
      fi
      rm -f "$dest" "${dest}.hdr"
      return 1
   fi
   CURL_ETAG=$(direct_read_etag "${dest}.hdr")
   rm -f "${dest}.hdr"
   return 0
}

result_rc_ok()
{
   case "$1" in 0|2) return 0 ;; esac
   return 1
}

kill_process_tree()
{
   local pid="$1" stat line rest child
   [ -n "$pid" ] || return 0
   kill -0 "$pid" 2>/dev/null || return 0
   if [ -r "/proc/$pid/task/$pid/children" ]; then
      for child in $(cat "/proc/$pid/task/$pid/children" 2>/dev/null); do
         kill_process_tree "$child"
      done
   else
      for stat in /proc/[0-9]*/stat; do
         [ -r "$stat" ] || continue
         IFS= read -r line < "$stat" || continue
         rest="${line##*) }"
         set -- $rest
         if [ "$2" = "$pid" ]; then
            child="${stat#/proc/}"
            child="${child%/stat}"
            kill_process_tree "$child"
         fi
      done
   fi
   kill -TERM "$pid" 2>/dev/null
   return 0
}

# Race result files hold four lines so both download flows share one parser:
# return code, HTTP status, ETag and error text.
race_commit_result()
{
   local result_file="$1"
   shift
   printf '%s\n' "$@" > "${result_file}.tmp.$$" && mv -f "${result_file}.tmp.$$" "$result_file"
}

race_load_result()
{
   local result_file="$1"
   RACE_RC=""
   RACE_HTTP_CODE=""
   RACE_ETAG=""
   RACE_ERROR=""
   if [ -s "$result_file" ]; then
      RACE_RC=$(sed -n '1p' "$result_file")
      RACE_HTTP_CODE=$(sed -n '2p' "$result_file")
      RACE_ETAG=$(sed -n '3p' "$result_file")
      RACE_ERROR=$(sed -n '4p' "$result_file")
   fi
   if [ -z "$RACE_RC" ]; then
      RACE_RC=1
      RACE_ERROR="Direct download failed"
   fi
}

# Waits for the first usable result; with a validator, candidate files that fail
# validation are rejected so the other path can still win. RACE_FALLBACK_SIDE keeps
# the first rejected 0-result so callers can surface content errors when neither
# transport produced valid content. RACE_WINNER_FILE and RACE_WINNER_DEST identify
# the result file and downloaded candidate selected for the caller.
race_wait_result()
{
   local result1="$1" result2="$2" pid1="$3" pid2="$4" validator="${5:-}" cand1="${6:-}" cand2="${7:-}"
   local rc done1=0 done2=0
   RACE_WINNER=""
   RACE_FALLBACK_SIDE=""
   RACE_WINNER_FILE=""
   RACE_WINNER_DEST=""
   while :; do
      if [ "$done1" = 0 ] && [ -s "$result1" ]; then
         rc=$(sed -n '1p' "$result1")
         if [ "$rc" = "2" ]; then
            RACE_WINNER=1
            break
         elif result_rc_ok "$rc"; then
            if [ -z "$validator" ] || "$validator" "$cand1"; then
               RACE_WINNER=1
               break
            fi
            [ -n "$RACE_FALLBACK_SIDE" ] || RACE_FALLBACK_SIDE=1
            done1=1
         else
            done1=1
         fi
      fi
      if [ "$done2" = 0 ] && [ -s "$result2" ]; then
         rc=$(sed -n '1p' "$result2")
         if [ "$rc" = "2" ]; then
            RACE_WINNER=2
            break
         elif result_rc_ok "$rc"; then
            if [ -z "$validator" ] || "$validator" "$cand2"; then
               RACE_WINNER=2
               break
            fi
            [ -n "$RACE_FALLBACK_SIDE" ] || RACE_FALLBACK_SIDE=2
            done2=1
         else
            done2=1
         fi
      fi
      if [ "$done1" = 1 ] && [ "$done2" = 1 ]; then
         break
      fi
      if ! kill -0 "$pid1" 2>/dev/null && ! kill -0 "$pid2" 2>/dev/null; then
         if { [ "$done1" = 0 ] && [ -s "$result1" ]; } || { [ "$done2" = 0 ] && [ -s "$result2" ]; }; then
            continue
         fi
         break
      fi
      sleep 1
   done
   if [ "$RACE_WINNER" = "1" ]; then
      RACE_WINNER_FILE="$result1"
      RACE_WINNER_DEST="$cand1"
      kill_process_tree "$pid2"
   elif [ "$RACE_WINNER" = "2" ]; then
      RACE_WINNER_FILE="$result2"
      RACE_WINNER_DEST="$cand2"
      kill_process_tree "$pid1"
   elif [ "$RACE_FALLBACK_SIDE" = "1" ]; then
      RACE_WINNER_FILE="$result1"
      RACE_WINNER_DEST="$cand1"
      kill_process_tree "$pid1"
      kill_process_tree "$pid2"
   elif [ "$RACE_FALLBACK_SIDE" = "2" ]; then
      RACE_WINNER_FILE="$result2"
      RACE_WINNER_DEST="$cand2"
      kill_process_tree "$pid1"
      kill_process_tree "$pid2"
   else
      RACE_WINNER_FILE="$result1"
      RACE_WINNER_DEST="$cand1"
      if [ ! -s "$result1" ]; then
         RACE_WINNER_FILE="$result2"
         RACE_WINNER_DEST="$cand2"
      fi
      kill_process_tree "$pid1"
      kill_process_tree "$pid2"
   fi
   wait "$pid1" 2>/dev/null
   wait "$pid2" 2>/dev/null
   return 0
}
