local HTTP = require "luci.http"
local fs = require "luci.openclash"
local DISP = require "luci.dispatcher"
local file_path = fs.get_file_path_from_request(true)

if not file_path then
	HTTP.redirect(DISP.build_url("admin", "services", "openclash", "%s") % arg[1])
	return
end

local upload, failure
local function validate(stage)
	if file_path:match("^/etc/openclash/config/[^/]+$") then
		return fs.prepare_config_edit(file_path, stage)
	end
end

HTTP.setfilehandler(function(meta, chunk, eof)
	if failure or not meta or meta.name ~= "oc_editor_content" then return end
	if not upload then upload, failure = fs.stage_upload(file_path) end
	if upload then upload:write(chunk, eof) end
end)
local parsed = pcall(HTTP.formvalue, "oc_editor_content")
if upload then failure = upload:finish(parsed, validate) end
if not parsed then failure = true end

m = Map("openclash", translate("File Edit"))
m.pageaction = false
m.redirect = DISP.build_url("admin", "services", "openclash", "other-file-edit", "%s") % arg[1].."?file="..HTTP.urlencode(file_path)
s = m:section(TypedSection, "openclash")
s.anonymous = true
s.addremove=false

o = s:option(TextValue, "edit_file")
o.rows = 50
o.wrap = "off"

function o.write(self, section, value)
	if value == "oc-editor-streamed" then
		if not upload then failure = true end
	elseif value and not upload and not failure then
		value = value:gsub("\r\n?", "\n")
		if value == fs.readfile(file_path) then return true end
		local staged = fs.stage_upload(file_path)
		if staged then
			staged:write(value, true)
			failure = staged:finish(true, validate)
		else
			failure = true
		end
	end
	if failure then return self:add_error(section, "invalid", translate("Failed to save")) end
	return true
end

function o.cfgvalue(self, section)
	return fs.readfile(file_path) or ""
end

local t = {
	{Commit, Back}
}

a = m:section(Table, t)

o = a:option(Button, "Commit", " ")
o.inputtitle = translate("Commit Settings")
o.inputstyle = "apply"
o.write = function(self, section)
	if failure then return self:add_error(section, "invalid", translate("Failed to save")) end
	HTTP.redirect(m.redirect)
end

o = a:option(Button,"Back", " ")
o.inputtitle = translate("Back Settings")
o.inputstyle = "reset"
o.write = function()
	HTTP.redirect(DISP.build_url("admin", "services", "openclash", "%s") % arg[1])
end

m:append(Template("openclash/config_editor"))
return m