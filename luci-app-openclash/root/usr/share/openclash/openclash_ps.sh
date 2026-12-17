#!/bin/sh
. $IPKG_INSTROOT/usr/share/openclash/uci.sh

JOB_REGISTRY_DIR="/tmp/openclash_jobs.d"

replace_openclash_file() {
   local source="$2" target="$3" staged
   [ ! -d "$target" ] || return 1
   staged=$(mktemp "${target%/*}/.openclash-file.XXXXXX") || return 1
   if [ "$1" = cp ]; then
      cp -p "$source" "$staged"
   else
      mv -f "$source" "$staged"
   fi && mv -f "$staged" "$target" && return 0
   rm -f "$staged"
   return 1
}

unify_ps_status() {
   if [ "$(ps --version 2>&1 |grep -c procps-ng)" -eq 1 ]; then
      echo "$(ps -efw |grep -v grep |grep -c "$1")"
   else
      echo "$(ps -w |grep -v grep |grep -c "$1")"
   fi
}

unify_ps_pids() {
   if [ "$(ps --version 2>&1 |grep -c procps-ng)" -eq 1 ]; then
      echo "$(ps -efw |grep "$1" |grep -v grep |awk '{print $2}' 2>/dev/null)"
   else
      echo "$(ps -w |grep "$1" |grep -v grep |awk '{print $1}' 2>/dev/null)"
   fi
}

unify_ps_prevent() {
   if [ "$(ps --version 2>&1 |grep -c procps-ng)" -eq 1 ]; then
      echo "$(ps -efw |grep -v grep |grep -c "/etc/init.d/openclash")"
   else
      echo "$(ps -w |grep -v grep |grep -c "/etc/init.d/openclash")"
   fi
}

unify_ps_cfgname() {
   if [ "$(ps --version 2>&1 |grep -c procps-ng)" -eq 1 ]; then
      echo "$(ps -efw |grep /etc/openclash/clash 2>/dev/null |grep -v grep |awk -F '-f ' '{print $2}' 2>/dev/null)"
   else
      echo "$(ps -w |grep /etc/openclash/clash 2>/dev/null |grep -v grep |awk -F '-f ' '{print $2}' 2>/dev/null)"
   fi
}

# job_registry_prune drops entries whose process is gone or whose PID was reused.
# /proc/<pid>/stat field 22 is the process start time; kill -0 is the fallback for
# environments without procfs.
job_registry_prune() {
   local entry file_pid entry_pid start current
   [ -d "$JOB_REGISTRY_DIR" ] || return 0
   for entry in "$JOB_REGISTRY_DIR"/*; do
      [ -f "$entry" ] || { rm -rf "$entry"; continue; }
      file_pid=${entry##*/}
      case "$file_pid" in
         ''|*[!0-9]*) rm -f "$entry"; continue ;;
      esac
      if [ ! -d "/proc/$file_pid" ] && ! kill -0 "$file_pid" 2>/dev/null; then
         rm -f "$entry"
         continue
      fi
      read -r entry_pid start < "$entry" 2>/dev/null
      [ -z "$entry_pid" ] || [ "$entry_pid" = "$file_pid" ] || { rm -f "$entry"; continue; }
      [ -n "$start" ] && [ "$start" != "0" ] || continue
      current=$(awk '{print $22}' "/proc/$file_pid/stat" 2>/dev/null)
      [ -n "$current" ] && [ "$start" != "$current" ] && rm -f "$entry"
   done
}

