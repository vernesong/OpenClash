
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
local age_section

local backend_version_status = [[
<div class="oc">
	<div id="subconverter-version-status-cbi" class="subconverter-version-status" data-state="idle" hidden>
		<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M5 4h14a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z"/><path d="M5 14h14a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-2a2 2 0 0 1 2-2Z"/><path d="M7 7h.01M7 17h.01"/></svg>
		<span class="subconverter-version-label"></span>
		<span class="subconverter-version-text"></span>
	</div>
</div>
]]

font_red = [[<b class="oc-txt-bad">]]
font_off = [[</b>]]
bold_on = [[<strong>]]
bold_off = [[</strong>]]


m = Map(openclash, translate("Config Subscribe Edit"))
m.pageaction = false
m.description=translate("Convert Subscribe function of Online is Supported By subconverter Written By tindy X") ..
"<br/>"..
"<br/>"..translate("Subconverter external configuration (subscription conversion template) Description: https://github.com/tindy2013/subconverter#external-configuration-file")..
"<br/>"..
"<br/>"..translate("If you need to customize the external configuration file (subscription conversion template), please write it according to the instructions, upload it to the accessible location of the external network, and fill in the address correctly when using it")..
"<br/>"..
"<br/>"..translate("If you have a recommended external configuration file (subscription conversion template), you can modify by following The file format of /usr/share/openclash/res/sub_ini.list and pr")
m.redirect = DISP.build_url("admin/services/openclash/config-subscribe")
if m.uci:get(openclash, sid) ~= "config_subscribe" then
	HTTP.redirect(m.redirect)
	return
end

-- [[ Config Subscribe Setting ]]--
s = m:section(NamedSection, sid, "config_subscribe")
s.anonymous = true
s.addremove = false

---- name
o = s:option(Value, "name", translate("Config Alias"))
o.description = font_red..bold_on..translate("Name For Distinguishing")..bold_off..font_off
o.placeholder = translate("config")
o.rmempty = true
function o.validate(self, value)
	if value and value ~= "" and not fs.is_safe_filename(value) then
		return nil
	end
	return value
end

---- address
o = s:option(Value, "address", translate("Subscribe Address"))
o.template = "cbi/tvalue"
o.rows = 10
o.wrap = "off"
o.description = font_red..bold_on..translate("SS/SSR/Vmess or Other Link And Subscription Address is Supported When Online Subscription Conversion is Enabled, Multiple Links Should be One Per Line or Separated By |")..bold_off..font_off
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
o.default = "clash-verge/v2.5.10"
o.description = font_red..bold_on..translate("Used for Downloading Subscriptions, Defaults to").." "..o.default..bold_off..font_off
o:value("clash-verge/v2.5.10")
o:value("clash.meta/1.19.33")
o:value("Clash")
o.rmempty = true

---- auto update
o = s:option(Flag, "auto_update", translate("Auto Update"))
o.description = translate("Auto Update Server subscription")
o.default = 0
o.rmempty = false
function o.cfgvalue(self, section)
	return fs.config_subscribe_schedule(section, m.uci).auto_update
end

---- update mode
o = s:option(ListValue, "config_auto_update_mode", translate("Update Mode"))
o:depends("auto_update", "1")
o:value("0", translate("Appointment Mode"))
o:value("1", translate("Loop Mode"))
o.default = "0"
o.rmempty = true
function o.cfgvalue(self, section)
	return fs.config_subscribe_schedule(section, m.uci).mode
end

---- update week time
o = s:option(ListValue, "config_update_week_time", translate("Update Time (Every Week)"))
o:depends("config_auto_update_mode", "0")
o:value("*", translate("Every Day"))
o:value("1", translate("Every Monday"))
o:value("2", translate("Every Tuesday"))
o:value("3", translate("Every Wednesday"))
o:value("4", translate("Every Thursday"))
o:value("5", translate("Every Friday"))
o:value("6", translate("Every Saturday"))
o:value("0", translate("Every Sunday"))
o.default = "1"
o.rmempty = true
function o.cfgvalue(self, section)
	return fs.config_subscribe_schedule(section, m.uci).week
end

---- update day time
o = s:option(ListValue, "auto_update_time", translate("Update time (every day)"))
o:depends("config_auto_update_mode", "0")
for t = 0,23 do
o:value(t, t..":00")
end
o.default = "0"
o.rmempty = true
function o.cfgvalue(self, section)
	return fs.config_subscribe_schedule(section, m.uci).hour
end

---- update interval
o = s:option(Value, "config_update_interval", translate("Update Interval(min)"))
o:depends("config_auto_update_mode", "1")
o.default = "60"
o.datatype = "and(uinteger, min(1), max(525600))"
o.rmempty = true
function o.cfgvalue(self, section)
	return fs.config_subscribe_schedule(section, m.uci).interval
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
o.description = font_red..bold_on..translate("Note: Please Make Sure Backend Service Supports This Feature")..bold_off..font_off
o.rmempty = false
o:value("false", translate("Disable"))
o:value("true", translate("Enable"))
o.default = "false"
o:depends("sub_convert", "1")

