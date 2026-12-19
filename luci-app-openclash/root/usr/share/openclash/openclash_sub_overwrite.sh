#!/bin/sh

# Creates and refreshes dedicated overwrite modules from multiline subscription links.
# Usage:
#   openclash_sub_overwrite.sh sync <config_subscribe_section> <sub_name> <sub_ua> [reuse_url] [reuse_file]
#   openclash_sub_overwrite.sh sync-links <links_file> <fallback_name> <config_path> <sub_ua>
#   openclash_sub_overwrite.sh refresh-module <module_name>
#   openclash_sub_overwrite.sh process <links_file> <out_file> <default_ua> [module_name] [etag_target] [etag_meta]
#   openclash_sub_overwrite.sh save-etag <url> <etag> <file_path>
# Exit code 2 in sync modes means a module file or config_overwrite section changed.

. /usr/share/openclash/log.sh
. /usr/share/openclash/openclash_direct_download.sh
. /usr/share/openclash/openclash_etag.sh

OVERWRITE_DIR="/etc/openclash/overwrite"
CONFIG_DIR="/etc/openclash/config"
RUBY_SCRIPT="/usr/share/openclash/openclash_sub_overwrite.rb"
DEFAULT_UA="auto"

WORK_DIR=""
SYNC_CHANGED=0
UCI_DIRTY=0
GROUP_SEQ=0
PARSED_COUNT=0
PARSED_INVALID=0
FOUND_SID=""
SECTION_CHANGED=0
MODULE_FILE_CHANGED=0
CURL_ERROR=""
CURL_HTTP_CODE=""
CURL_ETAG=""
PROCESS_ETAG=""
PROCESS_ETAG_URL=""
SUB_REUSE_URL=""
SUB_REUSE_FILE=""

# Controller calls are not an operation session: keep log.sh from rotating the
# start log while the dedicated module is fetched from the UI.
if [ -z "$OC_START_LOG_SESSION" ]; then
   START_LOG="/dev/null"
fi

cleanup()
{
   if [ -n "$WORK_DIR" ]; then
      rm -rf "$WORK_DIR"
      WORK_DIR=""
   fi
}

trap cleanup 0
trap 'cleanup; exit 1' HUP INT TERM

sub_log()
{
   local level="$1" msg="$2"
   if [ -n "$OC_START_LOG_SESSION" ]; then
      case "$level" in
         Error) LOG_ERROR "$msg" ;;
         Warning) LOG_WARN "$msg" ;;
         Tip) LOG_TIP "$msg" ;;
         *) LOG_OUT "$msg" ;;
      esac
   else
      printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$level" "$msg" >> "$LOG_FILE"
   fi
}

trim_value()
{
   local value="$1"
   value="${value#"${value%%[![:space:]]*}"}"
   value="${value%"${value##*[![:space:]]}"}"
   TRIMMED="$value"
}

url_host()
{
   printf '%s' "$1" | sed -E 's|^[A-Za-z][A-Za-z0-9+.-]*://||; s|^[^/?#]*@||; s|[/?#].*$||'
}

is_safe_module_name()
{
   local name="$1"
   [ -n "$name" ] || return 1
   [ "${#name}" -le 255 ] || return 1
   case "$name" in
      .*|*/*|*\\*|*'|'*) return 1 ;;
   esac
   [ "$(printf '%s' "$name" | tr -d '\000-\037\177')" = "$name" ] || return 1
   return 0
}

module_name_from_url()
{
   local path seg
   path=$(printf '%s' "$1" | sed -E 's/[?#].*$//; s|/+$||')
   seg="${path##*/}"
   case "$seg" in
      *%*) seg=$(ruby -ruri -e 'print URI::DEFAULT_PARSER.unescape(ARGV[0])' "$seg" 2>/dev/null || printf '%s' "$seg") ;;
   esac
   printf '%s' "$seg"
}

# Subscription addresses can hold multiline or pipe-separated links when conversion is on.
matches_reuse_url()
{
   local want="$1" raw line old_ifs
   [ -n "$SUB_REUSE_URL" ] || return 1
   raw=$(printf '%s' "$SUB_REUSE_URL" | tr '|' '\n')
   old_ifs="$IFS"
   IFS='
'
   for line in $raw; do
      trim_value "$line"
      if [ "$TRIMMED" = "$want" ]; then
         IFS="$old_ifs"
         return 0
      fi
   done
   IFS="$old_ifs"
   return 1
}

