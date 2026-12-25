
local m, s, o
local openclash = "openclash"
local uci = luci.model.uci.cursor()
local fs = require "luci.openclash"
local sys = require "luci.sys"
local UTIL = require "luci.util"
local json = require "luci.jsonc"
local HTTP = require "luci.http"
local DISP = require "luci.dispatcher"
local sid = arg[1]
local age_values = {}
local save_subscription
local profiles = require "luci.openclash_profiles"
local file_path = HTTP.formvalue("file", true)
local unified = file_path ~= nil
local profile = unified and profiles.find(file_path, fs, uci)
local source_content, stream, stream_complete, stream_error, commit_requested, apply_requested
if unified then
	if not profile or profile.ambiguous then
		HTTP.status(409, "Conflicting or invalid configuration")
		return
	end
	sid = profile.sid
	HTTP.setfilehandler(function(meta, chunk, eof)
		if not meta or meta.name ~= "oc_editor_content" then return end
		if not profile.editable or stream_complete then stream_error = true; return end
		if not stream and chunk then stream = io.tmpfile() end
		if not stream then stream_error = true; return end
		if chunk and not stream:write(chunk) then stream_error = true end
		if eof then
			stream_complete = true
			if not stream:flush() then stream_error = true end
		end
	end)
end

local backend_version_status = [[
<div class="oc">
	<div id="subconverter-version-status-cbi" class="subconverter-version-status" data-state="idle" hidden>
		<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M5 4h14a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z"/><path d="M5 14h14a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-2a2 2 0 0 1 2-2Z"/><path d="M7 7h.01M7 17h.01"/></svg>
		<span class="subconverter-version-label"></span>
		<span class="subconverter-version-text"></span>
	</div>
</div>
]]



m = Map(openclash, translate("Config Subscribe Edit"))
m.pageaction = false
m.redirect = DISP.build_url("admin/services/openclash/config")
if unified then
	m.title = profile.name
	m.description = ""
	m.redirect = DISP.build_url("admin/services/openclash/config-edit") .. "?file=" .. HTTP.urlencode(file_path)
end
if not unified and (not sid or m.uci:get(openclash, sid) ~= "config_subscribe") then
	HTTP.redirect(m.redirect)
	return
end
if not unified then
	for _, row in ipairs(profiles.list(fs, m.uci)) do
		for _, subscription in ipairs(row.subscriptions) do
			if subscription == sid then
				HTTP.redirect(DISP.build_url("admin", "services", "openclash", "config-edit") .. "?file=" .. HTTP.urlencode(row.path))
				return
			end
		end
	end
	HTTP.redirect(DISP.build_url("admin", "services", "openclash", "config"))
	return
end

-- [[ Config Subscribe Setting ]]--
if profile.remote then
s = m:section(NamedSection, sid, "config_subscribe")
s.anonymous = true
s.addremove = false

---- name
o = s:option(Value, "name", translate("Config Alias"))
o.description = translate("Name For Distinguishing")
o.placeholder = translate("config")
o.rmempty = true
if unified then
	o.readonly = true
	o.cfgvalue = function() return profile.name end
	o.description = nil
	o.write = function() end
	o.remove = function() end
end
function o.validate(self, value)
	if value and value ~= "" and not fs.is_safe_filename(value) then
		return nil
	end
	return value
end

---- address
o = s:option(Value, "address", translate("Subscribe Address"))
o.template = "cbi/tvalue"
o.rows = 4
o.size = nil
o.wrap = "off"
o.description = translate("SS/SSR/Vmess or Other Link And Subscription Address is Supported When Online Subscription Conversion is Enabled, Multiple Links Should be One Per Line or Separated By |")
o.placeholder = translate("Not Null")
o.rmempty = false
function o.validate(self, value)
	if value then
		value = value:gsub("\r\n?", "\n")
		value = value:gsub("%c*$", "")
	end
	return value
end

---- UA
o = s:option(Value, "sub_ua", "User-Agent")
local sub_ua_preset_list = fs.sub_ua_presets()
o.default = sub_ua_preset_list[1] or "auto"
o.description = translate("Subscription download User-Agent. Default:").." "..o.default..". "..translate("Auto combines all preset UAs first, then tries each in order. Presets and Custom use a fixed UA.")
for _, value in ipairs(sub_ua_preset_list) do
        if value == "auto" then
                o:value(value, translate("Auto"))
        else
                o:value(value)
        end
