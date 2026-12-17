--[[
LuCI - Filesystem tools

Description:
A module offering often needed filesystem manipulation functions

FileId:
$Id$

License:
Copyright 2008 Steven Barth <steven@midlink.org>

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

	http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

]]--

local io    = require "io"
local os    = require "os"
local ltn12 = require "luci.ltn12"
local fs	= require "nixio.fs"
local nutil = require "nixio.util"
local nixio = require "nixio"

local uci = require "luci.model.uci".cursor()
local SYS  = require "luci.sys"
-- The section types used to be written with a hyphen, convert the stored package once.
do
	if SYS.call("grep -q '^config proxy-groups\\|^config proxy-providers' /etc/config/openclash /tmp/.uci/openclash 2>/dev/null") == 0 then
		SYS.call("sed -i 's/^config proxy-groups/config proxy_groups/;s/^config proxy-providers/config proxy_providers/' /etc/config/openclash /tmp/.uci/openclash 2>/dev/null")
	end
end
local HTTP = require "luci.http"
local json = require "luci.jsonc"
local UTIL = require "luci.util"
local i18n = require "luci.i18n"

local type  = type
local string  = string
local tonumber = tonumber
local tostring = tostring
local table = table
local math = math
local pcall = pcall
local ipairs = ipairs
local b64chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

--- LuCI filesystem library.
module "luci.openclash"

--- Browser-like User-Agent for plugin HTTP requests, some endpoints reject curl's default.
user_agent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36"

--- sec-ch-ua client hint of user_agent, the Chrome version has to be bumped together.
user_agent_ch_ua = '"Google Chrome";v="156", "Chromium";v="156", "Not.A/Brand";v="24"'

--- Test for file access permission on given path.
-- @class		function
-- @name		access
-- @param str	String value containing the path
-- @return		Number containing the return code, 0 on sucess or nil on error
-- @return		String containing the error description (if any)
-- @return		Number containing the os specific errno (if any)
access = fs.access

--- Evaluate given shell glob pattern and return a table containing all matching
-- file and directory entries.
-- @class			function
-- @name			glob
-- @param filename	String containing the path of the file to read
-- @return			Table containing file and directory entries or nil if no matches
-- @return			String containing the error description (if no matches)
-- @return			Number containing the os specific errno (if no matches)
function glob(...)
	local iter, code, msg = fs.glob(...)
	if iter then
		return nutil.consume(iter)
	else
		return nil, code, msg
	end
end

--- Checks wheather the given path exists and points to a regular file.
-- @param filename	String containing the path of the file to test
-- @return			Boolean indicating wheather given path points to regular file
function isfile(filename)
	return fs.stat(filename, "type") == "reg"
end

--- Checks wheather the given path exists and points to a directory.
-- @param dirname	String containing the path of the directory to test
-- @return			Boolean indicating wheather given path points to directory
function isdirectory(dirname)
	return fs.stat(dirname, "type") == "dir"
end

--- Read the whole content of the given file into memory.
-- @param filename	String containing the path of the file to read
-- @return			String containing the file contents or nil on error
-- @return			String containing the error message on error
-- Wrapped readfile: if file is age-encrypted, try to decrypt with matching UCI secret first
function readfile(filename)
	local content, err = fs.readfile(filename)
	if not content then return nil, err end
	if content:sub(1, 1024):find("BEGIN AGE ENCRYPTED FILE", 1, true) then
		local keys = get_age_keys(filename)
		if keys and keys.secret and keys.secret ~= "" then
			return age_decrypt(keys.secret, content) or content
		else
			return content
		end
	end
	return content
end

--- Write the contents of given string to given file.
-- @param filename	String containing the path of the file to read
-- @param data		String containing the data to write
-- @return			Boolean containing true on success or nil on error
-- @return			String containing the error message on error
-- Wrapped writefile: if public key exists for filename, encrypt before writing
function writefile(filename, data)
	local keys = get_age_keys(filename)
	if keys and keys.public and keys.public ~= "" then
		return fs.writefile(filename, age_encrypt(keys.public, data) or data)
	end
	return fs.writefile(filename, data)
end

--- Copies a file.
-- @param source	Source file
-- @param dest		Destination
-- @return			Boolean containing true on success or nil on error
copy = fs.datacopy

--- Renames a file.
-- @param source	Source file
-- @param dest		Destination
-- @return			Boolean containing true on success or nil on error
rename = fs.move

--- Get the last modification time of given file path in Unix epoch format.
-- @param path	String containing the path of the file or directory to read
-- @return		Number containing the epoch time or nil on error
-- @return		String containing the error description (if any)
-- @return		Number containing the os specific errno (if any)
function mtime(path)
	return fs.stat(path, "mtime")
end

--- Set the last modification time  of given file path in Unix epoch format.
-- @param path	String containing the path of the file or directory to read
-- @param mtime	Last modification timestamp
-- @param atime Last accessed timestamp
-- @return		0 in case of success nil on error
-- @return		String containing the error description (if any)
-- @return		Number containing the os specific errno (if any)
function utime(path, mtime, atime)
	return fs.utimes(path, atime, mtime)
end

--- Return the last element - usually the filename - from the given path with
-- the directory component stripped.
-- @class		function
-- @name		basename
-- @param path	String containing the path to strip
-- @return		String containing the base name of given path
-- @see			dirname
basename = fs.basename

--- Return the directory component of the given path with the last element
-- stripped of.
-- @class		function
-- @name		dirname
-- @param path	String containing the path to strip
-- @return		String containing the directory component of given path
-- @see			basename
dirname = fs.dirname

