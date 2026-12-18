#!/bin/sh
. /usr/share/openclash/log.sh
. /usr/share/openclash/openclash_etag.sh

DEFAULT_UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36"

DOWNLOAD_FAILURE_OUTPUT() {
    failure_exit_code="$1"
    failure_http_code="$2"
    failure_output="$3"

    if [ -n "$failure_output" ]; then
        printf '%s' "$failure_output"
    elif [ -n "$failure_http_code" ] && [ "$failure_http_code" != "000" ]; then
        printf 'HTTP status %s' "$failure_http_code"
    elif [ -n "$failure_exit_code" ]; then
        printf 'curl exit code %s' "$failure_exit_code"
    else
        printf 'unknown error'
    fi
}

DOWNLOAD_FILE_CURL() {
    [ -z "$1" ] || [ -z "$2" ] && return 1
    DOWNLOAD_URL=$1
    DOWNLOAD_PATH=$2
    FILE_PATH=$3
    DOWNLOAD_UA=$4
    local age_public_key="$5"
    case "$age_public_key" in
        '' ) ;;
        *[!a-z0-9]*) return 1 ;;
        age1*) ;;
        *) return 1 ;;
    esac
    CUSTOM_HEADERS=$6
    [ -z "$DOWNLOAD_UA" ] && DOWNLOAD_UA="$DEFAULT_UA"
    local download_tag="${DOWNLOAD_ID:-$$}"
    HEADER_TMP="/tmp/openclash_curl_header_${download_tag}"
    DOWNLOAD_TMP="${DOWNLOAD_PATH}.download.${download_tag}"
    DOWNLOAD_NAME="${DOWNLOAD_PATH##*/}"
    [ -n "$DOWNLOAD_NAME" ] || DOWNLOAD_NAME="$DOWNLOAD_PATH"
    CACHED_ETAG=$(GET_ETAG_BY_PATH "$FILE_PATH")
    ETAG_HEADER=""

    if [ "${SKIP_ETAG:-0}" != 1 ] && [ -n "$CACHED_ETAG" ] && [ -e "$FILE_PATH" ]; then
        CACHED_URL=$(GET_ETAG_URL_BY_PATH "$FILE_PATH")
        CACHED_HASH=$(GET_ETAG_HASH_BY_PATH "$FILE_PATH")
        FILE_HASH=$(md5sum "$FILE_PATH" 2>/dev/null)
        FILE_HASH=${FILE_HASH%% *}
        if [ -n "$CACHED_HASH" ] && [ -n "$FILE_HASH" ] && [ "$CACHED_HASH" = "$FILE_HASH" ] \
            && { [ -z "$CACHED_URL" ] || [ "$CACHED_URL" = "$DOWNLOAD_URL" ]; }; then
            ETAG_HEADER="If-None-Match: \"${CACHED_ETAG}\""
        fi
    fi

    rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"

    set --
    if [ -n "$CUSTOM_HEADERS" ]; then
        while IFS= read -r hdr; do
            [ -n "$hdr" ] && set -- "$@" -H "$hdr"
        done <<EOF