# Sets PARSED_URL, PARSED_NAME and PARSED_UA from one subscription overwrite link line.
parse_link()
{
   local raw="$1" line url candidate fragment item key value rest_url lower
   local parsed_name="" parsed_ua="" found=0

   PARSED_URL=""
   PARSED_NAME=""
   PARSED_UA=""
   line=$(printf '%s' "$raw" | tr -d '\r')
   trim_value "$line"
   line="$TRIMMED"
   [ -n "$line" ] || return 1

   url="$line"
   case "$line" in
      *'#'*)
         candidate="${line%%#*}"
         fragment="${line#*#}"
         rest_url="$fragment"
         while [ -n "$rest_url" ]; do
            item="${rest_url%%&*}"
            if [ "$item" = "$rest_url" ]; then
               rest_url=""
            else
               rest_url="${rest_url#*&}"
            fi
            case "$item" in
               *=*) key="${item%%=*}"; value="${item#*=}" ;;
               *) continue ;;
            esac
            case "$key" in
               name)
                  if [ -n "$value" ]; then
                     parsed_name="$value"
                     found=1
                  fi
                  ;;
               ua)
                  if [ -n "$value" ]; then
                     parsed_ua="$value"
                     found=1
                  fi
                  ;;
            esac
         done
         if [ "$found" = "1" ]; then
            url="$candidate"
         fi
         ;;
   esac

   lower=$(printf '%s' "$url" | tr 'A-Z' 'a-z')
   case "$lower" in
      http://*|https://*) ;;
      *) return 1 ;;
   esac
   case "$url" in
      *[[:blank:]]*|*'|'*) return 1 ;;
   esac
   rest_url="${url#*://}"
   [ -n "$rest_url" ] || return 1
   case "$rest_url" in
      /*) return 1 ;;
   esac

   PARSED_URL="$url"
   if [ "$found" = "1" ]; then
      PARSED_NAME="$parsed_name"
      PARSED_UA="$parsed_ua"
   fi
   return 0
}

parse_links_file()
{
   local raw_file="$1" out_file="$2" line trimmed
   PARSED_COUNT=0
   PARSED_INVALID=0
   : > "$out_file"
   while IFS= read -r line || [ -n "$line" ]; do
      trim_value "$line"
      trimmed="$TRIMMED"
      [ -n "$trimmed" ] || continue
      if ! parse_link "$trimmed"; then
         PARSED_INVALID=$((PARSED_INVALID + 1))
         continue
      fi
      printf '%s|%s|%s\n' "$PARSED_URL" "$PARSED_NAME" "$PARSED_UA" >> "$out_file"
      PARSED_COUNT=$((PARSED_COUNT + 1))
   done < "$raw_file"
}

curl_fetch_file()
{
   local url="$1" ua="$2" dest="$3" etag_path="$4" state_tmp etag_header cached_etag cached_url cached_hash file_hash rc
   [ -n "$ua" ] || ua="$DEFAULT_UA"
   CURL_ERROR=""
   CURL_HTTP_CODE=""
   CURL_ETAG=""
   etag_header=""
   if [ -n "$etag_path" ] && [ -e "$etag_path" ]; then
      cached_etag=$(GET_ETAG_BY_PATH "$etag_path" 2>/dev/null)
      cached_url=$(GET_ETAG_URL_BY_PATH "$etag_path" 2>/dev/null)
      cached_hash=$(GET_ETAG_HASH_BY_PATH "$etag_path" 2>/dev/null)
      if [ -n "$cached_etag" ] && [ -n "$cached_hash" ] && { [ -z "$cached_url" ] || [ "$cached_url" = "$url" ]; }; then
         file_hash=$(md5sum "$etag_path" 2>/dev/null)
         file_hash=${file_hash%% *}
         if [ -n "$file_hash" ] && [ "$cached_hash" = "$file_hash" ]; then
            etag_header="If-None-Match: \"$cached_etag\""
         fi
      fi
   fi
   rm -f "$dest" "$dest.hdr" "$dest.err"
   if [ -n "$OC_PROGRESS_STATE" ]; then
      rm -f "$OC_PROGRESS_STATE"
      state_tmp="$OC_PROGRESS_STATE.tmp.$$"
      printf '%s\n' "$dest" > "$state_tmp" && mv -f "$state_tmp" "$OC_PROGRESS_STATE"
   fi
   if [ -n "$etag_header" ]; then
      curl -fsSL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
         -H "User-Agent: $ua" -H "$etag_header" -D "$dest.hdr" -o "$dest" "$url" >/dev/null 2>"$dest.err"
   else
      curl -fsSL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
         -H "User-Agent: $ua" -D "$dest.hdr" -o "$dest" "$url" >/dev/null 2>"$dest.err"
   fi
   rc=$?
   CURL_HTTP_CODE=$(grep -i "^HTTP/" "$dest.hdr" 2>/dev/null | tail -n 1 | awk '{print $2}')
   if [ "$rc" -eq 0 ] && [ "$CURL_HTTP_CODE" = "304" ]; then
      rm -f "$dest" "$dest.hdr" "$dest.err"
      return 2
   fi
   if [ "$rc" -ne 0 ] || [ "$CURL_HTTP_CODE" != "200" ] || [ ! -s "$dest" ]; then
      if [ -s "$dest.err" ]; then
         CURL_ERROR=$(tr '\r\n' '  ' < "$dest.err" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | cut -c 1-200)
      fi
      if [ -z "$CURL_ERROR" ]; then
         if [ -n "$CURL_HTTP_CODE" ]; then
            CURL_ERROR="HTTP status $CURL_HTTP_CODE"
         else
            CURL_ERROR="curl exit code $rc"
         fi
      elif [ -n "$CURL_HTTP_CODE" ] && [ "$CURL_HTTP_CODE" != "200" ] && ! printf '%s' "$CURL_ERROR" | grep -q "$CURL_HTTP_CODE"; then
         CURL_ERROR="$CURL_ERROR (HTTP $CURL_HTTP_CODE)"
      fi
      rm -f "$dest" "$dest.hdr" "$dest.err"
      return 1
   fi
   CURL_ETAG=$(grep -i "^etag:" "$dest.hdr" 2>/dev/null | tail -n 1 | cut -d' ' -f2- | tr -d '\r\n' | sed 's/^"//;s/"$//')
   rm -f "$dest.hdr" "$dest.err"
   return 0
}

# Validates one raced source as a config or INI module without building output.
validate_overwrite_download()
{
   ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 "$RUBY_SCRIPT" check "$1" >/dev/null 2>&1
}

download_file_race()
{
   local url="$1" ua="$2" dest="$3" etag_path="$4"
   local race_dir proxy_dest direct_dest proxy_result direct_result proxy_pid direct_pid winner_rc race_parent
   race_parent="${WORK_DIR:-/tmp}"
   race_dir=$(mktemp -d "$race_parent/openclash-owdl.XXXXXX") || return 1
   proxy_dest="$race_dir/proxy"
   direct_dest="$race_dir/direct"
   proxy_result="$race_dir/proxy.result"
   direct_result="$race_dir/direct.result"

   (
      curl_fetch_file "$url" "$ua" "$proxy_dest" "$etag_path"
      rc=$?
      race_commit_result "$proxy_result" "$rc" "$CURL_HTTP_CODE" "$CURL_ETAG" "$CURL_ERROR"
   ) &
   proxy_pid=$!

   (
      direct_curl_fetch_file "$url" "$ua" "$direct_dest" "$etag_path"
      rc=$?
      race_commit_result "$direct_result" "$rc" "$CURL_HTTP_CODE" "$CURL_ETAG" "$CURL_ERROR"
   ) &
   direct_pid=$!

   race_wait_result "$proxy_result" "$direct_result" "$proxy_pid" "$direct_pid" validate_overwrite_download "$proxy_dest" "$direct_dest"
   race_load_result "$RACE_WINNER_FILE"
   winner_rc="$RACE_RC"
   CURL_HTTP_CODE="$RACE_HTTP_CODE"
   CURL_ETAG="$RACE_ETAG"
   CURL_ERROR="$RACE_ERROR"
   if [ "$winner_rc" = "0" ] && [ -f "$RACE_WINNER_DEST" ]; then
      if ! mv -f "$RACE_WINNER_DEST" "$dest"; then
         winner_rc=1
         CURL_ERROR="Unable to save download file"
      elif [ -n "$OC_PROGRESS_STATE" ]; then
         rm -f "$OC_PROGRESS_STATE"
         printf '%s\n' "$dest" > "$OC_PROGRESS_STATE.tmp.$$" && mv -f "$OC_PROGRESS_STATE.tmp.$$" "$OC_PROGRESS_STATE"
      fi
   elif [ "$winner_rc" = "2" ]; then
      rm -f "$dest"
   else
      winner_rc=1
      rm -f "$dest"
   fi
   rm -rf "$race_dir"
   return "$winner_rc"
}

download_file()
{
   local url="$1" ua="$2" dest="$3" etag_path="$4"
   local candidate rc
   while IFS= read -r candidate; do
      [ -n "$candidate" ] || continue
      if direct_download_available; then
         download_file_race "$url" "$candidate" "$dest" "$etag_path"
         rc=$?
      else
         curl_fetch_file "$url" "$candidate" "$dest" "$etag_path"
         rc=$?
      fi
      if [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ]; then
         return "$rc"
      fi
   done <<EOF
$(ua_candidates "$ua")
EOF
   return 1
}

ensure_work_dir()
{
   if [ -z "$WORK_DIR" ]; then
      WORK_DIR="/tmp/openclash_sub_overwrite.$$"
      rm -rf "$WORK_DIR"
      mkdir -p "$WORK_DIR"
   fi
}

make_blank_module()
{
   printf '#!NAME = %s\n' "$1" > "$2"
}

install_module_file()
{
   local src="$1" target="$2" tmp
   MODULE_FILE_CHANGED=0
   if [ -f "$target" ] && cmp -s "$src" "$target"; then
      return 0
   fi
   mkdir -p "$OVERWRITE_DIR"
   tmp="$OVERWRITE_DIR/.${target##*/}.tmp.$$"
   if cp "$src" "$tmp" && chmod 644 "$tmp" && mv -f "$tmp" "$target"; then
      MODULE_FILE_CHANGED=1
      return 0
   fi
   rm -f "$tmp"
   return 1
}