---- custom params
o = s:option(DynamicList, "custom_params", translate("Custom Params"))
o.description = font_red..bold_on..translate("eg: \"rename=match@replace\" , \"rename=\\s+([2-9])[xX]@ (HIGH:$1)\"")..bold_off..font_off
o.rmempty = false
o:depends("sub_convert", "1")

---- Node Filtering
o = s:option(Flag, "keyword_option", translate("Node Filtering"))
o.description = translate("Show node filter options")
o.default = 0

---- key
o = s:option(DynamicList, "keyword", font_red..bold_on..translate("Keyword Match")..bold_off..font_off)
o.description = font_red..bold_on..translate("eg: hk or tw&bgp")..bold_off..font_off
o.rmempty = true
o:depends("keyword_option", "1")

---- exkey
o = s:option(DynamicList, "ex_keyword", font_red..bold_on..translate("Exclude Keyword Match")..bold_off..font_off)
o.description = font_red..bold_on..translate("eg: hk or tw&bgp")..bold_off..font_off
o.rmempty = true
o:depends("keyword_option", "1")

---- de_exkey
o = s:option(MultiValue, "de_ex_keyword", font_red..bold_on..translate("Exclude Keyword Match Default")..bold_off..font_off)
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
o.description = font_red..bold_on..translate("Custom HTTP request headers, one per line, format: Header-Name: value")..bold_off..font_off
o.rmempty = true
o.placeholder = "x-hwid: my-device-id"
o:depends("ad_option", "1")

o = s:option(ListValue, "config_age_algo", translate("Age Key Type"))
o:depends("ad_option", "1")
o.description = font_red..bold_on..translate("Age Encryption For Config, Click For More:")..bold_off..font_off.." ".."<a href='javascript:void(0)' onclick='javascript:return winOpen(\"https://wiki.metacubex.one/config/proxy-providers/?age-secret-key#age-secret-key\")'>"..translate("Age Encryption Introduce").."</a>"
o:value("keygen", "x25519")
o:value("pq", "PQ (mlkem768-x25519)")
o.rmempty = true
function o.cfgvalue(self, section)
	local name = m.uci:get(openclash, section, "name") or section
	local v = ""
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			v = s.algo or ""
			age_section = s['.name']
			return false
		end
	end)
	return v
end
function o.write(self, section, value)
	local name = m.uci:get(openclash, section, "name") or section
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			age_section = s['.name']
			return false
		end
	end)
	if not age_section and value and value ~= "" then
		age_section = m.uci:add(openclash, "config_age_secret")
		if age_section then m.uci:set(openclash, age_section, "name", name) end
	end
	if age_section then
		if value and value ~= "" then
			m.uci:set(openclash, age_section, "algo", value)
		else
			m.uci:delete(openclash, age_section, "algo")
		end
	end
end
function o.remove(self, section)
	self:write(section, "")
end

o = s:option(Value, "config_age_secret", translate("Secret Key"))
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = "AGE-SECRET-KEY-..."
function o.cfgvalue(self, section)
	local name = m.uci:get(openclash, section, "name") or section
	local v = ""
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			v = s.secret or ""
			age_section = s['.name']
			return false
		end
	end)
	return v
end
function o.write(self, section, value)
	local name = m.uci:get(openclash, section, "name") or section
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			age_section = s['.name']
			return false
		end
	end)
	if not age_section and value and value ~= "" then
		age_section = m.uci:add(openclash, "config_age_secret")
		if age_section then m.uci:set(openclash, age_section, "name", name) end
	end
	if age_section then
		if value and value ~= "" then
			m.uci:set(openclash, age_section, "secret", value)
		else
			m.uci:delete(openclash, age_section, "secret")
		end
	end
end
function o.remove(self, section)
	self:write(section, "")
end

o = s:option(Value, "config_age_public", translate("Public Key"))
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = "age..."
function o.cfgvalue(self, section)
	local name = m.uci:get(openclash, section, "name") or section
	local v = ""
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			v = s.public or ""
			age_section = s['.name']
			return false
		end
	end)
	return v
end
function o.write(self, section, value)
	local name = m.uci:get(openclash, section, "name") or section
	m.uci:foreach(openclash, "config_age_secret", function(s)
		if s.name == name then
			age_section = s['.name']
			return false
		end
	end)
	if not age_section and value and value ~= "" then
		age_section = m.uci:add(openclash, "config_age_secret")
		if age_section then m.uci:set(openclash, age_section, "name", name) end
	end
	if age_section then
		if value and value ~= "" then
			m.uci:set(openclash, age_section, "public", value)
		else
			m.uci:delete(openclash, age_section, "public")
		end
	end