$CUSTOM_HEADERS
EOF
    fi

    if [ "$SHOW_DOWNLOAD_PROGRESS" = "1" ] || [ "$SHOW_DOWNLOAD_PROGRESS" = "true" ]; then
        TEMP_LOG="/tmp/curl_log_${download_tag}"

        LOG_OUT "Downloading:【${DOWNLOAD_NAME} - 0%】..."

        (
            if [ -n "$age_public_key" ] && [ -n "$ETAG_HEADER" ]; then
                curl -# -L --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "X-Age-Public-Key: ${age_public_key}" \
                    -H "$ETAG_HEADER" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>"$TEMP_LOG"
            elif [ -n "$age_public_key" ]; then
                curl -# -L --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "X-Age-Public-Key: ${age_public_key}" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>"$TEMP_LOG"
            elif [ -n "$ETAG_HEADER" ]; then
                curl -# -L --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "$ETAG_HEADER" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>"$TEMP_LOG"
            else
                curl -# -L --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>"$TEMP_LOG"
            fi
            echo $? > "${TEMP_LOG}.exit"
        ) &

        CURL_PID=$!
        LAST_PROGRESS=-1

        while kill -0 $CURL_PID 2>/dev/null; do
            if [ -f "$TEMP_LOG" ]; then
                PROGRESS_LINE=$(tr '\r' '\n' < "$TEMP_LOG" | grep '%' | tail -n 1)
                if [ -n "$PROGRESS_LINE" ]; then
                    PROGRESS=$(echo "$PROGRESS_LINE" | grep -oE '[0-9]{1,3}(\.[0-9]+)?' | tail -n 1 | cut -d. -f1)
                fi

                if [ -n "$PROGRESS" ] && [ "$PROGRESS" -ne "$LAST_PROGRESS" ]; then
                    if [ "$PROGRESS" -gt "$LAST_PROGRESS" ]; then
                        LOG_OUT "Downloading:【${DOWNLOAD_NAME} - ${PROGRESS}%】..."
                        LAST_PROGRESS="$PROGRESS"
                    fi
                fi
            fi
            sleep 1
        done

        wait $CURL_PID
        EXIR_CODE=$(cat "${TEMP_LOG}.exit" 2>/dev/null || echo "1")
        HTTP_CODE=$(grep -i "^HTTP" "$HEADER_TMP" 2>/dev/null | tail -1 | cut -d' ' -f2)

        if [ "$EXIR_CODE" -eq 0 ] && [ "$LAST_PROGRESS" -ne 100 ]; then
            LOG_OUT "Downloading:【${DOWNLOAD_NAME} - 100%】..."
        fi

        if [ "$EXIR_CODE" -ne 0 ]; then
            OUTPUT=$(tr '\r' '\n' < "$TEMP_LOG" | grep -a 'curl:' | tail -n 1 | sed 's/.*curl:/curl:/')
        fi

        rm -f "$TEMP_LOG" "${TEMP_LOG}.exit"

        if [ "$EXIR_CODE" -eq 0 ] && [ "$HTTP_CODE" = "304" ] && [ -e "$FILE_PATH" ]; then
            rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
            return 2
        fi

        if [ "$EXIR_CODE" -ne 0 ] || [ "$HTTP_CODE" != "200" ]; then
            OUTPUT=$(DOWNLOAD_FAILURE_OUTPUT "$EXIR_CODE" "$HTTP_CODE" "${OUTPUT:-}")
            LOG_OUT "【${DOWNLOAD_PATH}】Download Failed:【${OUTPUT}】"
            rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
            return 1
        fi
    else
        DOWNLOAD_TRY=0
        MAX_DOWNLOAD_RETRIES=3
        while [ "$DOWNLOAD_TRY" -lt "$MAX_DOWNLOAD_RETRIES" ]; do
            DOWNLOAD_TRY=$((DOWNLOAD_TRY + 1))
            rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
            if [ -n "$age_public_key" ] && [ -n "$ETAG_HEADER" ]; then
                CURL_OUTPUT=$(curl -w "\n%{http_code}" -SsL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "X-Age-Public-Key: ${age_public_key}" \
                    -H "$ETAG_HEADER" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>&1)
            elif [ -n "$age_public_key" ]; then
                CURL_OUTPUT=$(curl -w "\n%{http_code}" -SsL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "X-Age-Public-Key: ${age_public_key}" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>&1)
            elif [ -n "$ETAG_HEADER" ]; then
                CURL_OUTPUT=$(curl -w "\n%{http_code}" -SsL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    -H "$ETAG_HEADER" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>&1)
            else
                CURL_OUTPUT=$(curl -w "\n%{http_code}" -SsL --connect-timeout 30 -m 180 --speed-time 30 --speed-limit 1 --retry 2 \
                    -D "$HEADER_TMP" \
                    -H "User-Agent: ${DOWNLOAD_UA}" \
                    "$@" \
                    "$DOWNLOAD_URL" -o "$DOWNLOAD_TMP" 2>&1)
            fi
            EXIR_CODE=$?
            HTTP_CODE=$(echo "$CURL_OUTPUT" | tail -n1)
            if { [ "$EXIR_CODE" -eq 0 ] && [ "$HTTP_CODE" = "200" ]; } || { [ "$EXIR_CODE" -eq 0 ] && [ "$HTTP_CODE" = "304" ] && [ -e "$FILE_PATH" ]; }; then
                break
            fi
            [ "$DOWNLOAD_TRY" -lt "$MAX_DOWNLOAD_RETRIES" ] && sleep 1
        done

        if [ "$EXIR_CODE" -eq 0 ] && [ "$HTTP_CODE" = "304" ] && [ -e "$FILE_PATH" ]; then
            rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
            return 2
        fi

        if [ "$EXIR_CODE" -ne 0 ] || [ "$HTTP_CODE" != "200" ]; then
            OUTPUT=$(echo "$CURL_OUTPUT" | sed '$d' | grep -a 'curl:' | tail -n 1)
            OUTPUT=$(DOWNLOAD_FAILURE_OUTPUT "$EXIR_CODE" "$HTTP_CODE" "$OUTPUT")
            LOG_OUT "【${DOWNLOAD_PATH}】Download Failed:【${OUTPUT}】"
            rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
            return 1
        fi
    fi

    resolve_checksum_from_url "$DOWNLOAD_URL"

    if ! verify_sha256_checksum "$DOWNLOAD_TMP" "$CHECKSUM_FILENAME" "$CHECKSUM_URL" "$DOWNLOAD_UA"; then
        LOG_OUT "【${DOWNLOAD_PATH}】Checksum Verification Failed"
        rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
        return 1
    fi

    # Direct overwrite jobs can target the same databases as the resource updaters.
    case "${DOWNLOAD_PATH%/*}" in
        /etc/openclash|/tmp/etc/openclash)
            case "$DOWNLOAD_NAME" in
                Country.mmdb|GeoSite.dat|GeoIP.dat|ASN.mmdb|Model.bin|china_ip_route.ipset|china_ip6_route.ipset)
                    if [ ! -s "$DOWNLOAD_TMP" ]; then
                        LOG_OUT "【${DOWNLOAD_PATH}】Download Failed:【Empty resource】"
                        rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
                        return 1
                    fi
                    ;;
            esac
            ;;
    esac
    if ! mv -f "$DOWNLOAD_TMP" "$DOWNLOAD_PATH"; then
        LOG_OUT "【${DOWNLOAD_PATH}】Download Failed:【Unable to save download file】"
        rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"
        return 1
    fi
    NEW_ETAG=$(grep -i "^etag:" "$HEADER_TMP" 2>/dev/null | tail -1 | cut -d' ' -f2- | tr -d '\r\n' | sed 's/^"//;s/"$//')

    if [ -n "$NEW_ETAG" ] && [ "$HTTP_CODE" = "200" ] && [ "${DEFER_ETAG_SAVE:-0}" != "1" ]; then
        SAVE_ETAG_TO_CACHE "$DOWNLOAD_URL" "$NEW_ETAG" "$FILE_PATH"
    fi

    rm -f "$HEADER_TMP" "$DOWNLOAD_TMP"

    return 0
}