find_overwrite_section()
{
   local name="$1" sid
   FOUND_SID=""
   for sid in $(uci -q show openclash 2>/dev/null | sed -n 's/^openclash\.\([^.=]*\)=config_overwrite$/\1/p'); do
      if [ "$(uci -q get "openclash.$sid.name" 2>/dev/null)" = "$name" ]; then
         FOUND_SID="$sid"
         return 0
      fi
   done
   return 1
}

ensure_module_section()
{
   local name="$1" config_path="$2" url_lines="$3" sid max_order
   SECTION_CHANGED=0
   if find_overwrite_section "$name"; then
      sid="$FOUND_SID"
      if [ "$(uci -q get "openclash.$sid.type" 2>/dev/null)" != "http" ]; then
         uci -q set "openclash.$sid.type=http"
         SECTION_CHANGED=1
      fi
      if [ -n "$url_lines" ] && [ "$(uci -q get "openclash.$sid.url" 2>/dev/null)" != "$url_lines" ]; then
         uci -q set "openclash.$sid.url=$url_lines"
         SECTION_CHANGED=1
      fi
      if [ "$(uci -q get "openclash.$sid.enable" 2>/dev/null)" != "1" ]; then
         uci -q set "openclash.$sid.enable=1"
         SECTION_CHANGED=1
      fi
      if [ "$(uci -q get "openclash.$sid.dedicated" 2>/dev/null)" != "1" ]; then
         uci -q set "openclash.$sid.dedicated=1"
         SECTION_CHANGED=1
      fi
   else
      sid=$(uci -q add openclash config_overwrite)
      [ -n "$sid" ] || return 1
      uci -q set "openclash.$sid.name=$name"
      uci -q set "openclash.$sid.type=http"
      [ -n "$url_lines" ] && uci -q set "openclash.$sid.url=$url_lines"
      uci -q set "openclash.$sid.enable=1"
      uci -q set "openclash.$sid.dedicated=1"
      uci -q add_list "openclash.$sid.config=$config_path"
      max_order=$(uci -q show openclash 2>/dev/null | awk -F"'" '$1 ~ /^openclash\.[^.]+\.order=$/ { if ($2 + 0 > m) m = $2 + 0 } END { if (m == "") m = 0; print m }')
      uci -q set "openclash.$sid.order=$((max_order + 1))"
      SECTION_CHANGED=1
   fi
   if [ "$SECTION_CHANGED" = "1" ]; then
      UCI_DIRTY=1
   fi
   return 0
}

