#!/bin/sh

# Shared proxyless retry stage for downloads that fail through the running proxy.
# Callers check direct_download_available, run their normal fetch, call
# download_proxy_suspend, retry, and always restore with change_dns.

. /usr/share/openclash/openclash_ps.sh
. /usr/share/openclash/log.sh

kill_streaming_unlock()
{
   local streaming_unlock_pid streaming_unlock_pids
   streaming_unlock_pids=$(unify_ps_pids "openclash_streaming_unlock.lua")
   for streaming_unlock_pid in $streaming_unlock_pids; do
      kill -9 "$streaming_unlock_pid" >/dev/null 2>&1
   done >/dev/null 2>&1
}

# procd.sh takes its own service lock when sourced, which breaks outside an init
# script, so the watchdog is signalled through ubus directly.
signal_watchdog()
{
   local signal
   signal=$(kill -l "$1" 2>/dev/null) || return 1
   ubus call service signal "{\"name\":\"openclash-watchdog\",\"signal\":$signal}" >/dev/null 2>&1
}

change_dns()
{
   if pidof clash >/dev/null 2>&1; then
      /etc/init.d/openclash reload "restore" >/dev/null 2>&1
      signal_watchdog CONT
   fi
}

direct_download_available()
{
   local self_proxy="${router_self_proxy:-}"
   if [ -z "$self_proxy" ]; then
      self_proxy=$(uci_get_config "router_self_proxy" 2>/dev/null || echo 1)
   fi
   [ "$self_proxy" = "1" ] && pidof clash >/dev/null 2>&1
}

download_proxy_suspend()
{
   kill_streaming_unlock
   signal_watchdog STOP
   /etc/init.d/openclash reload "revert" >/dev/null 2>&1
   sleep 3
}