# Resource updaters validate the body before saving its ETag against the installed file.
install_downloaded_resource() {
    local changed=0
    [ -s "$1" ] || return 1
    if ! cmp -s "$1" "$2"; then
        replace_openclash_file mv "$1" "$2" || return 1
        changed=1
    fi
    [ -z "$NEW_ETAG" ] || SAVE_ETAG_TO_CACHE "$DOWNLOAD_URL" "$NEW_ETAG" "$2"
    [ "$changed" = 1 ] || return 2
}

CHECKSUM_RAW_PREFIX="https://raw.githubusercontent.com/vernesong/OpenClash"
CHECKSUM_OIX_URL="https://github.com/vernesong/mihomo-oix/releases/download/Pre-Alpha/checksums.txt"

resolve_checksum_from_url() {
    local url="$1"
    local base name path

    CHECKSUM_URL=""
    CHECKSUM_FILENAME=""

    [ -z "$url" ] && return 1

    base="${url%%\?*}"
    base="${base%%#*}"
    name="${base##*/}"
    [ -n "$name" ] || return 1

    case "$name" in
        clash-*.tar.gz|luci-app-openclash_*.ipk|luci-app-openclash-*.apk|mihomo-*.gz) ;;
        *)
            return 1
            ;;
    esac

    case "$base" in
        *"jsdelivr.net/gh/vernesong/OpenClash@"*)
            path="${base#*OpenClash@}"
            [ "${path%/*}" = "$path" ] && return 1
            CHECKSUM_URL="${CHECKSUM_RAW_PREFIX}/${path%/*}/checksums.txt"
            ;;
        *"raw.githubusercontent.com/vernesong/OpenClash/"*)
            path="${base#*OpenClash/}"
            [ "${path%/*}" = "$path" ] && return 1
            CHECKSUM_URL="${CHECKSUM_RAW_PREFIX}/${path%/*}/checksums.txt"
            ;;
        *"mihomo-oix/"*)
            CHECKSUM_URL="$CHECKSUM_OIX_URL"
            ;;
        *)
            return 1
            ;;
    esac

    CHECKSUM_FILENAME="$name"
    return 0
}

verify_sha256_checksum() {
    local file="$1"
    local expected_name="$2"
    local checksum_url="$3"
    local ua="${4:-$DEFAULT_UA}"

    [ -z "$file" ] || [ -z "$checksum_url" ] || [ -z "$expected_name" ] && return 0
    [ -s "$file" ] || return 0

    local expected_hash
    expected_hash=$(curl -sL -m 15 --connect-timeout 5 -H "User-Agent: $ua" "$checksum_url" 2>/dev/null \
        | tr -d '\r' \
        | awk -v n="$expected_name" '{ f = $2; sub(/^\*/, "", f); sub(/^.*\//, "", f); if (f == n) { print tolower($1); exit } }')

    case "$expected_hash" in
        *[!0-9a-fA-F]*) expected_hash="" ;;
    esac

    if [ "${#expected_hash}" -ne 64 ]; then
        LOG_WARN "Checksum file unavailable or entry not found, skip verification for【$expected_name】"
        return 0
    fi

    local actual_hash
    actual_hash=$(sha256sum "$file" 2>/dev/null | awk '{print $1}')
    if [ -z "$actual_hash" ]; then
        LOG_WARN "Unable to compute checksum, skip verification for【$expected_name】"
        return 0
    fi
    if [ "$actual_hash" = "$expected_hash" ]; then
        LOG_OUT "Checksum Verification Successful for【$expected_name】"
        return 0
    fi

    LOG_ERROR "Checksum mismatch for【$expected_name】, expected【$expected_hash】, got【$actual_hash】"
    return 1
}