end
function o.remove(self, section)
	self:write(section, "")
end

o = s:option(DummyValue, "_generate_age_btn", "")
o:depends("ad_option", "1")
o.template = "openclash/generate_age"

---- Dedicated Overwrite Module
o = s:option(Value, "sub_overwrite_url", translate("Create Dedicated Module"))
o.template = "openclash/sub_overwrite_url"
o.rows = 5
o.wrap = "off"
o.rmempty = true
o:depends("ad_option", "1")
o.placeholder = translate("One HTTP(S) link per line, optionally with #name=<name>&ua=<User-Agent>. Standard module links are stored as-is; subscription links become a YAML module containing dns and hosts")
o.description = font_red..bold_on..translate("Standard module links are downloaded and saved unchanged as overwrite modules. Subscription links are parsed as Clash configurations; their dns and hosts entries are written to a YAML overwrite module with a #!NAME header. #name sets the module name, #ua sets the download User-Agent")..bold_off..font_off
function o.validate(self, value)
	if value then
		value = value:gsub("\r\n?", "\n")
		value = value:gsub("%c*$", "")
	end
	return value
end

local t = {
	{Commit, Back}
}
a = m:section(Table, t)

o = a:option(Button,"Commit", " ")
o.inputtitle = translate("Commit Settings")
o.inputstyle = "apply"
o.write = function()
	local to_delete = {}
	m.uci:foreach(openclash, "config_age_secret", function(s)
		local sec = m.uci:get(openclash, s['.name'], "secret") or ""
		if sec == "" or sec == nil then
			table.insert(to_delete, { sid = s['.name'], name = s.name or "" })
		end
	end)
	-- Before removing the age keys, decrypt each affected config file so it
	-- stays readable after the keys are gone. The field writes above have
	-- already dropped the secret in the working cursor, so read the previous
	-- value from a fresh cursor (the change is not committed to disk yet).
	local old_uci = luci.model.uci.cursor()
	for _, d in ipairs(to_delete) do
		local old_secret = old_uci:get(openclash, d.sid, "secret") or ""
		local can_delete = true
		if old_secret ~= "" and d.name and d.name ~= "" then
			local config_paths = {
				"/etc/openclash/config/" .. d.name .. ".yaml",
				"/etc/openclash/" .. d.name .. ".yaml",
			}
			for _, config_path in ipairs(config_paths) do
				if fs.access(config_path) then
					local fp = io.open(config_path, "rb")
					if fp then
						local content = fp:read("*a")
						fp:close()
						if content and content:find("BEGIN AGE ENCRYPTED FILE", 1, true) then
							local plain = fs.age_decrypt(old_secret, content)
							if plain and plain ~= "" then
								local fo = io.open(config_path, "wb")
								if fo then
									fo:write(plain)
									fo:close()
								end
							else
								can_delete = false
							end
						end
					end
				end
			end
		end
		if can_delete then
			m.uci:delete(openclash, d.sid)
		end
	end
	local ad_option = m.uci:get(openclash, sid, "ad_option") or "0"
	local sub_name = m.uci:get(openclash, sid, "name") or ""
	local sub_address = m.uci:get(openclash, sid, "address") or ""
	local sub_overwrite_url = m.uci:get(openclash, sid, "sub_overwrite_url") or ""
	local sub_ua = m.uci:get(openclash, sid, "sub_ua") or ""
	if ad_option ~= "1" then
		sub_overwrite_url = ""
		m.uci:delete(openclash, sid, "sub_overwrite_url")
	end
	m.uci:delete(openclash, sid, "sub_overwrite_option")
	fs.sync_sub_overwrite_modules(m.uci, {
		raw = sub_overwrite_url,
		sub_name = sub_name,
		fallback_name = fs.resolve_sub_overwrite_name(sub_name, sub_address),
		config_path = fs.config_file_path(sub_name)
	})
	m.uci:commit(openclash)
	sys.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")
	if ad_option == "1" and #fs.parse_sub_overwrite_links(sub_overwrite_url) > 0 and fs.access("/usr/share/openclash/openclash_sub_overwrite.sh") then
		sys.call(string.format("sh /usr/share/openclash/openclash_sub_overwrite.sh sync %s %s %s >/dev/null 2>&1",
			UTIL.shellquote(sid), UTIL.shellquote(sub_name), UTIL.shellquote(sub_ua)))
	end
	HTTP.redirect(m.redirect)
end

o = a:option(Button,"Back", " ")
o.inputtitle = translate("Back Settings")
o.inputstyle = "reset"
o.write = function()
	m.uci:revert(openclash, sid)
	if age_section then
		m.uci:revert(openclash, age_section)
	end
	HTTP.redirect(m.redirect)
end

local render_children = m.render_children
m.render_children = function(self, ...)
	fs.render_page_head()
	render_children(self, ...)
end

m:append(Template("openclash/subconverter_version"))
return m
