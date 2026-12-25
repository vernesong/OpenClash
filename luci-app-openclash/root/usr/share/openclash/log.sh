#!/bin/sh

START_LOG="/tmp/openclash_start.log"
START_LOG_SOURCE="/tmp/openclash_start.log.source"
LOG_FILE="/tmp/openclash.log"

# The first start-log line of an operation truncates the file, so a viewer reads one
# session and the first line owns the clock. Only operation entries write here: the
# background scripts use LOG_INFO/LOG_WATCHDOG, which touch the runtime log alone.
# Children inherit OC_START_LOG_SESSION, so a nested script leaves the file alone.
# The session records its job identity and source script beside the log so the LuCI
# probe can tell a running or just-finished job's output from an earlier session.
START_LOG_BEGIN()
{
    [ -n "$OC_START_LOG_SESSION" ] && return 0
    case "$0" in
        */usr/share/openclash/*|*/init.d/openclash) ;;
        *)
            # procd runs an init script through "/bin/sh /etc/rc.common <script>", which
            # sources it: the script path is in rc.common's $initscript, not in $0
            case "$initscript" in
                */init.d/openclash) ;;
                *) return 0 ;;
            esac
            ;;
    esac
    OC_START_LOG_SESSION=1
    export OC_START_LOG_SESSION
    : > "$START_LOG"
    local source_id="${OC_JOB_ID:-direct}"
    local source_epoch="${OC_JOB_START:-}"
    local source_name="${OC_JOB_SOURCE:-}"
    [ -n "$source_epoch" ] || source_epoch=$(date +%s)
    if [ -z "$source_name" ]; then
        source_name="${initscript##*/}"
        [ -n "$source_name" ] || source_name="${0##*/}"
    fi
    printf '%s %s %s\n' "$source_id" "$source_epoch" "$source_name" > "$START_LOG_SOURCE"
}

LOG_OUT()
{
    if [ -n "${1}" ]; then
        START_LOG_BEGIN
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Info] ${1}" >> "$START_LOG"
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Info] ${1}" >> "$LOG_FILE"
    fi
}

LOG_TIP()
{
    if [ -n "${1}" ]; then
        START_LOG_BEGIN
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Tip] ${1}" >> "$START_LOG"
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Tip] ${1}" >> "$LOG_FILE"
    fi
}

LOG_WARN()
{
    if [ -n "${1}" ]; then
        START_LOG_BEGIN
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Warning] ${1}" >> "$START_LOG"
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Warning] ${1}" >> "$LOG_FILE"
    fi
}

LOG_ERROR()
{
    if [ -n "${1}" ]; then
        START_LOG_BEGIN
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Error] ${1}" >> "$START_LOG"
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Error] ${1}" >> "$LOG_FILE"
    fi
}

LOG_INFO()
{
    if [ -n "${1}" ]; then
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Info] ${1}" >> "$LOG_FILE"
    fi
}

LOG_WATCHDOG()
{
    if [ -n "${1}" ]; then
        printf '%b\n' "$(date "+%Y-%m-%d %H:%M:%S") [Watchdog] ${1}" >> "$LOG_FILE"
    fi
}