sync_group()
{
   local group_name="$1" links_file="$2" config_path="$3" sub_ua="$4"
   local group_dir="$WORK_DIR/group_$GROUP_SEQ"
   local sources="$group_dir/sources" block="$group_dir/block" final="$group_dir/final"
   local process_type="$group_dir/process_type"
   local url ua explicit_name effective_ua dest source_list rc ok_count link_count content_type blank
   local link_total etag_target fetched_etag etag_url etag_not_modified group_url_lines link_line fragment dl_rc

   rm -rf "$group_dir"
   mkdir -p "$group_dir"
   : > "$sources"
   : > "$block"
   : > "$process_type"
   ok_count=0
   link_count=0
   blank=0
   etag_not_modified=0
   fetched_etag=""
   etag_url=""
   group_url_lines=""
   link_total=$(awk 'NF { n++ } END { print n + 0 }' "$links_file")
   etag_target=""
   [ "$link_total" = "1" ] && etag_target="$OVERWRITE_DIR/$group_name"

   sub_log "Info" "Start Downloading Subscription Overwrite Module【$group_name】..."

   while IFS='|' read -r url ua explicit_name; do
      [ -n "$url" ] || continue
      link_count=$((link_count + 1))
      link_line="$url"
      fragment=""
      if [ -n "$explicit_name" ]; then
         fragment="name=$explicit_name"
      fi
      if [ -n "$ua" ]; then
         if [ -n "$fragment" ]; then
            fragment="$fragment&ua=$ua"
         else
            fragment="ua=$ua"
         fi
      fi
      [ -n "$fragment" ] && link_line="$url#$fragment"
      if [ -z "$group_url_lines" ]; then
         group_url_lines="$link_line"
      else
         group_url_lines="$group_url_lines
$link_line"
      fi
      effective_ua="$ua"
      [ -n "$effective_ua" ] || effective_ua="$sub_ua"
      [ -n "$effective_ua" ] || effective_ua="$DEFAULT_UA"
      dest="$group_dir/src_$link_count"
      sub_log "Tip" "Subscription Overwrite Module【$group_name】Downloading User-Agent【$effective_ua】..."
      CURL_ERROR=""
      CURL_HTTP_CODE=""
      CURL_ETAG=""
      if [ -n "$SUB_REUSE_FILE" ] && [ -f "$SUB_REUSE_FILE" ] && [ -s "$SUB_REUSE_FILE" ] && matches_reuse_url "$url" && cp "$SUB_REUSE_FILE" "$dest" 2>/dev/null; then
         dl_rc=0
      else
         download_file "$url" "$effective_ua" "$dest" "$etag_target"
         dl_rc=$?
      fi
      if [ "$dl_rc" -eq 0 ]; then
         printf '%s\n' "$dest" >> "$sources"
         ok_count=$((ok_count + 1))
         if [ -n "$etag_target" ]; then
            fetched_etag="$CURL_ETAG"
            etag_url="$url"
         fi
      elif [ "$dl_rc" -eq 2 ]; then
         etag_not_modified=1
         break
      else
         sub_log "Error" "【$group_name - $(url_host "$url") - $CURL_ERROR】Subscription Overwrite Config Download Failed..."
      fi
   done < "$links_file"

   if [ "$etag_not_modified" = "1" ]; then
      if ! ensure_module_section "$group_name" "$config_path" "$group_url_lines"; then
         sub_log "Error" "【$group_name】Subscription Overwrite Module Save Failed..."
         return 0
      fi
      if [ "$SECTION_CHANGED" = "1" ]; then
         SYNC_CHANGED=1
         sub_log "Info" "【$group_name】Subscription Overwrite Module Updated..."
      else
         sub_log "Info" "【$group_name】Subscription Overwrite Module No Change, Stop Updating..."
      fi
      return 0
   fi

   rc=1
   content_type=""
   if [ "$ok_count" -gt 0 ]; then
      source_list=$(cat "$sources")
      ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 "$RUBY_SCRIPT" process "$block" $source_list > "$process_type" 2>/dev/null
      rc=$?
      content_type=$(cat "$process_type" 2>/dev/null)
   fi

   if [ "$rc" -eq 0 ] && { [ "$content_type" = "module" ] || [ "$content_type" = "converted" ]; }; then
      cp "$block" "$final"
      if [ ! -s "$final" ]; then
         make_blank_module "$group_name" "$final"
         blank=1
      fi
   elif [ "$rc" -eq 0 ] && [ "$content_type" = "config" ]; then
      if [ -s "$block" ]; then
         printf '#!NAME = %s\n' "$group_name" > "$final"
         cat "$block" >> "$final"
      else
         sub_log "Warning" "【$group_name】No DNS Or Hosts In Subscription Overwrite Config..."
         make_blank_module "$group_name" "$final"
         blank=1
      fi
   else
      if [ "$rc" -eq 3 ]; then
         sub_log "Warning" "【$group_name】No DNS Or Hosts In Subscription Overwrite Config..."
      elif [ "$ok_count" -gt 0 ]; then
         if [ "$rc" -eq 4 ] || [ "$rc" -eq 5 ]; then
            sub_log "Error" "【$group_name】Subscription Overwrite Module Content Invalid..."
         else
            sub_log "Error" "【$group_name】Subscription Overwrite Config Parse Failed..."
         fi
      fi
      make_blank_module "$group_name" "$final"
      blank=1
   fi

   if [ "$blank" = "1" ]; then
      sub_log "Warning" "【$group_name】Subscription Overwrite Config Unavailable, Creating Blank Module..."
   fi
   if ! install_module_file "$final" "$OVERWRITE_DIR/$group_name"; then
      sub_log "Error" "【$group_name】Subscription Overwrite Module Save Failed..."
      return 0
   fi
   if [ -n "$etag_target" ] && [ -n "$fetched_etag" ] && [ -n "$etag_url" ]; then
      SAVE_ETAG_TO_CACHE "$etag_url" "$fetched_etag" "$etag_target"
   fi
   if [ "$MODULE_FILE_CHANGED" = "1" ]; then
      SYNC_CHANGED=1
   fi
   if ! ensure_module_section "$group_name" "$config_path" "$group_url_lines"; then
      sub_log "Error" "【$group_name】Subscription Overwrite Module Save Failed..."
      return 0
   fi
   if [ "$SECTION_CHANGED" = "1" ]; then
      SYNC_CHANGED=1
   fi
   if [ "$MODULE_FILE_CHANGED" = "1" ] || [ "$SECTION_CHANGED" = "1" ]; then
      sub_log "Info" "【$group_name】Subscription Overwrite Module Updated..."
   else
      sub_log "Info" "【$group_name】Subscription Overwrite Module No Change, Stop Updating..."
   fi
}

