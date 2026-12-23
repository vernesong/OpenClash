
local NXFS = require "nixio.fs"
local SYS = require "luci.sys"
local HTTP = require "luci.http"
local DISP = require "luci.dispatcher"
local UTIL = require "luci.util"
local fs = require "luci.openclash"
local uci = require("luci.model.uci").cursor()
local CHIF = "0"

font_green = [[<b class="oc-txt-good">]]
font_off = [[</b>]]
bold_on = [[<strong>]]
bold_off = [[</strong>]]
align_mid = [[<p align="center">]]
align_mid_off = [[</p>]]

local function default_config_path(f)
	local cf = uci:get("openclash", "config", "config_path")
	if cf == "/etc/openclash/config/"..f or not cf or cf == "" or not fs.isfile(cf) then
		if CHIF == "1" and cf == "/etc/openclash/config/"..f then
			return
		end
		local fis
		for _, name in ipairs(fs.listdir("/etc/openclash/config/")) do
			if fs.isfile("/etc/openclash/config/" .. name) then
				fis = name
				break
			end
		end
		return "/etc/openclash/config/" .. (fis or "config.yaml")
	end
end

local function default_config_set(f)
	local path = default_config_path(f)
	if path and uci:set("openclash", "config", "config_path", path) then
		uci:commit("openclash")
	end
end

local function remove_config(name)
	local dir = "/etc/openclash/config/"
	local path = dir .. name
	local staged = fs.upload_path(dir)
	if not staged then return false end
	if not os.rename(path, staged) then fs.unlink(staged); return false end
	local saved = fs.commit_config_change(uci, function()
		local replacement = default_config_path(name)
		if replacement and not uci:set("openclash", "config", "config_path", replacement) then return false end
		return fs.config_refs(path, nil, uci)
	end)
	if not saved then
		os.rename(staged, path)
		return false
	end
	fs.unlink(staged)
	local history = fs.detached_config_history(name)
	if history then fs.unlink(history) end
	fs.unlink("/etc/openclash/" .. name)
	SYS.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")
	return true
end

ful = SimpleForm("upload", translate("Config Manage"), nil)
ful.reset = false
ful.submit = false

sul =ful:section(SimpleSection, "")
o = sul:option(FileUpload, "")
o.template = "openclash/upload"
o.cfgvalue = function(self, section)
	return self.value
end

local dir, fd, clash
local conf = fs.uci_get_config("config", "config_path")
if not conf or conf == "" then conf = "/etc/openclash/config/config.yaml" end
dir = "/etc/openclash/config/"
proxy_pro_dir="/etc/openclash/proxy_provider/"
rule_pro_dir="/etc/openclash/rule_provider/"
core_dir="/etc/openclash/core/core/"
local backup_file, backup_error, backup_complete
local backup_size = 0
local upload_dirs = {config = dir, ["proxy-provider"] = proxy_pro_dir, ["rule-provider"] = rule_pro_dir}
local upload, upload_type, upload_name, upload_error

local function validate_upload(stage)
	if upload_type == "editor" then
		upload_error = fs.prepare_config_edit(conf, stage)
	else
		upload_error = fs.prepare_config_upload(dir .. upload_name, stage)
	end
	return upload_error
end