openclash_install_apk() (
	file=$1
	case "$file" in /*) ;; *) file="$PWD/$file" ;; esac
	force=$2
	cache=$(mktemp -d /tmp/.openclash-apk.XXXXXX) || exit 1
	trap 'rm -rf "$cache"' EXIT
	trap 'exit 1' HUP INT TERM
	cd "$cache" || exit 1
	# apk continues unpacking on a pre-upgrade error. Check the candidate's backup before entering the transaction.
	apk verify --no-network --allow-untrusted "$file" || exit 1
	if apk info --no-network --exists luci-app-openclash >/dev/null 2>&1 || [ -f /etc/config/openclash ] || [ -d /etc/openclash ]; then
		apk adbdump --format json "$file" >"$cache/package.json" || exit 1
		[ "$(jsonfilter -i "$cache/package.json" -e '@.info.name')" = luci-app-openclash ] || exit 1
		if jsonfilter -i "$cache/package.json" -e '@.scripts["pre-upgrade"]' >"$cache/pre-upgrade"; then
			if grep -Eq '^[[:space:]]*# openclash-package-preflight-v1$' "$cache/pre-upgrade"; then
				sh "$cache/pre-upgrade" openclash-preflight check "$cache/backup" || exit 1
			fi
		else
			scripts=$(jsonfilter -i "$cache/package.json" -e '@.scripts') || exit 1
			case "$scripts" in *'"pre-upgrade":'*) exit 1 ;; esac
		fi
	fi
	if [ "$force" != 1 ]; then
		apk add -q --force-overwrite --clean-protected --allow-untrusted "$file"
		exit $?
	fi
	key=$(apk adbdump "$file" | awk '
		/^  name: / {name=$2}
		/^  version: / {version=$2}
		/^  hashes: / {
			if (name=="luci-app-openclash" && version ~ /^[0-9][A-Za-z0-9._+-]*$/ && $2 ~ /^[0-9a-f]+$/ && length($2)>=8)
				print name "-" version "." substr($2,1,8) ".apk"
			exit
		}')
	[ -n "$key" ] && ln -s "$file" "$cache/$key" || exit 1
	apk --cache-dir "$cache" --repositories-file /dev/null --no-network --allow-untrusted fix --reinstall --force-overwrite --clean-protected luci-app-openclash >"$cache/result" 2>&1
	status=$?
	cat "$cache/result"
	if grep -Fq '[APK unavailable, skipped]' "$cache/result"; then
		apk add -q --force-overwrite --clean-protected --allow-untrusted "$file"
	else
		exit "$status"
	fi
)

openclash_package_restore_pending() {
   [ -d /tmp/openclash-package-backup ] || [ -f /tmp/openclash.bak ] || [ -f /etc/uci-defaults/luci-openclash ]
}

job_registry_empty() {
   local entry
   [ -d "$JOB_REGISTRY_DIR" ] || return 0
   for entry in "$JOB_REGISTRY_DIR"/*; do
      [ -e "$entry" ] && return 1
   done
   return 0
}

job_registry_lock() {
   mkdir -p /tmp/lock
   exec 999>"/tmp/lock/openclash_jobs.lock"
   flock -x 999
}

job_registry_unlock() {
   flock -u 999 2>/dev/null
}

# job_arm installs the exit and signal traps. Registration happens before this so a
# signal during the short register step only leaves a PID file for the next prune.
job_arm() {
   JOB_ACTIVE=1
   JOB_DONE=0
   JOB_RESTART=0
   JOB_SUPPRESS=0
   JOB_LOCK_HELD=0
   trap 'job_exit' EXIT
   trap 'job_finish; exit 1' HUP INT TERM
}

job_exit() {
   local status=$?
   job_finish
   exit "$status"
}

# job_lock takes the per-script work lock after the job is registered.
# usage: job_lock <lock-file> [-n]
# The registry keeps its own short-lived lock because a job must be registered
# before it waits here; using one lock for both would hide queued jobs from the
# restart decision again. The lock file is left in place on release so a waiter
# never ends up locking a stale inode. Blocking mode polls with non-blocking
# flock because a kernel wait is not interrupted promptly by BusyBox ash, so a
# TERM waiting on the lock could not run the job trap.
job_lock() {
   local lock_file="$1"
   local lock_flag="$2"
   [ -z "$lock_flag" ] && lock_flag="-x"
   mkdir -p /tmp/lock
   exec 877>"$lock_file" 2>/dev/null
   if [ "$lock_flag" = "-n" ]; then
      flock -n 877 2>/dev/null || return 1
   else
      while ! flock -n 877 2>/dev/null; do
         sleep 1
      done
   fi
   JOB_LOCK_HELD=1
}

job_unlock() {
   [ "${JOB_LOCK_HELD:-0}" = 1 ] || return 0
   flock -u 877 2>/dev/null
   JOB_LOCK_HELD=0
}

# job_finish releases the work lock, removes this PID from the registry, prunes dead
# entries, and starts one restart only when no live job remains and the restart flag
# is set. stop_service removes the registry; a job finishing after that must not
# recreate it or restart the service the user just stopped. The restart child closes
# the registry/work lock fds so a long restart cannot keep the registry locked through
# an inherited descriptor.
job_finish() {
   local registry_exists=0
   [ "${JOB_ACTIVE:-0}" = 1 ] || return 0
   [ "${JOB_DONE:-0}" = 1 ] && return 0
   JOB_DONE=1
   trap - EXIT HUP INT TERM
   job_unlock
   if [ "${JOB_REGISTERED:-0}" != "1" ]; then
      JOB_ACTIVE=0
      return 0
   fi
   job_registry_lock
   if [ -d "$JOB_REGISTRY_DIR" ]; then
      registry_exists=1
      rm -f "$JOB_REGISTRY_DIR/$$"
      job_registry_prune
      if [ "${JOB_RESTART:-0}" = "1" ]; then
         : > "$JOB_REGISTRY_DIR/.restart"
      fi
   fi
   if [ "$registry_exists" = "1" ] && [ "${JOB_SUPPRESS:-0}" != "1" ] && [ -f "$JOB_REGISTRY_DIR/.restart" ] && job_registry_empty && ! openclash_package_restore_pending && [ "$(unify_ps_prevent)" = "0" ]; then
      ( exec 877>&- 999>&-; /etc/init.d/openclash restart >/dev/null 2>&1 ) &
      rm -rf "$JOB_REGISTRY_DIR"
   fi
   job_registry_unlock
   JOB_REGISTERED=0
   JOB_ACTIVE=0
}

# Every background updater owns one PID file from job_start until job_done. Register
# before job_lock so jobs waiting on a work lock are visible to the restart decision.
# SIGKILL cannot be trapped; the next start or finish prunes the dead PID via /proc.
job_start() {
   local pid_start
   [ "${JOB_ACTIVE:-0}" = 1 ] && return 0
   JOB_REGISTERED=0
   job_registry_lock
   if [ -f "$JOB_REGISTRY_DIR" ]; then
      rm -f "$JOB_REGISTRY_DIR"
   fi
   mkdir -p "$JOB_REGISTRY_DIR"
   job_registry_prune
   pid_start=$(awk '{print $22}' "/proc/$$/stat" 2>/dev/null)
   if echo "$$ ${pid_start:-0}" > "$JOB_REGISTRY_DIR/$$"; then
      JOB_REGISTERED=1
   fi
   job_registry_unlock
   job_arm
}

job_done() {
   JOB_RESTART="${1:-0}"
   JOB_SUPPRESS="${2:-0}"
   job_finish
}