sync_links()
{
   local links_file="$1" fallback_name="$2" config_path="$3" sub_ua="$4"
   local parsed url name ua explicit_name effective_fallback group_map group_file group_idx

   ensure_work_dir
   parsed="$WORK_DIR/parsed_links"
   parse_links_file "$links_file" "$parsed"
   if [ "$PARSED_INVALID" -gt 0 ]; then
      sub_log "Warning" "【$PARSED_INVALID】Subscription Overwrite URL Invalid, Skipped..."
   fi
   [ "$PARSED_COUNT" -gt 0 ] || return 0

   effective_fallback="$fallback_name"
   if [ -z "$effective_fallback" ]; then
      while IFS='|' read -r url name ua; do
         if [ -n "$url" ]; then
            effective_fallback=$(module_name_from_url "$url")
            break
         fi
      done < "$parsed"
   fi

   group_map="$WORK_DIR/group_map"
   : > "$group_map"
   while IFS='|' read -r url name ua; do
      [ -n "$url" ] || continue
      explicit_name="$name"
      if [ -z "$name" ]; then
         name="$effective_fallback"
         [ -n "$name" ] || name=$(module_name_from_url "$url")
      fi
      if ! is_safe_module_name "$name"; then
         sub_log "Warning" "【$name】Subscription Overwrite Module Name Invalid..."
         continue
      fi
      group_idx=$(awk -F'|' -v n="$name" '$2 == n { print $1; exit }' "$group_map")
      if [ -z "$group_idx" ]; then
         GROUP_SEQ=$((GROUP_SEQ + 1))
         group_idx="$GROUP_SEQ"
         printf '%s|%s\n' "$group_idx" "$name" >> "$group_map"
         : > "$WORK_DIR/group_links_$group_idx"
      fi
      group_file="$WORK_DIR/group_links_$group_idx"
      printf '%s|%s|%s\n' "$url" "$ua" "$explicit_name" >> "$group_file"
   done < "$parsed"

   while IFS='|' read -r group_idx name; do
      [ -n "$group_idx" ] || continue
      sync_group "$name" "$WORK_DIR/group_links_$group_idx" "$config_path" "$sub_ua"
   done < "$group_map"
}