--- Return a table containing all entries of the specified directory.
-- @class		function
-- @name		dir
-- @param path	String containing the path of the directory to scan
-- @return		Table containing file and directory entries or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
function dir(...)
	local iter, code, msg = fs.dir(...)
	if iter then
		local t = nutil.consume(iter)
		t[#t+1] = "."
		t[#t+1] = ".."
		return t
	else
		return nil, code, msg
	end
end

--- Entry names of the given directory, sorted case-insensitively and never nil.
--- glob() returns nil for an empty directory, which broke callers that iterated the
--- result with ipairs; hidden entries (leading dot) are skipped like a shell glob.
--- @param path String containing the path of the directory to scan
--- @return Table containing the entry names
function listdir(path)
	local names = {}
	for _, name in ipairs(dir(path) or {}) do
		if name:sub(1, 1) ~= "." then
			names[#names + 1] = name
		end
	end
	table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
	return names
end

--- Create a new directory, recursively on demand.
-- @param path		String with the name or path of the directory to create
-- @param recursive	Create multiple directory levels (optional, default is true)
-- @return			Number with the return code, 0 on sucess or nil on error
-- @return			String containing the error description on error
-- @return			Number containing the os specific errno on error
function mkdir(path, recursive)
	return recursive and fs.mkdirr(path) or fs.mkdir(path)
end

--- Remove the given empty directory.
-- @class		function
-- @name		rmdir
-- @param path	String containing the path of the directory to remove
-- @return		Number with the return code, 0 on sucess or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
rmdir = fs.rmdir

local stat_tr = {
	reg = "regular",
	dir = "directory",
	lnk = "link",
	chr = "character device",
	blk = "block device",
	fifo = "fifo",
	sock = "socket"
}
--- Get information about given file or directory.
-- @class		function
-- @name		stat
-- @param path	String containing the path of the directory to query
-- @return		Table containing file or directory properties or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
function stat(path, key)
	local data, code, msg = fs.stat(path)
	if data then
		data.mode = data.modestr
		data.type = stat_tr[data.type] or "?"
	end
	return key and data and data[key] or data, code, msg
end

--- Set permissions on given file or directory.
-- @class		function
-- @name		chmod
-- @param path	String containing the path of the directory
-- @param perm	String containing the permissions to set ([ugoa][+-][rwx])
-- @return		Number with the return code, 0 on sucess or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
chmod = fs.chmod

--- Create a hard- or symlink from given file (or directory) to specified target
-- file (or directory) path.
-- @class			function
-- @name			link
-- @param path1		String containing the source path to link
-- @param path2		String containing the destination path for the link
-- @param symlink	Boolean indicating wheather to create a symlink (optional)
-- @return			Number with the return code, 0 on sucess or nil on error
-- @return			String containing the error description on error
-- @return			Number containing the os specific errno on error
function link(src, dest, sym)
	return sym and fs.symlink(src, dest) or fs.link(src, dest)
end

--- Remove the given file.
-- @class		function
-- @name		unlink
-- @param path	String containing the path of the file to remove
-- @return		Number with the return code, 0 on sucess or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
unlink = fs.unlink

--- Retrieve target of given symlink.
-- @class		function
-- @name		readlink
-- @param path	String containing the path of the symlink to read
-- @return		String containing the link target or nil on error
-- @return		String containing the error description on error
-- @return		Number containing the os specific errno on error
readlink = fs.readlink

function filename(str)
	if not str then
		return nil
	end
	local idx = str:match(".+()%.%w+$")
	if idx then
		return str:sub(1, idx-1)
	else
		return str
	end
end

--- Every name a directory entry may use is accepted, so configs created by older versions
--- or by the shell stay usable; only path separators, control bytes (they break crontab
--- lines and shell arguments) and hidden names (leading dot, never listed) are rejected.
function is_safe_filename(name)
	if type(name) ~= "string" or name == "" or #name > 255 or name:sub(1, 1) == "." then
		return false
	end
	return name:find("[/%z\1-\31\127]") == nil
end

function filesize(e)
	local t=0
	local a={' KB',' MB',' GB',' TB',' PB'}
	if e < 0 then
		e = -e
	end
	repeat
		e=e/1024
		t=t+1
	until(e<=1024)
	return string.format("%.1f",e)..a[t] or "0.0 KB"
end

function lanip(loopback)
	if loopback then
		return "127.0.0.1"
	end
	local lan_int_name = uci:get("openclash", "@overwrite[0]", "lan_interface_name") or uci:get("openclash", "config", "lan_interface_name") or "0"
	local lan_ip
	if lan_int_name == "0" then
		lan_ip = SYS.exec("uci -q get network.lan.ipaddr 2>/dev/null |awk -F '/' '{print $1}' 2>/dev/null |tr -d '\n'")
	else
		lan_ip = SYS.exec(string.format("ip address show %s 2>/dev/null | grep -w 'inet' 2>/dev/null | grep -Eo 'inet [0-9\.]+' | awk '{print $2}' | head -1 | tr -d '\n'", UTIL.shellquote(lan_int_name)))
	end
	if not lan_ip or lan_ip == "" then
		lan_ip = SYS.exec("ip address show $(uci -q -p /tmp/state get network.lan.ifname || uci -q -p /tmp/state get network.lan.device) | grep -w 'inet'  2>/dev/null | grep -Eo 'inet [0-9\.]+' | awk '{print $2}' | head -1 | tr -d '\n'")
	end
	if not lan_ip or lan_ip == "" then
		lan_ip = SYS.exec("ip addr show 2>/dev/null | grep -w 'inet' | grep 'global' | grep 'brd' | grep -Eo 'inet [0-9\.]+' | awk '{print $2}' | head -n 1 | tr -d '\n'")
	end
	return lan_ip
end

function find_case_insensitive_path(path)
	local dir = dirname(path)
	local base = basename(path)
	local files = dir and fs.dir(dir)
	if not files then
		return nil
	end

	for f in files do
		if f:lower() == base:lower() then
			return dir .. "/" .. f
		end
	end
	return nil
end

function get_resourse_mtime(path)
	local real_path = path
	if not fs.access(path) then
		local found = find_case_insensitive_path(path)
		if found then
			real_path = found
		elseif uci_get_config("config", "small_flash_memory") == "1" then
			local fallback_path = path:gsub("^/etc/openclash/", "/tmp/etc/openclash/")
			local fallback_found = find_case_insensitive_path(fallback_path)
			if fallback_found then
				real_path = fallback_found
			else
				return "File Not Exist"
			end
		else
			return "File Not Exist"
		end
	end
	local file = fs.readlink(real_path) or real_path
	local resourse_etag_version = SYS.exec(string.format("source /usr/share/openclash/openclash_etag.sh && GET_ETAG_TIMESTAMP_BY_PATH %s", UTIL.shellquote(file)))
	if resourse_etag_version and resourse_etag_version ~= "" then
		return resourse_etag_version
	end
	local resourse_version = os.date("%Y-%m-%d %H:%M:%S", mtime(file))
	if resourse_version and resourse_version ~= "" then
		return resourse_version
	end
	return "Unknown"
end

function uci_get_config(section, key)
	local val
	if section == "config" then
		val = uci:get("openclash", "@overwrite[0]", key)
	end
	if val == nil then
		val = uci:get("openclash", section, key)
	end
	return val
end

function oix_with_session_lock(action)
	local lock = nixio.open("/tmp/lock/openclash_oix_google.lock", "a", "600")
	if not lock then return nil end
	local ok, result
	if lock:lock("lock") then ok, result = pcall(action) end
	lock:close()
	return ok and result
end

-- Called with the session lock held. Never stop an unrelated local profile.
function oix_stop_managed()
	local path = uci_get_config("config", "config_path")
	if path == "/etc/openclash/config/oixCloud.yaml" or path == "/etc/openclash/config/oixCloud - smart.yaml" then
		SYS.call("/etc/init.d/openclash stop >/dev/null 2>&1")
	end
	fs.unlink("/etc/openclash/.oix_dns")
	fs.unlink("/tmp/oix_info")
end

-- Background downloads and usage reads must sign for the still-current seat.
function oix_current_config(request)
	return oix_with_session_lock(function()
		uci:load("openclash")
		local seat = uci_get_config("config", "oix_team_member_id") or ""
		if uci_get_config("config", "oix_token") ~= request.token
			or (request.team_member_id and request.team_member_id ~= seat) then
			return {code = "session_changed", error = "Sign-in changed; please retry the subscription update"}
		end
		request.team_member_id = seat
		local reply = oix_cli("managed-config", request)
		if seat ~= "" and reply and reply.code == "team_unavailable" then oix_stop_managed() end
		return reply
	end)
end

--- Runs an account command of the core. The request goes over stdin, which keeps its
-- contents out of the process list; the reply is one JSON object.
-- @param command	Command name
-- @param request	Table with the request fields
-- @return			Decoded reply, or nil when the core gave none
function oix_cli(command, request)
	local core = "/etc/openclash/core/clash_meta"
	if uci_get_config("config", "small_flash_memory") == "1" then
		core = "/tmp/etc/openclash/core/clash_meta"
	end
	if not fs.access(core) then
		return nil
	end
	-- A core without the oix dispatcher treats the subcommand as a config path and
	-- starts a server, so the version has to be checked before anything is run.
	if not string.find(SYS.exec(UTIL.shellquote(core) .. " -v 2>/dev/null") or "", "oix", 1, true) then
		return nil
	end
	local seat = request and request.team_member_id or ""
	if seat ~= "" and (command ~= "managed-config" or type(seat) ~= "string"
		or not seat:match("^[1-9]%d*$") or tonumber(seat) > 2147483647
		or SYS.call(UTIL.shellquote(core) .. " oix team --check >/dev/null 2>&1") ~= 0) then
		return nil
	end
	if request then request.team_member_id = nil end
	local temporary = (SYS.exec("mktemp /tmp/.oix_cli.XXXXXX 2>/dev/null") or ""):match("^(%S+)")
	if not temporary then
		return nil
	end
	request = request or {}
	-- Only an already running local core may supply the fallback route.
	if SYS.call("pidof clash >/dev/null 2>&1") == 0 then
		local port = tonumber(uci_get_config("config", "mixed_port") or "7893")
		if port and port > 0 and port <= 65535 and port == math.floor(port) then
			local credentials = ""
			uci:foreach("openclash", "authentication", function(section)
				if (section.enabled == nil or section.enabled == "1") and section.username and section.username ~= ""
					and section.password and section.password ~= "" then
					credentials = HTTP.urlencode(section.username) .. ":" .. HTTP.urlencode(section.password) .. "@"
					return false
				end
			end)
			request.proxy = "http://" .. credentials .. "127.0.0.1:" .. port
		end
	end
	local payload = json.stringify(request)
	if payload == "[]" then
		payload = "{}"
	end
	local out
	if fs.writefile(temporary, payload) then
		out = SYS.exec(string.format("OIX_TEAM_MEMBER_ID=%s OIX_CLIENT=openclash OIX_DEVICE_KEY_DIR=/etc/openclash CLASH_HOME_DIR=/etc/openclash %s oix %s < %s 2>/dev/null",
			UTIL.shellquote(seat), UTIL.shellquote(core), command, UTIL.shellquote(temporary)))
	end
	fs.remove(temporary)
	local ok, reply = pcall(json.parse, out or "")
	if not ok or type(reply) ~= "table" then
		return nil
	end
	if reply.code == "usage" then
		return nil
	end
	return reply
end

--- Appends one line to the plugin log without going through a shell.
function append_log(line, path)
	local file = io.open(path or "/tmp/openclash.log", "a")
	if file then
		file:write((tostring(line):gsub("%c", " ")), "\n")
		file:close()
	end
end

--- A curl command for the core's controller.
function core_api_command(timing, method, secret, host, port, path, body)
	return string.format("curl -sL %s -H 'Content-Type: application/json' -H %s -X%s %s -d %s", timing,
		UTIL.shellquote("Authorization: Bearer " .. tostring(secret or "")), method,
		UTIL.shellquote("http://" .. tostring(host) .. ":" .. tostring(port) .. path), UTIL.shellquote(body))
end

--- Files rebuilt at the next start, and what an interrupted write of them left behind.
-- Archives store member names with "./", and BusyBox matches the whole name.
local function rebuilt_files(extra)
	local patterns = {}
	for _, name in ipairs({".oix_age_key*", "..oix_age_key*", ".oix_device_id*", "..oix_device_id*",
		"proxy_provider/oixCloud", "proxy_provider/.oixCloud.tmp-*"}) do
		patterns[#patterns + 1] = UTIL.shellquote(name)
		patterns[#patterns + 1] = UTIL.shellquote("./" .. name)
	end
	if extra then
		patterns[#patterns + 1] = UTIL.shellquote(extra)
	end
	return table.concat(patterns, " ")
end

--- Writes an archive of the plugin directory to stdout, without the rebuilt files.
function backup_command(target, extra)
	local root, list = "/etc/openclash/", "/tmp/oc_exclude.txt"
	return string.format("printf '%%s\\n' %s > %s && exec tar -C %s -X %s -cz %s 2>/dev/null",
		rebuilt_files(extra), UTIL.shellquote(list), UTIL.shellquote(root), UTIL.shellquote(list), target)
end

function get_file_path_from_request()
	local file_path = HTTP.formvalue("file")

	if not file_path or file_path == "" then
		local referer = HTTP.getenv("HTTP_REFERER")
		if referer then
			local file_value = referer:match("[?&]file=([^&]*)")
			if file_value and file_value ~= "" then
				file_path = HTTP.urldecode(file_value)
			end
		end
	end

	if file_path == "/" or file_path == "" then
		file_path = nil
	end

	return file_path
end

function restore_backup(archive)
	local root, config_path = "/etc/openclash/", "/etc/config/openclash"
	local quoted = UTIL.shellquote(archive)
	local listfile = "/tmp/oc_restore.list"
	local excludefile = "/tmp/oc_restore.exclude"
	-- list the archive before touching /etc/openclash: a broken upload used to report
	-- success because every tar/mv error was discarded, and members with absolute or
	-- parent-relative paths must not be extracted
	local tarok = SYS.call("tar tzf " .. quoted .. " >" .. listfile .. " 2>/dev/null") == 0
	local has_members = SYS.call("grep -q . " .. listfile) == 0
	local has_config = SYS.call("grep -Fxq './openclash' " .. listfile) == 0
	local unsafe = SYS.call("grep -qE '(^|/)\\.\\./|^/' " .. listfile) == 0
	local restored = false
	if tarok and has_members and has_config and not unsafe then
		SYS.call(string.format("printf '%%s\\n' %s > %s", rebuilt_files(), excludefile))
		if SYS.call(string.format("tar -C %s -X %s -xzf %s >/dev/null 2>&1", UTIL.shellquote(root), excludefile, quoted)) == 0 then
			restored = SYS.call(string.format("mv -f %s %s >/dev/null 2>&1", UTIL.shellquote(root .. "openclash"), UTIL.shellquote(config_path))) == 0
		end
	end
	SYS.call("rm -f " .. listfile .. " " .. excludefile)
	return restored
end

function get_age_keys(file)
	local name = filename(basename(file))
	local pub, sec
	uci:foreach("openclash", "config_age_secret", function(s)
		if s and s.name then
			if s.name == name and (not s.hidden or (s.hidden ~= "true")) then
				if not pub and s.public then pub = s.public end
				if not sec and s.secret then sec = s.secret end
			end
			return false
		end
	end)
	return { public = pub, secret = sec }
end

function age_encrypt(public, content)
	if not public or public == "" or not content then return nil end

	local tmp_in = os.tmpname()
	local tmp_out = os.tmpname()
	local f = io.open(tmp_in, "w")
	if not f then return nil end
	f:write(content)
	f:close()

	local cmd = string.format(
		"/etc/openclash/core/clash_meta age encrypt %s %s %s 2>/dev/null",
		UTIL.shellquote(public), UTIL.shellquote(tmp_in), UTIL.shellquote(tmp_out)
	)
	os.execute(cmd)

	local out = nil
	local f_out = io.open(tmp_out, "r")
	if f_out then
		out = f_out:read("*a") or ""
		f_out:close()
	end

	os.remove(tmp_in)
	os.remove(tmp_out)

	return out
end

function age_decrypt(secret, content)
	if not secret or secret == "" or not content then return nil end

	local tmp_in = os.tmpname()
	local tmp_out = os.tmpname()
	local f = io.open(tmp_in, "w")
	if not f then return nil end
	f:write(content)
	f:close()

	local cmd = string.format(
		"/etc/openclash/core/clash_meta age decrypt %s %s %s 2>/dev/null",
		UTIL.shellquote(secret), UTIL.shellquote(tmp_in), UTIL.shellquote(tmp_out)
	)
	os.execute(cmd)

	local out = nil
	local f_out = io.open(tmp_out, "r")
	if f_out then
		out = f_out:read("*a") or ""
		f_out:close()
	end

	os.remove(tmp_in)
	os.remove(tmp_out)

	return out
end

function decode64(data)
	if not data then return nil end
	data = data:gsub('[%s]', '')
	if #data % 4 ~= 0 then return nil end

	local out = {}
	for i = 1, #data, 4 do
		local c1, c2, c3, c4 = data:byte(i, i+3)
		local i1 = b64chars:find(string.char(c1), 1, true) - 1
		local i2 = b64chars:find(string.char(c2), 1, true) - 1
		local i3 = (c3 == 61) and -1 or (b64chars:find(string.char(c3), 1, true) - 1)
		local i4 = (c4 == 61) and -1 or (b64chars:find(string.char(c4), 1, true) - 1)

		if not i1 or not i2 or (c3 ~= 61 and not i3) or (c4 ~= 61 and not i4) then
			return nil
		end

		local x = i1 * 0x40000 + i2 * 0x1000
		if i3 >= 0 then x = x + i3 * 0x40 end
		if i4 >= 0 then x = x + i4 end

		table.insert(out, string.char(math.floor(x / 0x10000) % 0x100))
		if i3 >= 0 then
			table.insert(out, string.char(math.floor(x / 0x100) % 0x100))
		end
		if i4 >= 0 then
			table.insert(out, string.char(x % 0x100))
		end
	end

	return table.concat(out)
end

function config_refs(old_file_name, new_file_name, cursor)
	if not old_file_name or old_file_name == "" then return end
	local old_name_no_ext = filename(basename(old_file_name))
	local old_file_full = basename(old_file_name)
	local is_rename = new_file_name and new_file_name ~= ""
	local new_name_no_ext, new_file_full

	if is_rename then
		new_name_no_ext = filename(basename(new_file_name))
		new_file_full = basename(new_file_name)
	end

	uci:foreach("openclash", "config_subscribe",
		function(s)
			if s.name == old_name_no_ext then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "name", new_name_no_ext)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	uci:foreach("openclash", "subscribe_info",
		function(s)
			if s.name == old_name_no_ext then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "name", new_name_no_ext)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	uci:foreach("openclash", "proxy_groups",
		function(s)
			if s.config == old_file_full then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "config", new_file_full)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	uci:foreach("openclash", "proxy_providers",
		function(s)
			if s.config == old_file_full then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "config", new_file_full)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	uci:foreach("openclash", "proxies",
		function(s)
			if s.config == old_file_full then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "config", new_file_full)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	uci:foreach("openclash", "config_age_secret",
		function(s)
			if s.name == old_name_no_ext then
				if is_rename and new_name_no_ext ~= new_file_name then
					uci:set("openclash", s[".name"], "name", new_name_no_ext)
				else
					uci:delete("openclash", s[".name"])
				end
			end
		end
	)

	if is_rename then
		-- Traffic history is stored per config name, keep it with the renamed config
		local old_history = "/etc/openclash/history/" .. old_name_no_ext .. ".db"
		local new_history = "/etc/openclash/history/" .. new_name_no_ext .. ".db"
		if isfile(old_history) and not isfile(new_history) then
			fs.rename(old_history, new_history)
		end
	end

	-- Account migration commits its selection, references and subscription together.
	return cursor ~= nil or uci:commit("openclash")
end

-- Stage the references to the managed config on the same cursor as the subscription.
function oix_migrate_config(cursor, old_path, new_path, select_profile)
	local config = cursor:get_all("openclash", "config")
	if not config then return false end
	if (select_profile or config.config_path == old_path)
		and not cursor:set("openclash", "config", "config_path", new_path) then return false end
	if not config_refs(old_path, new_path, cursor) then return false end

	local ok = true
	local _, read_error = cursor:foreach("openclash", "config_overwrite", function(s)
		local paths = s.config
		if type(paths) == "string" then paths = {paths} end
		if type(paths) ~= "table" then return end
		local changed = false
		for i, path in ipairs(paths) do
			if path == old_path then paths[i], changed = new_path, true end
		end
		if changed and not cursor:set_list("openclash", s[".name"], "config", paths) then ok = false end
	end)
	return ok and not read_error
end

--- Effective auto update settings of a config_subscribe section; entries written
-- by older versions inherit the former global options until they are saved once.
-- @param section String config_subscribe section id
-- @param cursor Optional uci cursor, pass the map cursor to see uncommitted values
-- @return Table with the effective schedule
function config_subscribe_schedule(section, cursor)
	cursor = cursor or uci
	local function read(option, default)
		local value = cursor:get("openclash", section, option)
		if value == nil or value == "" then
			value = cursor:get("openclash", "config", option)
		end
		if value == nil or value == "" then
			value = default
		end
		return tostring(value)
	end
	return {
		auto_update = read("auto_update", "0"),
		mode = read("config_auto_update_mode", "0"),
		week = read("config_update_week_time", "0"),
		hour = read("auto_update_time", "0"),
		interval = read("config_update_interval", "60"),
	}
end

--- Returns the appropriate ps command string for the system's ps implementation.
-- Detects procps-ng (ps -efw) vs busybox (ps -w).
-- @return String containing the ps command prefix
function ps_cmd()
	local ps_version = SYS.exec("ps --version 2>&1 |grep -c procps-ng |tr -d '\n'")
	if ps_version == "1" then
		return "ps -efw"
	else
		return "ps -w"
	end
end

--- Returns the package manager type (opkg or apk).
-- @return String "opkg" or "apk"
function pkg_type()
	if fs.access("/usr/bin/apk") then
		return "apk"
	else
		return "opkg"
	end
end

--- Reads the CDN proxy address list from /usr/share/openclash/res/cdn.list,
-- followed by the user-defined addresses stored in uci
-- (openclash.config.github_addr_custom, list or space-separated string).
-- Lines starting with "#" are treated as comments and skipped.
-- @return Table of CDN address strings (deduplicated, file order first)
function cdn_list()
	local list = {}
	local seen = {}
	local raw = fs.readfile("/usr/share/openclash/res/cdn.list")
	if raw then
		for line in raw:gmatch("[^\r\n]+") do
			line = line:gsub("^%s+", ""):gsub("%s+$", "")
			if line ~= "" and line:sub(1, 1) ~= "#" and not seen[line] then
				seen[line] = true
				list[#list + 1] = line
			end
		end
	end
	local custom = uci:get("openclash", "config", "github_addr_custom")
	if type(custom) == "table" then
		custom = table.concat(custom, " ")
	end
	for addr in (custom or ""):gmatch("%S+") do
		if not seen[addr] then
			seen[addr] = true
			list[#list + 1] = addr
		end
	end
	return list
end

--- Read a field of an installed package directly from the package database
-- (/usr/lib/opkg/status or /lib/apk/db/installed), avoiding the opkg/apk
-- binaries and their lock files (/var/lock/opkg.lock, /lib/apk/db/lock).
-- Safe to call repeatedly/concurrently and never blocks on a lock.
-- @param pkg   Package name, e.g. "luci-app-openclash" or "libc"
-- @param field Field name; opkg: "Version"/"Architecture", apk: "V"/"A"
-- @return String field value, or "" when not found
function read_pkg_field(pkg, field)
	local text
	if pkg_type() == "opkg" then
		text = fs.readfile("/usr/lib/opkg/status")
	else
		text = fs.readfile("/lib/apk/db/installed")
	end
	if not text then return "" end
	text = text:gsub("\r\n", "\n")

	local prefix = (pkg_type() == "opkg") and ("Package: " .. pkg .. "\n") or ("P:" .. pkg .. "\n")
	local start = text:find(prefix, 1, true)
	if not start then return "" end
	local block_end = text:find("\n\n", start + #prefix, true) or #text
	local block = text:sub(start + #prefix, block_end - 1)
	local colon = (pkg_type() == "opkg") and ": " or ":"
	local val = block:match("\n" .. field .. colon .. "([^\r\n]+)")
	if not val then
		val = block:match("^" .. field .. colon .. "([^\r\n]+)")
	end
	return val or ""
end

--- Path of the shared version cache (also used by openclash_version.lua)
local VERSION_CACHE_FILE = "/tmp/openclash_version_history.json"

--- Read the shared version cache, or nil when missing/invalid
function read_version_cache()
	local raw = fs.readfile(VERSION_CACHE_FILE)
	if not raw or raw == "" then return nil end
	local ok, parsed = pcall(json.parse, raw)
	if ok and parsed and type(parsed) == "table" then
		return parsed
	end
	return nil
end

--- Update the shared version cache, keeping the other fields intact
function update_version_cache(updater)
	local parsed = read_version_cache() or {}
	updater(parsed)
	local tmp = VERSION_CACHE_FILE .. ".tmp"
	fs.writefile(tmp, json.stringify(parsed))
	os.rename(tmp, VERSION_CACHE_FILE)
end

--- Read a keyed value from the shared version cache, computing it on miss
-- @param field Top-level field name of the shared cache
-- @param key Invalidation key; an empty string disables caching
-- @param compute Function returning the value to cache, nil to skip caching
-- @return Cached or freshly computed value, nil when unavailable
function cached_value(field, key, compute)
	if key ~= "" then
		local cache = read_version_cache()
		local cached = cache and cache[field]
		if cached and cached.key == key and cached.version then
			return cached.version
		end
	end

	local v = compute()
	if v == nil or v == "" then return nil end

	if key ~= "" then
		update_version_cache(function(cache)
			cache[field] = { key = key, version = v }
		end)
	end

	return v
end

function oc_version()
	local db = (pkg_type() == "opkg") and "/usr/lib/opkg/status" or "/lib/apk/db/installed"
	local st = fs.stat(db)
	local key = st and (tostring(st.mtime) .. "-" .. tostring(st.size)) or ""

	local v = cached_value("plugin_cv_cache", key, function()
		local pkgv = read_pkg_field("luci-app-openclash", pkg_type() == "opkg" and "Version" or "V")
		if pkgv == "" then return "0" end
		return pkgv
	end)

	return v or "0"
end

--- Build/Prepare replaces the token with PKG_VERSION (files deployed without make keep it).
OC_VERSION = "@OPENCLASH_VERSION@"

--- Loads common.js + oc-common.css for pages whose templates carry no head include of their own.
function render_page_head()
	local lang = i18n.context and i18n.context.lang or ""
	HTTP.write(string.format([[
<script src="/cgi-bin/luci/admin/services/openclash/translate_js?f=common&v=%s&l=%s"></script>
<link rel="stylesheet" href="/luci-static/resources/openclash/css/oc-common.css?v=%s">
]], OC_VERSION, lang, OC_VERSION))
end

--- Config path of a subscription or config name, adding .yaml when missing.
function config_file_path(name)
	if not name or name == "" then return nil end
	local base = name:match("([^/]+)$") or name
	if base:match("%.ya?ml$") then
		return "/etc/openclash/config/" .. base
	end
	return "/etc/openclash/config/" .. base .. ".yaml"
end

--- Parses one dedicated overwrite link line: url[#name=...][&ua=...].
function parse_sub_overwrite_link(raw)
	if not raw then return nil end
	local line = tostring(raw):gsub("\r", ""):match("^%s*(.-)%s*$")
	if line == "" then return nil end

	local url = line
	local name, ua
	local hash = line:find("#", 1, true)
	if hash then
		local candidate = line:sub(1, hash - 1)
		local fragment = line:sub(hash + 1)
		local found = false
		for item in fragment:gmatch("[^&]+") do
			local key, value = item:match("^([^=]+)=(.*)$")
			if key and value and value ~= "" then
				if key == "name" then
					name = value
					found = true
				elseif key == "ua" then
					ua = value
					found = true
				end
			end
		end
		if found then
			url = candidate
		else
			name, ua = nil, nil
		end
	end

	if url:find("[%s|]") or not url:lower():match("^https?://%S+$") then
		return nil
	end
	local rest = url:match("^%a[%w+.-]*://(.*)$")
	if not rest or rest == "" or rest:sub(1, 1) == "/" then
		return nil
	end
	return { url = url, name = name, ua = ua }
end

--- Parses a multiline dedicated-module link input.
function parse_sub_overwrite_links(raw)
	local links, invalid = {}, 0
	if type(raw) == "table" then raw = table.concat(raw, "\n") end
	for line in tostring(raw or ""):gmatch("[^\r\n]+") do
		if line:match("%S") then
			local link = parse_sub_overwrite_link(line)
			if link then
				links[#links + 1] = link
			else
				invalid = invalid + 1
			end
		end
	end
	return links, invalid
end

local function is_dedicated_module_name(name)
	return type(name) == "string" and name ~= "" and #name <= 255
		and name:sub(1, 1) ~= "." and not name:find("[/\\|%z\1-\31\127]")
end

function sub_overwrite_name_from_url(url)
	local path = tostring(url or ""):gsub("[?#].*$", ""):gsub("/+$", "")
	local name = path:match("([^/]+)$") or ""
	if name:find("%%") then
		local decoded = HTTP.urldecode(name)
		if decoded and decoded ~= "" then name = decoded end
	end
	return name
end

--- Default module name resolution: explicit UCI/form name first, then the subscription URL path.
function resolve_sub_overwrite_name(name, raw_address)
	local value = tostring(name or ""):match("^%s*(.-)%s*$") or ""
	if value ~= "" then return value end
	local address = tostring(raw_address or "")
	local first = address:match("https?://[^%s|,]+") or address
	return sub_overwrite_name_from_url(first)
end

--- Groups links by resolved module name (explicit #name=, then subscription name, then URL path).
--- Links sharing a resolved name are merged into one module; order follows first appearance.
function group_sub_overwrite_links(links, fallback_name)
	local groups = {}
	local order = {}
	if not links or #links == 0 then return groups end
	local fallback = tostring(fallback_name or "")
	for _, link in ipairs(links) do
		local name = link.name
		if not name or name == "" then
			name = fallback
		end
		if not name or name == "" then
			name = sub_overwrite_name_from_url(link.url)
		end
		name = tostring(name or "")
		local group = groups[name]
		if not group then
			group = { name = name, links = {} }
			groups[name] = group
			order[#order + 1] = group
		end
		table.insert(group.links, link)
	end
	return order
end

-- Rebuilds the dedicated link text for one module group, keeping explicit #name/#ua.
local function dedicated_group_links(group)
	local lines = {}
	for _, link in ipairs(group.links or {}) do
		local fragment = {}
		if link.name and link.name ~= "" then
			fragment[#fragment + 1] = "name=" .. link.name
		end
		if link.ua and link.ua ~= "" then
			fragment[#fragment + 1] = "ua=" .. link.ua
		end
		local line = link.url
		if #fragment > 0 then
			line = line .. "#" .. table.concat(fragment, "&")
		end
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

--- Ensures dedicated module files and config_overwrite sections on the given UCI cursor.
-- The caller commits the cursor; the module body is filled by the next subscription update.
-- Existing sections refresh type/url/enable/dedicated but keep the config list and schedule.
function sync_sub_overwrite_modules(cursor, options)
	if not cursor or not options then return false, {} end
	local config_path = options.config_path
	if not config_path or config_path == "" then
		config_path = options.sub_name and fs.config_file_path(options.sub_name) or nil
	end
	if not config_path then return false, {} end
	local links = parse_sub_overwrite_links(options.raw)
	if #links == 0 then return true, {} end

	local fallback_name = options.fallback_name or options.sub_name
	if (not fallback_name or fallback_name == "") and options.address then
		fallback_name = resolve_sub_overwrite_name("", options.address)
	end
	local groups = group_sub_overwrite_links(links, fallback_name)
	local module_dir = "/etc/openclash/overwrite"
	local max_order = -1
	cursor:foreach("openclash", "config_overwrite", function(s)
		local order = tonumber(s.order)
		if order and order > max_order then max_order = order end
	end)

	local names = {}
	local ok = true
	for _, group in ipairs(groups) do
		local name = group.name
		if not is_dedicated_module_name(name) then
			ok = false
		else
			local file = module_dir .. "/" .. name
			if not fs.access(file) then
				fs.writefile(file, "#!NAME = " .. name .. "\n")
			end

			local section_id, official
			cursor:foreach("openclash", "config_overwrite", function(s)
				if s.name == name then
					section_id = s[".name"]
					official = tonumber(s.official) == 1
					return false
				end
			end)

			if official then
				ok = false
			elseif section_id then
				local group_url = dedicated_group_links(group)
				if cursor:get("openclash", section_id, "type") ~= "http" then
					cursor:set("openclash", section_id, "type", "http")
				end
				if cursor:get("openclash", section_id, "url") ~= group_url then
					cursor:set("openclash", section_id, "url", group_url)
				end
				if tostring(cursor:get("openclash", section_id, "enable") or "") ~= "1" then
					cursor:set("openclash", section_id, "enable", "1")
				end
				if cursor:get("openclash", section_id, "dedicated") ~= "1" then
					cursor:set("openclash", section_id, "dedicated", "1")
				end
				names[#names + 1] = name
			else
				section_id = cursor:add("openclash", "config_overwrite")
				if not section_id then
					ok = false
				else
					max_order = max_order + 1
					cursor:set("openclash", section_id, "name", name)
					cursor:set("openclash", section_id, "type", "http")
					cursor:set("openclash", section_id, "url", dedicated_group_links(group))
					cursor:set("openclash", section_id, "enable", "1")
					cursor:set("openclash", section_id, "dedicated", "1")
					cursor:set_list("openclash", section_id, "config", { config_path })
					cursor:set("openclash", section_id, "order", tostring(max_order))
					names[#names + 1] = name
				end
			end
		end
	end
	return ok, names
end

local function sub_overwrite_temp(prefix)
	local pid = tostring((nixio.getpid and nixio.getpid()) or 0)
	return string.format("/tmp/%s_%s_%d", prefix, pid, math.random(100000, 999999))
end

--- Runs the dedicated module fetcher/classifier for raw link input.
-- Returns curl/script exit code, processed content, content type ("config"/"module")
-- and the fetched url/etag when etag_target is supplied.
-- When on_progress is given the shell runs in a child while this function polls the
-- active download path and reports byte progress to the streaming controller.
function fetch_sub_overwrite_content(raw_links, default_ua, module_name, on_progress, etag_target)
	local links_file = sub_overwrite_temp("oc_ow_links")
	local out_file = sub_overwrite_temp("oc_ow_out")
	local type_file = sub_overwrite_temp("oc_ow_type")
	local state_file = sub_overwrite_temp("oc_ow_state")
	local rc_file = sub_overwrite_temp("oc_ow_rc")
	local etag_file = sub_overwrite_temp("oc_ow_etag")
	local etag_meta = etag_target and etag_target ~= "" and etag_file or ""
	fs.writefile(links_file, tostring(raw_links or ""))
	local process_cmd = string.format(
		"sh /usr/share/openclash/openclash_sub_overwrite.sh process %s %s %s %s %s %s > %s 2>/dev/null",
		UTIL.shellquote(links_file), UTIL.shellquote(out_file),
		UTIL.shellquote(default_ua or ""), UTIL.shellquote(module_name or ""),
		UTIL.shellquote(etag_target or ""), UTIL.shellquote(etag_meta),
		UTIL.shellquote(type_file)
	)
	local rc
	local progress_seen = false
	if type(on_progress) ~= "function" then
		rc = SYS.call(process_cmd)
	else
		local cmd = string.format("OC_PROGRESS_STATE=%s %s; echo $? > %s",
			UTIL.shellquote(state_file), process_cmd, UTIL.shellquote(rc_file))
		local pid = nixio.fork()
		if pid == 0 then
			nixio.exec("/bin/sh", "-c", cmd)
			os.exit(127)
		elseif pid and pid > 0 then
			local deadline = os.time() + 300
			local last_path, last_received, last_total = nil, -1, -1
			local function read_trim(path)
				local value = fs.readfile(path)
				if not value then return "" end
				return (value:gsub("^%s+", ""):gsub("%s+$", ""))
			end
			local function emit_state()
				local active = read_trim(state_file)
				if active == "" then return end
				local st = fs.stat(active)
				if not st then return end
				local received = tonumber(st.size) or 0
				local total = 0
				local headers = fs.readfile(active .. ".hdr")
				if headers then
					for line in headers:gmatch("[^\r\n]+") do
						if line:match("^HTTP/") then
							total = 0
						else
							local length = line:match("[Cc][Oo][Nn][Tt][Ee][Nn][Tt]%-[Ll][Ee][Nn][Gg][Tt][Hh]:%s*(%d+)")
							if length then total = tonumber(length) or total end
						end
					end
				end
				-- the header file is removed once curl finishes; keep the last known total so the
				-- final byte update does not flash an unknown-length display
				if total == 0 and active == last_path and last_total > 0 then
					total = last_total
				end
				if active ~= last_path or received ~= last_received or total ~= last_total then
					last_path, last_received, last_total = active, received, total
					progress_seen = true
					on_progress(received, total)
				end
			end
			while true do
				emit_state()
				if nixio.waitpid(pid, "nohang") then break end
				if os.time() > deadline then
					pcall(nixio.kill, pid, 9)
					pcall(nixio.waitpid, pid, "nohang")
					break
				end
				nixio.nanosleep(0, 100000000)
			end
			emit_state()
			rc = tonumber(read_trim(rc_file))
			if not rc then rc = 1 end
		else
			rc = SYS.call(process_cmd)
		end
	end
	local content = fs.readfile(out_file) or ""
	local content_type = (fs.readfile(type_file) or ""):match("^%s*([%w_]+)") or ""
	local etag_url, etag
	if etag_meta ~= "" then
		local meta = fs.readfile(etag_file) or ""
		etag_url, etag = meta:match("^([^\r\n]+)\r?\n([^\r\n]+)")
	end
	if type(on_progress) == "function" and not progress_seen and content ~= "" then
		on_progress(#content, 0)
	end
	fs.unlink(links_file)
	fs.unlink(out_file)
	fs.unlink(type_file)
	fs.unlink(state_file)
	fs.unlink(rc_file)
	fs.unlink(etag_file)
	return rc, content, content_type, etag_url, etag
end

--- Writes a module file atomically below /etc/openclash/overwrite.
function save_overwrite_module(filename, content)
	if not is_safe_filename(filename) then return false end
	local dir = "/etc/openclash/overwrite"
	if not fs.access(dir) then fs.mkdir(dir) end
	local tmp = string.format("%s/.%s.tmp.%s", dir, filename, tostring((nixio.getpid and nixio.getpid()) or 0))
	local file = io.open(tmp, "wb")
	if not file then return false end
	file:write(content or "")
	file:close()
	SYS.call("chmod 644 " .. UTIL.shellquote(tmp))
	if os.rename(tmp, dir .. "/" .. filename) then return true end
	fs.unlink(tmp)
	return false
end

--- Downloads links and creates/updates their dedicated config_overwrite sections.
function apply_sub_overwrite_links(raw_links, fallback_name, config_path, default_ua)
	local links = parse_sub_overwrite_links(raw_links)
	if #links == 0 then return true, 0 end
	if not fallback_name or fallback_name == "" then
		fallback_name = sub_overwrite_name_from_url(links[1].url)
	end
	if not fallback_name or fallback_name == "" or not config_path or config_path == ""
		or not is_safe_filename(fallback_name) then
		return false, 1
	end
	local links_file = sub_overwrite_temp("oc_ow_sync")
	fs.writefile(links_file, tostring(raw_links or ""))
	local cmd = string.format(
		"sh /usr/share/openclash/openclash_sub_overwrite.sh sync-links %s %s %s %s >/dev/null 2>&1",
		UTIL.shellquote(links_file), UTIL.shellquote(fallback_name),
		UTIL.shellquote(config_path), UTIL.shellquote(default_ua or "clash-verge/v2.5.10")
	)
	local rc = SYS.call(cmd)
	fs.unlink(links_file)
	return rc == 0 or rc == 2, rc
end

function IsYamlExt(e)
	e = e or ""
	local lower = string.lower(e)
	return lower:sub(-5) == ".yaml" or lower:sub(-4) == ".yml"
end

-- Rename the up/down buttons and drop stray <br> nodes before descriptions on newer LuCI.
-- The i18n module is pinned at the top of this file: this function also runs inside
-- the CBI template context, where looking up globals like require is not possible.
function optimize_cbi_ui()
	HTTP.write([[
		<script type="text/javascript">
			document.querySelectorAll("input.btn.cbi-button.cbi-button-up").forEach(function(btn) {
				btn.value = "]] .. i18n.translate("Move up") .. [[";
			});
			document.querySelectorAll("input.btn.cbi-button.cbi-button-down").forEach(function(btn) {
				btn.value = "]] .. i18n.translate("Move down") .. [[";
			});
			document.querySelectorAll("div.cbi-value-description").forEach(function(descDiv) {
				var prev = descDiv.previousSibling;
				while (prev && prev.nodeType === Node.TEXT_NODE && prev.textContent.trim() === "") {
					prev = prev.previousSibling;
				}
				if (prev && prev.nodeType === Node.ELEMENT_NODE && prev.tagName === "BR") {
					prev.remove();
				}
			});
		</script>
	]])
end