end
o.rmempty = true

---- automatic update participation
o = s:option(ListValue, "auto_update", translate("Auto Update"))
o:value("1", translate("Yes"))
o:value("0", translate("No"))
o.default, o.rmempty = "0", false
o.cfgvalue = function() return profile.automatic and "1" or "0" end
local schedule_keys = {"config_auto_update_mode", "config_update_week_time", "auto_update_time", "config_update_interval"}
local overrides = {}
for _, key in ipairs(schedule_keys) do
	local value = m.uci:get(openclash, sid, key)
	if value ~= nil and value ~= "" then overrides[#overrides + 1] = key .. "=" .. value end
end
if #overrides > 0 then
	o.description = translate("Existing subscription frequency overrides take precedence over the global frequency:") .. " " .. table.concat(overrides, ", ")
end

---- subconverter
o = s:option(Flag, "sub_convert", translate("Subscribe Convert Online"))
o.description = translate("Convert Subscribe Online With Template")
o.default = 0

---- Convert Address
o = s:option(Value, "convert_address", translate("Convert Address"))
o.rmempty = true
o.description = backend_version_status..'<div class="oc-warn-strip"><svg viewBox="0 0 24 24" width="14" height="14"><path d="M12 3 2 20h20ZM12 10v4m0 3h.01" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg><span>'..translate("Note: There is A Risk of Privacy Leakage in Online Convert")..'</span></div>'
o:depends("sub_convert", "1")
o:value("https://api.asailor.org/sub", translate("api.asailor.org"))
o:value("https://api.wcc.best/sub", translate("api.wcc.best"))
o.default = "https://api.asailor.org/sub"
o.placeholder = "https://api.asailor.org/sub"

---- Template
o = s:option(ListValue, "template", translate("Template Name"))
o.rmempty = true
o:depends("sub_convert", "1")
file = io.open("/usr/share/openclash/res/sub_ini.list", "r");
for l in file:lines() do
	if l ~= "" then
		o:value(l:match("^([^,]*)"))
	end
end
file:close()
o:value("", translate("Default Template"))
o:value("0", translate("Custom Template"))

---- Custom Template
o = s:option(Value, "custom_template_url", translate("Custom Template URL"))
o.rmempty = true
o.placeholder = translate("Optional")
o.description = translate("Leave this field blank to use subconverter's default configuration")
o.datatype = "or(host, string)"
o:depends("template", "0")

---- emoji
o = s:option(ListValue, "emoji", translate("Emoji"))
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- udp
o = s:option(ListValue, "udp", translate("UDP Enable"))
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- skip-cert-verify
o = s:option(ListValue, "skip_cert_verify", translate("skip-cert-verify"))
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "true"
o:depends("sub_convert", "1")

---- sort
o = s:option(ListValue, "sort", translate("Sort"))
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- node type
o = s:option(ListValue, "node_type", translate("Append Node Type"))
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- rule provider
o = s:option(ListValue, "rule_provider", translate("Use Rule Provider"))
o.description = translate("Note: Please Make Sure Backend Service Supports This Feature")
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- custom params
o = s:option(DynamicList, "custom_params", translate("Custom Params"))
o.description = translate("eg: \"rename=match@replace\" , \"rename=\\s+([2-9])[xX]@ (HIGH:$1)\"")
o.rmempty = false
o:depends("sub_convert", "1")

---- Node Filtering
o = s:option(Flag, "keyword_option", translate("Node Filtering"))
o.description = translate("Show node filter options")
o.default = 0

---- key
o = s:option(DynamicList, "keyword", translate("Keyword Match"))
o.description = translate("eg: hk or tw&bgp")
o.rmempty = true
o:depends("keyword_option", "1")

---- exkey
o = s:option(DynamicList, "ex_keyword", translate("Exclude Keyword Match"))
o.description = translate("eg: hk or tw&bgp")
o.rmempty = true
o:depends("keyword_option", "1")

---- de_exkey
o = s:option(MultiValue, "de_ex_keyword", translate("Exclude Keyword Match Default"))
o.rmempty = true
o:depends("keyword_option", "1")
o:value(translate("Expire"))
o:value(translate("Traffic"))
o:value(translate("Plan"))
o:value(translate("Official"))


---- Advanced Options
o = s:option(Flag, "ad_option", translate("Advanced Options"))
o.description = translate("Show more subscription options")
o.default = 0

---- Custom Headers
o = s:option(DynamicList, "sub_headers", translate("Custom Headers"))
o.description = translate("Custom HTTP request headers, one per line, format: Header-Name: value")
o.rmempty = true
o.placeholder = "x-hwid: my-device-id"
o:depends("ad_option", "1")

local function age_field(option, key)
	function option.cfgvalue(self, section)
		local name = m.uci:get(openclash, section, "name") or section
		local keys = fs.get_age_keys(name, m.uci)
		return keys[key] or ""
	end
	function option.write(self, section, value)
		age_values[key] = value
	end
	function option.remove(self, section)
		age_values[key] = ""
	end
end

save_subscription = function()
	local name = m.uci:get(openclash, sid, "name") or sid
	if not fs.is_safe_filename(name) then return false end
	local current, err = fs.get_age_keys(name, m.uci)
	if err then return false end
	if current.hidden or not next(age_values) then
		return fs.commit_config_change(m.uci, function() return true end, sid)
	end
	local secret = age_values.secret or current.secret
	local public = age_values.public or current.public
	local proposed, failure = fs.validate_age_keys(secret, public, age_values.algo or current.algo)
	if failure then return false end
	return fs.change_age_keys(m.uci, name, proposed, current, nil, sid)
end

o = s:option(ListValue, "config_age_algo", translate("Age Key Type"))
o:depends("ad_option", "1")
o.description = translate("Age Encryption For Config, Click For More:").." ".."<a href='javascript:void(0)' onclick='javascript:return winOpen(\"https://wiki.metacubex.one/config/proxy-providers/?age-secret-key#age-secret-key\")'>"..translate("Age Encryption Introduce").."</a>"
o:value("keygen", "x25519")
o:value("pq", "PQ (mlkem768-x25519)")
o.rmempty = true
age_field(o, "algo")

o = s:option(Value, "config_age_secret", translate("Secret Key"))
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = "AGE-SECRET-KEY-..."
age_field(o, "secret")

o = s:option(Value, "config_age_public", translate("Public Key"))
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = "age..."
age_field(o, "public")

o = s:option(DummyValue, "_generate_age_btn", "")
o:depends("ad_option", "1")
o.template = "openclash/generate_age"
if unified then
	o = s:option(DummyValue, "_update", translate("Update Config"))
	o.cfgvalue = function() return profile.name end
	o.template = "openclash/update_config"
	o.confirm_overwrite = true
	o.reload_after_update = true
	o.no_restart = true
end

---- Dedicated Overwrite Module
o = s:option(Value, "sub_overwrite_url", translate("Dedicated Module"))
o.template = "openclash/sub_overwrite_url"
o.rows = 5
o.wrap = "off"
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = translate("One HTTP(S) link per line, e.g. https://example.com/mod#name=Name&ua=Clash")
o.description = translate("OpenClash modules are saved as-is. Clash links extract dns/hosts into a #!NAME YAML module; Surge, Stash, Shadowrocket, and Loon modules convert to [YAML]. Optional #name and #ua overrides; invalid content is rejected.")
function o.validate(self, value)
	if value then
		value = value:gsub("\r\n?", "\n")
		value = value:gsub("%c*$", "")
	end
	return value
end
end

if unified then
	local section = m:section(NamedSection, "config", "openclash", translate("Config File Edit"))
	section:tab("source", translate("Config File"))
	local runtime_stat = fs.stat("/etc/openclash/" .. profile.name)
	local has_running = profiles.running_name(fs, sys) == profile.name and runtime_stat and runtime_stat.type == "regular"
	if has_running then section:tab("running", translate("Running Config")) end
	o = section:taboption("source", profile.exists and TextValue or DummyValue, "_profile_source")
	o.rows, o.wrap, o.readonly = 30, "off", not profile.editable
	o.description = profile.automatic and profile.exists and translate("Disable automatic updates and save before editing this configuration") or ""
	o.cfgvalue = function() return profile.exists and (fs.readfile(file_path) or "") or translate("Configuration has not been downloaded") end
	o.write = function(self, section, value)
		if profile.editable and value and value ~= "oc-editor-streamed" then source_content = value:gsub("\r\n?", "\n") end
	end
	o.remove = function() end
	if has_running then
	o = section:taboption("running", TextValue, "_profile_running")
	o.rows, o.wrap, o.readonly = 30, "off", true
	o.cfgvalue = function() return fs.readfile("/etc/openclash/" .. profile.name) or "" end
	o.write = function() end
	o.remove = function() end
	end
end

local t = {
	{Commit, Back}
}
a = m:section(Table, t)

o = a:option(Button,"Commit", " ")
o.inputtitle = translate("Commit Settings")
o.inputstyle = "apply"
o.write = function()
	commit_requested = true
end

m.commit_handler = function(self)
	if not commit_requested then return end
	if stream then
		if not stream_complete then stream_error = true end
		if not stream_error then
			stream_error = not stream:seek("set")
			if not stream_error then
				source_content = stream:read("*a")
				stream_error = source_content == nil
			end
		end
		stream:close()
		stream = nil
	end

	local finish_source, overwrite_url, sub_name, sub_ua
	local subscription_saved
	local function save()
		local current = profiles.find(file_path, fs, luci.model.uci.cursor())
		if not current or current.ambiguous or current.sid ~= sid then return false end
		local schedule = sid and fs.config_subscribe_schedule(sid, m.uci)
		if profile.editable and source_content and (not schedule or schedule.auto_update ~= "1") and source_content ~= fs.readfile(file_path) then
			if not current.editable then return false end
			local upload = fs.stage_upload(file_path, true)
			if not upload then return false end
			upload:write(source_content, true)
			local failure
			failure, finish_source = upload:finish(true, function(stage)
				return fs.prepare_config_edit(file_path, stage)
			end, fs.install_file)
			if failure then return false end
		end

		if sid then
			sub_name = m.uci:get(openclash, sid, "name") or ""
			sub_ua = m.uci:get(openclash, sid, "sub_ua") or ""
			local sub_address = m.uci:get(openclash, sid, "address") or ""
			overwrite_url = m.uci:get(openclash, sid, "sub_overwrite_url") or ""
			if m.uci:get(openclash, sid, "ad_option") ~= "1" then
				overwrite_url = ""
				m.uci:delete(openclash, sid, "sub_overwrite_url")
			end
			m.uci:delete(openclash, sid, "sub_overwrite_option")
			if not save_subscription() then return false end
			subscription_saved = true
			fs.sync_sub_overwrite_modules(m.uci, {
				raw = overwrite_url,
				sub_name = sub_name,
				fallback_name = fs.resolve_sub_overwrite_name(sub_name, sub_address),
				config_path = fs.config_file_path(sub_name)
			})
			return m.uci:commit(openclash)
		end
		return fs.commit_config_change(m.uci, function() return true end)
	end
	local saved = not stream_error and fs.with_config_lock(function()
		local ok, result = pcall(save)
		if finish_source then finish_source(subscription_saved or (ok and result)) end
		return ok and result
	end)
	if not saved then
		if sid then m.uci:revert(openclash, sid) end
		self.message = translate("Failed to save")
		return
	end
	sys.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")
	if overwrite_url and #fs.parse_sub_overwrite_links(overwrite_url) > 0 and fs.access("/usr/share/openclash/openclash_sub_overwrite.sh") then
		sys.call(string.format("sh /usr/share/openclash/openclash_sub_overwrite.sh sync %s %s %s >/dev/null 2>&1",
			UTIL.shellquote(sid), UTIL.shellquote(sub_name), UTIL.shellquote(sub_ua)))
	end
	if apply_requested and profile.exists then
		local selected, message = fs.save_config_selection(m.uci, file_path, "1")
		if not selected then self.message = message; return end
		sys.call("/etc/init.d/openclash restart >/dev/null 2>&1 &")
	end
	HTTP.redirect(m.redirect)
end

if unified and profile.exists then
	o = a:option(Button, "Apply", " ")
	o.inputtitle, o.inputstyle = translate("Apply Settings"), "apply"
	o.write = function() commit_requested = true; apply_requested = true end
end

o = a:option(Button,"Back", " ")
o.inputtitle = translate("Back Settings")
o.inputstyle = "reset"
if unified then o.template = "openclash/config_back" end
o.write = function()
	if sid then m.uci:revert(openclash, sid) end
	HTTP.redirect(DISP.build_url("admin/services/openclash/config"))
end

local render_children = m.render_children
m.render_children = function(self, ...)
	fs.render_page_head()
	if unified then luci.template.render("openclash/config_resources") end
	render_children(self, ...)
end

if unified then
	local editor = Template("openclash/profile_editor")
	editor.profile_name = profile.name
	editor.profile_path = file_path
	m:append(editor)
end
m:append(Template("openclash/subconverter_version"))
return m