commit_sync()
{
   if [ "$UCI_DIRTY" = "1" ]; then
      if ! uci -q commit openclash; then
         sub_log "Error" "【openclash】Subscription Overwrite Module Save Failed..."
         return 1
      fi
   fi
   return 0
}

# Downloads and classifies links for the add-module dialog. Prints "config", "module"
# or "converted" on stdout; exit codes: 2 no valid links, 3 download failed, 4 invalid content, 5 unsupported mix, 6 not modified.
process_links()
{
   local links_file="$1" out_file="$2" default_ua="$3" module_name="$4" etag_target="$5" etag_meta_file="$6"
   local parsed sources url name ua effective_ua dest source_list rc link_idx=0 content_type label start_label
   local header_file dl_rc dl_etag

   PROCESS_ETAG=""
   PROCESS_ETAG_URL=""
   ensure_work_dir
   parsed="$WORK_DIR/parsed_links"
   sources="$WORK_DIR/process_sources"
   header_file="$WORK_DIR/process_header"
   parse_links_file "$links_file" "$parsed"
   if [ "$PARSED_INVALID" -gt 0 ]; then
      sub_log "Warning" "【$PARSED_INVALID】Subscription Overwrite URL Invalid, Skipped..."
   fi
   [ "$PARSED_COUNT" -gt 0 ] || return 2

   start_label="$module_name"
   if [ -z "$start_label" ]; then
      IFS='|' read -r _ _ start_label < "$parsed"
   fi
   [ -n "$start_label" ] || start_label="module"
   sub_log "Info" "Start Downloading Subscription Overwrite Module【$start_label】..."

   : > "$sources"
   while IFS='|' read -r url name ua; do
      [ -n "$url" ] || continue
      link_idx=$((link_idx + 1))
      effective_ua="$ua"
      [ -n "$effective_ua" ] || effective_ua="$default_ua"
      [ -n "$effective_ua" ] || effective_ua="$DEFAULT_UA"
      dest="$WORK_DIR/process_src_$link_idx"
      sub_log "Tip" "Subscription Overwrite Module【$start_label】Downloading User-Agent【$effective_ua】..."
      dl_etag=""
      [ "$PARSED_COUNT" = "1" ] && dl_etag="$etag_target"
      download_file "$url" "$effective_ua" "$dest" "$dl_etag"
      dl_rc=$?
      if [ "$dl_rc" -eq 2 ]; then
         return 6
      fi
      if [ "$dl_rc" -ne 0 ]; then
         label="$name"
         [ -n "$label" ] || label="$module_name"
         [ -n "$label" ] || label="module"
         sub_log "Error" "【$label - $(url_host "$url") - $CURL_ERROR】Subscription Overwrite Config Download Failed..."
         return 3
      fi
      if [ -n "$dl_etag" ]; then
         PROCESS_ETAG="$CURL_ETAG"
         PROCESS_ETAG_URL="$url"
         if [ -n "$CURL_ETAG" ] && [ -n "$etag_meta_file" ]; then
            printf '%s\n%s\n' "$url" "$CURL_ETAG" > "$etag_meta_file"
         fi
      fi
      printf '%s\n' "$dest" >> "$sources"
   done < "$parsed"

   source_list=$(cat "$sources")
   ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 "$RUBY_SCRIPT" process "$out_file" $source_list > "$WORK_DIR/process_type" 2>/dev/null
   rc=$?
   if [ "$rc" -ne 0 ]; then
      label="$module_name"
      [ -n "$label" ] || label="module"
      case "$rc" in
         3)
            sub_log "Warning" "【$label】No DNS Or Hosts In Subscription Overwrite Config..."
            return 4
            ;;
         4|5)
            sub_log "Error" "【$label】Subscription Overwrite Module Content Invalid..."
            return "$rc"
            ;;
         *)
            sub_log "Error" "【$label】Subscription Overwrite Config Parse Failed..."
            return "$rc"
            ;;
      esac
   fi
   content_type=$(cat "$WORK_DIR/process_type" 2>/dev/null)
   if [ "$content_type" = "config" ] && [ -n "$module_name" ]; then
      printf '#!NAME = %s\n' "$module_name" > "$header_file"
      if [ -s "$out_file" ]; then
         cat "$out_file" >> "$header_file"
      fi
      mv -f "$header_file" "$out_file"
   fi
   printf '%s\n' "$content_type"
   return 0
}