HTTP.setfilehandler(
	function(meta, chunk, eof)
		if upload_error then return end
		if upload then
			upload:write(chunk, eof)
			return
		end

		local fp = HTTP.formvalue("file_type", true)
		local editing = meta and meta.name == "oc_editor_content"
		if backup_file and (backup_complete or fp ~= "backup-file" or editing) then
			backup_error = true
			return
		end
		if editing or upload_dirs[fp] then
			if not meta or not chunk then return end
			upload_type = editing and "editor" or fp
			upload_name = meta.file
			if not editing then
				if not fs.is_safe_filename(upload_name) then
					upload_error = translate("upload file error.")
					return
				end
			end
			upload = fs.stage_upload(editing and conf or (upload_dirs[fp] .. upload_name))
			if not upload then upload_error = translate("upload file error."); return end
			upload:write(chunk, eof)
			return
		end

		if not fd then
			if not meta then return end
			if not fs.is_safe_filename(meta.file) then
				o.value = translate("upload file error.")
				return
			end

			if fp == "clash_meta" then
				create_core_dir=fs.mkdir(core_dir)
				if meta and chunk then fd = nixio.open(core_dir .. meta.file, "w") end
			elseif fp == "backup-file" then
				if chunk then
					backup_file = fs.backup_upload_path()
					fd = backup_file and io.open(backup_file, "wb")
				end
			end

			if not fd then
				if backup_file then fs.unlink(backup_file); backup_file = nil end
				o.value = translate("upload file error.")
				return
			end
		end
		if chunk and fd then
			local written = fd:write(chunk)
			if backup_file then
				backup_size = backup_size + #chunk
				if not written then backup_error = true end
			end
		end
		if eof and fd then
			local closed = fd:close()
			if backup_file and not closed then backup_error = true end
			fd = nil
			if fp == "clash_meta" then
				local archive_path = core_dir .. meta.file
				if string.lower(string.sub(meta.file, -7, -1)) == ".tar.gz" then
					-- tar.gz
					os.execute(string.format("tar -C '/etc/openclash/core/core' -xzf %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					os.execute(string.format("rm -f %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					local first_file_cmd = "find /etc/openclash/core/core -type f ! -name '*.tar.gz' ! -name '*.tar' ! -name '*.gz' 2>/dev/null | head -1"
					local first_file = io.popen(first_file_cmd):read("*line")
					if first_file and first_file ~= "" then
						os.execute(string.format("mv %s '/etc/openclash/core/%s' >/dev/null 2>&1", UTIL.shellquote(first_file), fp))
					end
				elseif string.lower(string.sub(meta.file, -4, -1)) == ".tar" then
					-- tar
					os.execute(string.format("tar -C '/etc/openclash/core/core' -xf %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					os.execute(string.format("rm -f %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					local first_file_cmd = "find /etc/openclash/core/core -type f ! -name '*.tar' ! -name '*.gz' 2>/dev/null | head -1"
					local first_file = io.popen(first_file_cmd):read("*line")
					if first_file and first_file ~= "" then
						os.execute(string.format("mv %s '/etc/openclash/core/%s' >/dev/null 2>&1", UTIL.shellquote(first_file), fp))
					end
				elseif string.lower(string.sub(meta.file, -3, -1)) == ".gz" then
					-- gz
					os.execute(string.format("gzip -fd %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					os.execute(string.format("rm -f %s >/dev/null 2>&1", UTIL.shellquote(archive_path)))
					local first_file_cmd = "find /etc/openclash/core/core -type f ! -name '*.gz' 2>/dev/null | head -1"
					local first_file = io.popen(first_file_cmd):read("*line")
					if first_file and first_file ~= "" then
						os.execute(string.format("mv %s '/etc/openclash/core/%s' >/dev/null 2>&1", UTIL.shellquote(first_file), fp))
					end
				else
					os.execute(string.format("mv %s '/etc/openclash/core/%s' >/dev/null 2>&1", UTIL.shellquote(core_dir .. meta.file), fp))
				end

				os.execute(string.format("chmod 4755 '/etc/openclash/core/%s' >/dev/null 2>&1", fp))
				os.execute(string.format("rm -rf %s >/dev/null 2>&1", core_dir))
				o.value = translate("File saved to") .. ' "/etc/openclash/core/"'
			elseif fp == "backup-file" then
				backup_complete = true
			end
		end
	end
)

-- formvalue triggers multipart parsing even when the editor has no upload button.
local parsed, submitted = pcall(HTTP.formvalue, "upload")
if upload then
	local validate = (upload_type == "editor" or upload_type == "config") and validate_upload
	local failure = upload:finish(parsed, validate)
	if failure then
		upload_error = upload_error or translate("upload file error.")
	elseif upload_type ~= "editor" then
		if upload_type == "config" then
			CHIF = "1"
			default_config_set(upload_name)
		end
		o.value = translate("File saved to") .. ' "' .. upload_dirs[upload_type] .. '"'
	end
elseif not parsed then
	upload_error = translate("upload file error.")
end
if backup_file then
	if fd then fd:close(); fd = nil end
	if parsed and backup_complete and not backup_error and backup_size > 0
		and fs.stat(backup_file, "size") == backup_size and fs.restore_backup(backup_file) then
		o.value = translate("Backup File Restore Successful!")
	else
		upload_error = translate("Backup File Restore Failed!")
	end
	fs.unlink(backup_file)
end
if upload_error then
	o.value = upload_error
elseif submitted and not o.value then
	o.value = translate("No Specify Upload File")
end

-- listdir sorts the visible names and never returns nil; a failing stat only skips that row
local e,a={}
local current_config_path = fs.uci_get_config("config", "config_path")
local row = 0
for _,name in ipairs(fs.listdir("/etc/openclash/config/")) do
a=fs.stat("/etc/openclash/config/"..name)
if a then
row = row + 1
e[row]={}
e[row].name=name
e[row].mtime=os.date("%Y-%m-%d %H:%M:%S",a.mtime)
if current_config_path and string.sub(current_config_path, 23, -1) == name then
	e[row].state="Enabled"
else
	e[row].state="Disabled"
end
e[row].size=fs.filesize(a.size)
e[row].remove=0
end
end

form=SimpleForm("config_file_list",translate("Config File List"))
form.reset=false
form.submit=false
tb=form:section(Table,e)
st=tb:option(DummyValue,"state",translate("State"))
nm=tb:option(DummyValue,"name",translate("Config Alias"))
sb=tb:option(DummyValue,"name",translate("Subscription Info"))
mt=tb:option(DummyValue,"mtime",translate("Update Time"))
sz=tb:option(DummyValue,"size",translate("Size"))
st.template="openclash/cfg_check"
sb.template="openclash/sub_info_show"

local btnapply = tb:option(Button, "apply", translate("Actions"))
btnapply.template = "openclash/config_actions"
btnapply.render = function(self, section, scope)
	if not e[section] then return end
	scope = scope or {}
	scope.config_name = e[section].name
	scope.is_yaml = fs.isfile("/etc/openclash/config/" .. e[section].name)
	scope.has_running = NXFS.access("/etc/openclash/" .. e[section].name)
	scope.config_script = not self.script_rendered
	self.script_rendered = true
	Button.render(self, section, scope)
end
btnapply.inputstyle = "apply"
btnapply.write = function(self, t)
	if not e[t] then return end
	local action = self.map:formvalue("cbid." .. self.map.config .. "." .. t .. ".actions")

	if action == "switch" then
		local saved, message = fs.save_config_selection(uci, "/etc/openclash/config/" .. e[t].name)
		if not saved then return self:add_error(t, "invalid", message) end
		HTTP.redirect(DISP.build_url("admin", "services", "openclash", "config"))
	elseif action == "edit" then
		local file_path = "/etc/openclash/config/" .. fs.basename(e[t].name)
		HTTP.redirect(DISP.build_url("admin", "services", "openclash", "other-file-edit", "config") .. "?file=" .. HTTP.urlencode(file_path))
	elseif action == "servers_manage" then
		local file_path = "/etc/openclash/config/" .. fs.basename(e[t].name)
		HTTP.redirect(DISP.build_url("admin", "services", "openclash", "servers") .. "?file=" .. HTTP.urlencode(file_path))
	elseif action == "copy" then
		local copy_stem, copy_ext = e[t].name:match("^(.*)(%.[^./]+)$")
		if not copy_stem then copy_stem, copy_ext = e[t].name, ".yaml" end
		local num = 1
		while true do
			num = num + 1
			local copy_name = copy_stem .. "(" .. num .. ")" .. copy_ext
			if not fs.isfile("/etc/openclash/config/" .. copy_name) then
				fs.copy("/etc/openclash/config/" .. e[t].name, "/etc/openclash/config/" .. copy_name)
				break
			end
		end
		HTTP.redirect(DISP.build_url("admin", "services", "openclash", "config"))
	elseif action == "download" then
		local sPath, sFile, fd, block
		sPath = "/etc/openclash/config/"..e[t].name
		sFile = NXFS.basename(sPath)
		if fs.isdirectory(sPath) then
			fd = io.popen('tar -C %s -cz .' % {UTIL.shellquote(sPath)}, "r")
			sFile = sFile .. ".tar.gz"
		else
			fd = nixio.open(sPath, "r")
		end
		if not fd then return end
		HTTP.header('Content-Disposition', 'attachment; filename="%s"' % {sFile})
		HTTP.prepare_content("application/octet-stream")
		while true do
			block = fd:read(nixio.const.buffersize)
			if (not block) or (#block == 0) then break end
			HTTP.write(block)
		end
		fd:close()
		HTTP.close()
	elseif action == "download_run" then
		local sPath, sFile, fd, block
		sPath = "/etc/openclash/"..e[t].name
		sFile = NXFS.basename(sPath)
		if fs.isdirectory(sPath) then
			fd = io.popen('tar -C %s -cz .' % {UTIL.shellquote(sPath)}, "r")
			sFile = sFile .. ".tar.gz"
		else
			fd = nixio.open(sPath, "r")
		end
		if not fd then return end
		HTTP.header('Content-Disposition', 'attachment; filename="%s"' % {sFile})
		HTTP.prepare_content("application/octet-stream")
		while true do
			block = fd:read(nixio.const.buffersize)
			if (not block) or (#block == 0) then break end
			HTTP.write(block)
		end
		fd:close()
		HTTP.close()
	elseif action == "remove" then
		local file_name = fs.basename(e[t].name)
		if not fs.with_config_lock(function() return remove_config(file_name) end) then
			return self:add_error(t, "invalid", translate("Failed to save"))
		end
		table.remove(e,t)
		HTTP.redirect(DISP.build_url("admin", "services", "openclash","config"))
	end
end

p = SimpleForm("provider_file_manage",translate("Provider File Manage"))
p.reset = false
p.submit = false

local provider_manage = {
	{proxy_mg, rule_mg}
}

promg = p:section(Table, provider_manage)

o = promg:option(Button, "proxy_mg", " ")
o.inputtitle = translate("Proxy Provider File List")
o.inputstyle = "reload"
o.write = function()
	HTTP.redirect(DISP.build_url("admin", "services", "openclash", "proxy-providers-file-manage"))
end

o = promg:option(Button, "rule_mg", " ")
o.inputtitle = translate("Rule Providers File List")
o.inputstyle = "reload"
o.write = function()
	HTTP.redirect(DISP.build_url("admin", "services", "openclash", "rule-providers-file-manage"))
end

m = SimpleForm("openclash",translate("Config File Edit"))
m.reset = false
m.submit = false

local tab = {
	{user, default}
}

s = m:section(Table, tab)
s.anonymous = true
s.addremove = false

local dconf = "/usr/share/openclash/res/default.yaml"
local conf_name = fs.basename(conf)
if not conf_name then conf_name = "config.yaml"  end
local sconf = "/etc/openclash/"..conf_name

s.description = align_mid..translate("Current Config")..": "..font_green..bold_on..conf_name..bold_off..font_off..align_mid_off

sev = s:option(TextValue, "user")
---sev.description = align_mid..translate("Modify Your Config file:").." "..font_green..bold_on..conf_name..bold_off..font_off.." "..translate("Here, Except The Settings That Were Taken Over")..align_mid_off
sev.rows = 40
sev.wrap = "off"
sev.cfgvalue = function(self, section)
	return fs.readfile(conf) or fs.readfile(dconf) or ""
end
sev.write = function(self, section, value)
	if CHIF == "1" or not value then return end
	if value == "oc-editor-streamed" then
		if upload_type ~= "editor" then upload_error = translate("Failed to save") end
	elseif not upload_error and not upload then
		value = value:gsub("\r\n?", "\n")
		if value == fs.readfile(conf) then return end
		upload_type = "editor"
		local staged = fs.stage_upload(conf)
		if staged then
			staged:write(value, true)
			local failure = staged:finish(true, validate_upload)
			if failure then upload_error = upload_error or translate("Failed to save") end
		else
			upload_error = translate("Failed to save")
		end
	end
	if upload_error then return self:add_error(section, "invalid", upload_error) end
end

def = s:option(TextValue, "default")
if fs.isfile(sconf) then
	---def.description = align_mid..translate("Config File Edited By OpenClash For Running")..align_mid_off
else
	---def.description = align_mid..translate("Default Config File With Correct Template")..align_mid_off
end
def.rows = 40
def.wrap = "off"
def.readonly = true
def.cfgvalue = function(self, section)
	return fs.readfile(sconf) or fs.readfile(dconf) or ""
end
def.write = function(self, section, value)
end

local t = {
	{Commit, Create, Apply}
}

a = m:section(Table, t)

o = a:option(Button, "Commit", " ")
o.inputtitle = translate("Commit Settings")
o.inputstyle = "apply"
o.write = function(self, section)
	if upload_error then return self:add_error(section, "invalid", upload_error) end
	uci:commit("openclash")
end

o = a:option(DummyValue, "Create", " ")
o.rawhtml = true
o.template = "openclash/input_file_name"
o.value = "/etc/openclash/config/"

o = a:option(Button, "Apply", " ")
o.inputtitle = translate("Apply Settings")
o.inputstyle = "apply"
o.write = function(self, section)
	if upload_error then return self:add_error(section, "invalid", upload_error) end
	-- Validate the editor's effective path without persisting an overwrite as the selection.
	local selection
	if current_config_path and current_config_path ~= "" then
		local valid, message = fs.validate_config_file(conf)
		if not valid then return self:add_error(section, "invalid", message) end
	elseif fs.isfile(conf) then
		-- Without a selection the service would start the first file in the directory.
		selection = conf
	end
	local saved, message = fs.save_config_selection(uci, selection, "1")
	if not saved then return self:add_error(section, "invalid", message) end
	SYS.call("/etc/init.d/openclash restart >/dev/null 2>&1 &")
	HTTP.redirect(DISP.build_url("admin", "services", "openclash"))
end

m:append(Template("openclash/config_merge_editor"))
m:append(Template("openclash/config_upload"))

local render_children = ful.render_children
ful.render_children = function(self, ...)
	fs.render_page_head()
	render_children(self, ...)
end

return ful , form , p , m
