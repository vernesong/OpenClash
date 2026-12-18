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
local pairs, next = pairs, next
local b64chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local sub_ua_presets_cache
local sub_ua_default_presets = { "auto", "clash-verge/v2.5.10", "clash.meta/1.19.33", "Clash" }

--- LuCI filesystem library.
module "luci.openclash"

--- Browser-like User-Agent for plugin HTTP requests, some endpoints reject curl's default.
user_agent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36"

--- sec-ch-ua client hint of user_agent, the Chrome version has to be bumped together.
user_agent_ch_ua = '"Google Chrome";v="156", "Chromium";v="156", "Not.A/Brand";v="24"'

--- Reads the shared subscription User-Agent preset list; the first entry is the default option.
function sub_ua_presets()
        if sub_ua_presets_cache then
                return sub_ua_presets_cache
        end
        local list = {}
        local file = io.open("/usr/share/openclash/res/sub_ua.list", "r")
        if file then
                for line in file:lines() do
                        line = line:gsub("#.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
                        if line ~= "" then
                                list[#list + 1] = line
                        end
                end
                file:close()
        end
        -- Keep auto available when an older or partial deployment lacks the preset
        -- file; the core's global_ua option filters it out separately.
        if #list == 0 then
                for _, value in ipairs(sub_ua_default_presets) do
                        list[#list + 1] = value
                end
        end
        local has_auto = false
        for _, value in ipairs(list) do
                if value == "auto" then
                        has_auto = true
                        break
                end
        end
        if not has_auto then
                table.insert(list, 1, "auto")
        end
        sub_ua_presets_cache = list
        return list
end

--- Returns the concrete download candidates used by the auto User-Agent mode.
function sub_ua_candidates()
        local candidates = {}
        for _, value in ipairs(sub_ua_presets()) do
                if value ~= "auto" then
                        candidates[#candidates + 1] = value
                end
        end
        return candidates
end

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
	if is_age_encrypted(content) then
		local keys = get_age_keys(age_config_name(filename), nil, filename)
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
	local keys, err = get_age_keys(age_config_name(filename), nil, filename)
	if err then return nil, err end
	if keys and keys.public and keys.public ~= "" then
		local encrypted = age_encrypt(keys.public, data)
		if not encrypted or not is_age_encrypted(encrypted) then return nil end
		return fs.writefile(filename, encrypted)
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

-- Keep the temporary file beside its destination until the whole request is valid.
function upload_path(dir)
	return (SYS.exec("mktemp " .. UTIL.shellquote(dir .. "/.openclash-upload.XXXXXX") .. " 2>/dev/null") or ""):match("^([^\r\n]+)")
end

-- Serialize local changes to the file and its AGE settings after receiving the request.
function with_config_lock(action)
	local lock = nixio.open("/tmp/lock/openclash_config.lock", "a", "600")
	if not lock then return false end
	local ok, result
	if lock:lock("lock") then ok, result = pcall(action) end
	lock:close()
	return ok and result
end

function stage_upload(target, locked)
	local directory = target:match("^(.+)/[^/]+$")
	if not directory then return nil, "Invalid config file path" end
	if nixio.fs.readlink(target) then
		local resolved = nixio.fs.realpath(target)
		if not resolved or resolved:match("^(.+)/[^/]+$") ~= nixio.fs.realpath(directory) then
			return nil, "Invalid config file path"
		end
		target = resolved
	end
	local stage = upload_path(directory)
	local file = stage and io.open(stage, "wb")
	if not file then
		if stage then unlink(stage) end
		return nil, "Failed to write config file"
	end

	local upload = {size = 0}
	local failure, complete
	function upload:write(chunk, eof)
		if failure then return end
		if complete then failure = "File write verification failed"; return end
		if chunk and #chunk > 0 then
			if not file:write(chunk) then failure = "Failed to write config file"; return end
			self.size = self.size + #chunk
		end
		complete = eof
	end

	function upload:finish(parsed, validate, install, empty_message)
		local finish
		if not file:close() then failure = "Failed to write config file" end
		if not failure then
			if not parsed or not complete then failure = "File write verification failed"
			elseif self.size == 0 then failure = empty_message or "Uploaded file is empty"
			elseif stat(stage, "size") ~= self.size then failure = "File write verification failed"
			end
		end
		local function replace()
			if validate then
				failure = validate(stage)
				if failure then return false end
			end
			local old = stat(target)
			if (old and old.type ~= "regular") or
				(old and (old.uid ~= 0 or old.gid ~= 0) and not nixio.fs.chown(stage, old.uid, old.gid)) or
				not chmod(stage, old and old.modestr or "rw-r--r--") then
				failure = "Failed to write config file"
			elseif install then
				finish = install(stage, target)
				if not finish then failure = "Failed to write config file" end
			elseif not os.rename(stage, target) then
				failure = "Failed to write config file"
			end
			return not failure
		end
		if not failure then
			if not locked and directory == "/etc/openclash/config" then
				if not with_config_lock(replace) then failure = failure or "Failed to write config file" end
			else
				replace()
			end
		end
		if failure then unlink(stage) end
		return failure, finish
	end
	return upload
end

function validate_config_file(config_file, stage)
	local name = config_file:match("^/etc/openclash/config/([^/]+)$")
	if not name or name == "." or name == ".." or not isfile(stage or config_file) then
		return false, i18n.translate("Config Not Found")
	end
	local validate = "ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 -e " ..
		"'exit(YAML.valid_config_upload?(ARGV.fetch(0), nil, ARGV[1]))' "
	if stage then validate = validate .. UTIL.shellquote(stage) .. " " end
	if SYS.call(validate .. UTIL.shellquote(config_file) .. " >/dev/null 2>&1") ~= 0 then
		return false, i18n.translate("Config File Format Validation Failed...")
	end
	return true
end

function save_config_selection(cursor, config_file, enable)
	if config_file then
		local valid, message = validate_config_file(config_file)
		if not valid then return false, message end
	end

	local changes = { config_path = config_file, enable = enable }
	local previous, read_error = cursor:get_all("openclash", "config")
	if not previous or read_error then return false, i18n.translate("Failed to save") end
	for option, value in pairs(changes) do
		if value == previous[option] then changes[option] = nil end
	end
	if not next(changes) then return true end
	if cursor:tset("openclash", "config", changes) and cursor:commit("openclash") then
		return true
	end
	for option in pairs(changes) do
		if previous[option] == nil then
			cursor:delete("openclash", "config", option)
		else
			cursor:set("openclash", "config", option, previous[option])
		end
	end
	return false, i18n.translate("Failed to save")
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
		lan_ip = SYS.exec(string.format("ip address show %s 2>/dev/null | grep -w 'inet' 2>/dev/null | grep -Eo 'inet [0-9.]+' | awk '{print $2}' | head -1 | tr -d '\n'", UTIL.shellquote(lan_int_name)))
	end
	if not lan_ip or lan_ip == "" then
		lan_ip = SYS.exec("ip address show $(uci -q -p /tmp/state get network.lan.ifname || uci -q -p /tmp/state get network.lan.device) | grep -w 'inet'  2>/dev/null | grep -Eo 'inet [0-9.]+' | awk '{print $2}' | head -1 | tr -d '\n'")
	end
	if not lan_ip or lan_ip == "" then
		lan_ip = SYS.exec("ip addr show 2>/dev/null | grep -w 'inet' | grep 'global' | grep 'brd' | grep -Eo 'inet [0-9.]+' | awk '{print $2}' | head -n 1 | tr -d '\n'")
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

function meta_core_path()
	if uci_get_config("config", "small_flash_memory") == "1" then
		return "/tmp/etc/openclash/core/clash_meta"
	end
	return "/etc/openclash/core/clash_meta"
end

--- Runs an account command of the core. The request goes over stdin, which keeps its
-- contents out of the process list; the reply is one JSON object.
-- @param command	Command name
-- @param request	Table with the request fields
-- @return			Decoded reply, or nil when the core gave none
function oix_cli(command, request)
	local core = meta_core_path()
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

-- Keep archive filtering and rollback in the same helper for both LuCI upload paths.
local function archive_command(action, target, extra)
	return "ruby /usr/share/openclash/openclash_backup.rb " .. action .. " " .. UTIL.shellquote(target)
		.. (extra and " " .. UTIL.shellquote(extra) or "")
end

function backup_command(target, extra)
	return "exec " .. archive_command("create", target, extra)
end

function get_file_path_from_request(noparse)
	local file_path = HTTP.formvalue("file", noparse)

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

function backup_upload_path()
	return (SYS.exec("mktemp /tmp/.openclash-upload.XXXXXX 2>/dev/null") or ""):match("^(%S+)")
end

function restore_backup(archive)
	return SYS.call(archive_command("restore", archive) .. " >/dev/null 2>&1") == 0
end

function is_age_encrypted(content)
	return content:find("-----BEGIN AGE ENCRYPTED FILE-----", 1, true) == 1
end

-- Subscriptions and runtime profiles share one key entry per configuration name.
function age_config_name(name)
	return ((name:match("[^/]+$") or ""):gsub("%.[Yy][Aa]?[Mm][Ll]$", ""))
end

function get_age_keys(name, cursor, path, detached)
	local file = path and path:match("[^/]+$") or name .. ".yaml"
	if age_config_name(file) ~= name then return {}, "Invalid filename" end
	local parent, parent_key = age_config_name(name), false
	local exact, full, count = nil, nil, 0
	local _, err = (cursor or uci):foreach("openclash", "config_age_secret", function(s)
		if s.name == parent then parent_key = true end
		if s.name == name then
			if not exact or s.hidden == "true" then exact = s end
		elseif s.name and age_config_name(s.name) == name and not isfile("/etc/openclash/config/" .. s.name .. ".yaml") then
			if s.name == file and (not full or s.hidden == "true") then full = s end
			count = count + 1
		end
	end)
	if err then return {}, err end
	-- A new A.yaml.yaml must not take the file-specific key of A.yaml.
	-- During removal or rename the source has already been moved out of the way.
	local separate = false
	if not detached and parent ~= name and not parent_key and not isfile("/etc/openclash/config/" .. name .. ".yaml") then
		separate = isfile("/etc/openclash/config/" .. name)
		if not separate and name == parent .. ".yaml" then
			local _, read_error = (cursor or uci):foreach("openclash", "config_subscribe", function(s)
				if s.name == parent then separate = true end
			end)
			if read_error then return {}, read_error end
		end
		if separate and exact then return {}, "Ambiguous key" end
	end
	if not exact then
		local entries = dir("/etc/openclash/config/")
		if not entries then return {}, "Failed to read config" end
		if not full and count > 1 then return {}, "Ambiguous key" end
		-- Other profiles can reserve their keys before the first download.
		separate = separate or count > (full and 1 or 0)
		for _, entry in ipairs(entries) do
			if entry ~= file and entry ~= name and age_config_name(entry) == name then
				separate = true
				break
			end
		end
	end
	local key = exact or full
	if not key then return {name = file, separate = separate} end
	local keys = {section = key[".name"], name = key.name, separate = separate}
	if key.hidden == "true" or (full and full.hidden == "true") then
		keys.hidden = true
	else
		keys.public, keys.secret, keys.algo = key.public, key.secret, key.algo
	end
	return keys
end

local function age_command(operation, key, input, output)
	return string.format(
		meta_core_path() .. " age %s %s %s %s 2>/dev/null",
		operation, UTIL.shellquote(key), UTIL.shellquote(input), UTIL.shellquote(output)
	)
end

function age_public_key(secret)
	local cmd = meta_core_path() .. " age convert " .. UTIL.shellquote(secret) .. " 2>/dev/null"
	return (SYS.exec(cmd) or ""):match("^(age%S+)%s*$")
end

function encrypt_config_edit(path, stage, keys)
	local err
	if not keys then keys, err = get_age_keys(age_config_name(path), nil, path) end
	if err or keys.hidden then return false end
	local public = keys.public
	if not public or public == "" then
		if not keys.secret or keys.secret == "" then return true end
		public = age_public_key(keys.secret)
		if not public then return false end
	end
	local input = io.open(stage, "rb")
	if not input then return false end
	local header = input:read(512) or ""
	input:close()
	if is_age_encrypted(header) then return true end
	local output = upload_path(stage:match("^(.+)/[^/]+$"))
	if not output then return false end
	if SYS.call(age_command("encrypt", public, stage, output)) == 0 then
		local encrypted = io.open(output, "rb")
		if encrypted then
			local header = encrypted:read(64) or ""
			encrypted:close()
			if is_age_encrypted(header) and os.rename(output, stage) then return true end
		end
	end
	unlink(output)
	return false
end

function prepare_config_upload(path, stage, keys)
	local err
	if not keys then keys, err = get_age_keys(age_config_name(path), nil, path) end
	if err or not encrypt_config_edit(path, stage, keys) then return i18n.translate("Failed to save") end
	local validate = "ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 -e " ..
		"'exit(YAML.valid_config_upload?(ARGV.fetch(0), ARGV[1]))' "
	if SYS.call(validate .. UTIL.shellquote(stage) .. " " .. UTIL.shellquote(keys.secret or "") .. " >/dev/null 2>&1") ~= 0 then
		return i18n.translate("Config File Format Validation Failed...")
	end
end

function prepare_config_edit(path, stage)
	if not encrypt_config_edit(path, stage) then return i18n.translate("Failed to save") end
	local valid, message = validate_config_file(path, stage)
	if not valid then return message end
end

local function age_transform(operation, key, content)
	if not key or key == "" or not content then return nil end
	local input, output = upload_path("/tmp"), upload_path("/tmp")
	local file = input and output and io.open(input, "wb")
	local result
	if file then
		local written = file:write(content)
		if file:close() and written and stat(input, "size") == #content then
			local command = age_command(operation, key, input, output)
			if SYS.call(command) == 0 then
				local reader = io.open(output, "rb")
				if reader then
					local data = reader:read("*a")
					if reader:close() and data and #data == stat(output, "size") then result = data end
				end
			end
		end
	end
	if input then unlink(input) end
	if output then unlink(output) end
	return result
end

function age_encrypt(public, content)
	return age_transform("encrypt", public, content)
end

function age_decrypt(secret, content)
	return age_transform("decrypt", secret, content)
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

-- LuCI commits and reverts the entire package. Leave unrelated pending edits alone.
function commit_config_change(cursor, change, section)
	local read, pending = pcall(cursor.changes, cursor, "openclash")
	if not read or not pending then return false end
	-- A CBI subscription form has already staged its own non-key fields.
	for _, delta in pairs(pending) do
		if not section or delta[2] ~= section then return false end
	end
	local ok, saved = pcall(function()
		return change() and cursor:commit("openclash")
	end)
	if ok and saved then return true end
	pcall(cursor.revert, cursor, "openclash")
	return false
end

-- Keep the old inode until the corresponding settings have been saved.
function install_file(stage, target)
	local previous
	if fs.access(target) then
		previous = stage .. ".previous"
		if not fs.link(target, previous) then return nil end
	end
	if not os.rename(stage, target) then
		if previous then fs.unlink(previous) end
		return nil
	end
	return function(saved)
		if saved then
			if previous then fs.unlink(previous) end
		elseif previous then
			os.rename(previous, target)
		else
			fs.unlink(target)
		end
	end
end

function validate_age_keys(secret, public, algo)
	secret = (secret or ""):match("^%s*(.-)%s*$")
	public = (public or ""):match("^%s*(.-)%s*$")
	if secret == "" and public == "" then return nil end
	local derived = secret ~= "" and age_public_key(secret)
	if not derived or (public ~= "" and derived ~= public) then return nil, "Failed to save" end
	return {secret = secret, public = derived, algo = algo == "pq" and "pq" or "keygen"}
end

-- Keep already encrypted files readable when changing or removing their keys.
function change_age_keys(cursor, name, proposed, current, uploaded, section)
	if not current then
		local err
		current, err = get_age_keys(name, cursor)
		if err or current.hidden then return false end
	end
	if proposed and not current.section and current.separate and isfile("/etc/openclash/config/" .. current.name .. ".yaml") then
		return false
	end
	local installed = {}
	local function replace(path)
		if path == uploaded then return true end
		local content = nixio.fs.readfile(path)
		if not content then return false end
		if not is_age_encrypted(content) then return true end
		local plain = age_decrypt(current.secret, content)
		if not plain or plain == "" then
			-- A user can supply the missing key for an existing encrypted file.
			local recovered = proposed and age_decrypt(proposed.secret, content)
			return recovered and recovered ~= ""
		end
		if proposed then
			content = age_encrypt(proposed.public, plain)
			if not content or not is_age_encrypted(content) or age_decrypt(proposed.secret, content) ~= plain then return false end
		else
			content = plain
		end
		local upload = stage_upload(path, true)
		if not upload then return false end
		upload:write(content, true)
		local failure, finish = upload:finish(true, nil, install_file)
		if failure then return false end
		installed[#installed + 1] = finish
		return true
	end
	local ok, saved = pcall(function()
		if not proposed and not current.section then return not section or cursor:commit("openclash") end
		if not proposed or proposed.secret ~= current.secret then
			for _, directory in ipairs({"/etc/openclash/config/", "/etc/openclash/"}) do
				local entries = dir(directory)
				if not entries then return false end
				for _, file in ipairs(entries) do
					if (directory == "/etc/openclash/config/" or IsYamlExt(file))
						and age_config_name(file) == name and (not current.separate or file == current.name)
						and not replace(directory .. file) then return false end
				end
			end
		end
		return commit_config_change(cursor, function()
			if not proposed then return cursor:delete("openclash", current.section) end
			local id = current.section or cursor:add("openclash", "config_age_secret")
			if not id or not cursor:set("openclash", id, "name", current.separate and current.name or name) then return false end
			for key, value in pairs(proposed) do
				if not cursor:set("openclash", id, key, value) then return false end
			end
			return true
		end, section)
	end)
	for _, finish in ipairs(installed) do finish(ok and saved) end
	return ok and saved
end

function config_refs(old_file_name, new_file_name, writer)
	if not old_file_name or old_file_name == "" then return end
	local old_file_full = basename(old_file_name)
	local old_name_no_ext = age_config_name(old_file_full)
	local new_file_full, new_name_no_ext
	if new_file_name and new_file_name ~= "" then
		new_file_full = basename(new_file_name)
		new_name_no_ext = age_config_name(new_file_full)
	end

	local ok = true
	local function update(section_type, option, old_value, new_value)
		if not ok then return end
		local _, read_error = writer:foreach("openclash", section_type, function(s)
			local value = s[option]
			if ok and value == old_value then
				if new_file_full then
					ok = writer:set("openclash", s[".name"], option, new_value)
				else
					ok = writer:delete("openclash", s[".name"])
				end
			end
		end)
		if read_error then ok = false end
	end
	local keys, err = get_age_keys(old_name_no_ext, writer, old_file_full, true)
	if err then return false end
	local same_name = new_name_no_ext == old_name_no_ext
	if same_name and new_file_full ~= old_file_full then
		-- A subscription can already have a key before its first download.
		local _, read_error = writer:foreach("openclash", "config_age_secret", function(s)
			if s.name == new_file_full and s[".name"] ~= keys.section then ok = false end
		end)
		if read_error or not ok then return false end
	elseif keys.section and new_file_full then
		local target, target_err = get_age_keys(new_name_no_ext, writer, new_file_full)
		if target_err or (target.section and target.section ~= keys.section) then return false end
		if keys.separate and isfile("/etc/openclash/config/" .. new_file_full .. ".yaml") then return false end
	end
	local canonical = old_file_full == old_name_no_ext .. ".yaml"
	local sibling = false
	if not same_name then
		if not canonical then
			-- A pending subscription still owns the alias even before its first download.
			local _, read_error = writer:foreach("openclash", "config_subscribe", function(s)
				if s.name == old_name_no_ext then sibling = true end
			end)
			if read_error then return false end
		end
		local entries = dir("/etc/openclash/config/")
		if not entries then return false end
		for _, file in ipairs(entries) do
			if file ~= old_file_full and file ~= new_file_full then
				local alias = age_config_name(file)
				if keys.section and alias == new_name_no_ext then return false end
				if alias == old_name_no_ext then sibling = true end
			end
		end
	end
	if keys.section then
		local shared = sibling and keys.name == old_name_no_ext
		if shared and new_file_full then
			-- The remaining profile still needs the original record.
			local entry = writer:get_all("openclash", keys.section)
			local id = entry and writer:add("openclash", "config_age_secret")
			ok = id and writer:tset("openclash", id, {
				name = new_name_no_ext, public = entry.public, secret = entry.secret, algo = entry.algo, hidden = entry.hidden
			})
		elseif not shared and new_file_full then
			local target_name = keys.separate and new_file_full or new_name_no_ext
			ok = writer:set("openclash", keys.section, "name", target_name)
		elseif not shared then
			ok = writer:delete("openclash", keys.section)
		end
	end
	-- Subscription downloads always write <alias>.yaml, even if a sibling .yml exists.
	if canonical then
		update("config_subscribe", "name", old_name_no_ext, new_name_no_ext)
	end
	-- Manual usage URLs belong to the stem, including standalone .yml profiles.
	if not same_name and not sibling then
		update("subscribe_info", "name", old_name_no_ext, new_name_no_ext)
	end
	for _, section_type in ipairs({"proxy_groups", "proxy_providers", "proxies", "group_rename"}) do
		update(section_type, "config", old_file_full, new_file_full)
	end
	if not ok then return false end

	local _, read_error = writer:foreach("openclash", "config_overwrite", function(s)
		local paths = s.config
		if type(paths) == "string" then paths = {paths} end
		if type(paths) ~= "table" then return end
		local updated, changed = {}, false
		for _, path in ipairs(paths) do
			if path == old_file_name then
				changed = true
				path = new_file_name
			end
			if path then updated[#updated + 1] = path end
		end
		if changed and not writer:set_list("openclash", s[".name"], "config", updated) then ok = false end
	end)
	return ok and not read_error
end

-- History is shared until the last file with this stem is removed.
function detached_config_history(name)
	local stem = filename(basename(name))
	local entries = dir("/etc/openclash/config/")
	if not entries then return end
	for _, file in ipairs(entries) do
		if filename(file) == stem and (IsYamlExt(file) or isfile("/etc/openclash/config/" .. file)) then return end
	end
	return "/etc/openclash/history/" .. stem .. ".db"
end

-- Move traffic history only after the new selection and references have been committed.
function rename_config_history(old_path, new_path)
	local old_history = detached_config_history(old_path)
	local new_history = "/etc/openclash/history/" .. filename(basename(new_path)) .. ".db"
	if old_history and isfile(old_history) and not isfile(new_history) then
		fs.rename(old_history, new_history)
	end
end

-- Stage the selection, subscription references and overwrite matches on one cursor.
function migrate_config(cursor, old_path, new_path, select_profile)
	local config = cursor:get_all("openclash", "config")
	if not config then return false end
	if (select_profile or config.config_path == old_path)
		and not cursor:set("openclash", "config", "config_path", new_path) then return false end
	return config_refs(old_path, new_path, cursor)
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
	local path = "/etc/openclash/config/" .. base
	if isfile(path) or base:match("%.ya?ml$") then
		return path
	end
	return path .. ".yaml"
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
		UTIL.shellquote(config_path), UTIL.shellquote(default_ua or "auto")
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