sync_from_section()
{
   local section="$1" sub_name="$2" sub_ua="$3" reuse_url="${4:-}" reuse_file="${5:-}"
   local raw raw_file config_path sub_address
   SUB_REUSE_URL=""
   SUB_REUSE_FILE=""
   [ -n "$section" ] || return 0
   [ "$(uci -q get "openclash.$section.ad_option" 2>/dev/null)" = "0" ] && return 0
   if [ -z "$sub_name" ]; then
      sub_address=$(uci -q get "openclash.$section.address" 2>/dev/null)
      [ -n "$sub_address" ] && sub_name=$(module_name_from_url "$sub_address")
   fi
   [ -n "$sub_name" ] || return 0
   raw=$(uci -q get "openclash.$section.sub_overwrite_url" 2>/dev/null)
   [ -n "$raw" ] || return 0
   ensure_work_dir
   raw_file="$WORK_DIR/links"
   printf '%s\n' "$raw" > "$raw_file"
   case "$sub_name" in
      *.yaml|*.yml) config_path="$CONFIG_DIR/$sub_name" ;;
      *) config_path="$CONFIG_DIR/$sub_name.yaml" ;;
   esac
   if [ -n "$reuse_url" ] && [ -n "$reuse_file" ] && [ -f "$reuse_file" ] && [ -s "$reuse_file" ]; then
      SUB_REUSE_URL="$reuse_url"
      SUB_REUSE_FILE="$reuse_file"
   fi
   router_self_proxy=$(uci_get_config "router_self_proxy" 2>/dev/null || echo 1)
   sync_links "$raw_file" "$sub_name" "$config_path" "$sub_ua"
   commit_sync
}

refresh_module()
{
   local module_name="$1" section_ua raw links_file out_file process_type_file rc process_type
   [ -n "$module_name" ] || return 1
   is_safe_module_name "$module_name" || return 1
   find_overwrite_section "$module_name" || return 1
   raw=$(uci -q get "openclash.$FOUND_SID.url" 2>/dev/null)
   [ -n "$raw" ] || return 0
   section_ua=$(uci -q get "openclash.$FOUND_SID.ua" 2>/dev/null)
   ensure_work_dir
   links_file="$WORK_DIR/refresh_links"
   out_file="$WORK_DIR/refresh_out"
   process_type_file="$WORK_DIR/refresh_type"
   printf '%s\n' "$raw" > "$links_file"
   process_links "$links_file" "$out_file" "$section_ua" "$module_name" "$OVERWRITE_DIR/$module_name" > "$process_type_file" 2>/dev/null
   rc=$?
   process_type=$(cat "$process_type_file" 2>/dev/null)
   if [ "$rc" -eq 6 ]; then
      sub_log "Info" "【$module_name】Subscription Overwrite Module No Change, Stop Updating..."
      return 0
   fi
   if [ "$rc" -ne 0 ]; then
      if [ "$rc" -eq 2 ]; then
         sub_log "Error" "【$module_name】Subscription Overwrite Module Content Invalid..."
      fi
      return 1
   fi
   if ! install_module_file "$out_file" "$OVERWRITE_DIR/$module_name"; then
      sub_log "Error" "【$module_name】Subscription Overwrite Module Save Failed..."
      return 1
   fi
   if [ -n "$PROCESS_ETAG" ] && [ -n "$PROCESS_ETAG_URL" ]; then
      SAVE_ETAG_TO_CACHE "$PROCESS_ETAG_URL" "$PROCESS_ETAG" "$OVERWRITE_DIR/$module_name"
   fi
   if [ "$MODULE_FILE_CHANGED" = "1" ]; then
      sub_log "Info" "【$module_name】Subscription Overwrite Module Updated..."
   else
      sub_log "Info" "【$module_name】Subscription Overwrite Module No Change, Stop Updating..."
   fi
   return 0
}

case "$1" in
   sync)
      sync_from_section "$2" "$3" "$4" "$5" "$6"
      [ "$SYNC_CHANGED" = "1" ] && exit 2
      exit 0
      ;;
   sync-links)
      [ -n "$2" ] && [ -n "$3" ] && [ -n "$4" ] || exit 0
      ensure_work_dir
      router_self_proxy=$(uci_get_config "router_self_proxy" 2>/dev/null || echo 1)
      sync_links "$2" "$3" "$4" "$5"
      commit_sync
      [ "$SYNC_CHANGED" = "1" ] && exit 2
      exit 0
      ;;
   refresh-module)
      refresh_module "$2"
      exit $?
      ;;
   save-etag)
      [ -n "$2" ] && [ -n "$3" ] && [ -n "$4" ] || exit 0
      SAVE_ETAG_TO_CACHE "$2" "$3" "$4"
      exit $?
      ;;
   process)
      [ -n "$2" ] && [ -n "$3" ] || exit 1
      ensure_work_dir
      router_self_proxy=$(uci_get_config "router_self_proxy" 2>/dev/null || echo 1)
      process_links "$2" "$3" "$4" "$5" "$6" "$7"
      exit $?
      ;;
   *)
      exit 1
      ;;
esac
