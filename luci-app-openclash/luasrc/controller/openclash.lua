module("luci.controller.openclash", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/openclash") then
		return
	end

	local page

	page = entry({"admin", "services", "openclash"}, alias("admin", "services", "openclash", "client"), _("OpenClash"), 50)
	page.dependent = true
	page.acl_depends = { "luci-app-openclash" }
	entry({"admin", "services", "openclash", "client"},form("openclash/client"),_("Overviews"), 20).leaf = true
	entry({"admin", "services", "openclash", "conn_status"},call("action_conn_status")).leaf=true
	entry({"admin", "services", "openclash", "status"},call("action_status")).leaf=true
	entry({"admin", "services", "openclash", "translate_js"},call("action_translate_js")).leaf=true
	entry({"admin", "services", "openclash", "translate_lmo"},call("action_translate_lmo")).leaf=true
	entry({"admin", "services", "openclash", "startlog"},call("action_start")).leaf=true
	entry({"admin", "services", "openclash", "refresh_log"},call("action_refresh_log"))
	entry({"admin", "services", "openclash", "del_log"},call("action_del_log"))
	entry({"admin", "services", "openclash", "del_start_log"},call("action_del_start_log"))
	entry({"admin", "services", "openclash", "close_all_connection"},call("action_close_all_connection"))
	entry({"admin", "services", "openclash", "clients_ac"}, call("action_clients_ac"))
	entry({"admin", "services", "openclash", "clients_stats"}, call("action_clients_stats"))
	entry({"admin", "services", "openclash", "clients_set"}, call("action_clients_set"))
	entry({"admin", "services", "openclash", "clients_meta"}, call("action_clients_meta"))
	entry({"admin", "services", "openclash", "clients_dns_switch"}, call("action_clients_dns_switch"))
	entry({"admin", "services", "openclash", "reload_firewall"},call("action_reload_firewall"))
	entry({"admin", "services", "openclash", "save_corever_branch"},call("action_save_corever_branch"))
	entry({"admin", "services", "openclash", "update"},call("action_update"))
	entry({"admin", "services", "openclash", "last_version"},call("action_last_version"))
	entry({"admin", "services", "openclash", "opupdate"},call("action_opupdate"))
	entry({"admin", "services", "openclash", "coreupdate"},call("action_coreupdate"))
	entry({"admin", "services", "openclash", "flush_dns_cache"}, call("action_flush_dns_cache"))
	entry({"admin", "services", "openclash", "flush_smart_cache"}, call("action_flush_smart_cache"))
	entry({"admin", "services", "openclash", "update_config"}, call("action_update_config"))
	entry({"admin", "services", "openclash", "download_rule"}, call("action_download_rule"))
	entry({"admin", "services", "openclash", "restore"}, call("action_restore_config"))
	entry({"admin", "services", "openclash", "backup"}, call("action_backup"))
	entry({"admin", "services", "openclash", "backup_ex_core"}, call("action_backup_ex_core"))
	entry({"admin", "services", "openclash", "backup_only_core"}, call("action_backup_only_core"))
	entry({"admin", "services", "openclash", "backup_only_config"}, call("action_backup_only_config"))
	entry({"admin", "services", "openclash", "backup_only_rule"}, call("action_backup_only_rule"))
	entry({"admin", "services", "openclash", "backup_only_proxy"}, call("action_backup_only_proxy"))
	entry({"admin", "services", "openclash", "remove_all_core"}, call("action_remove_all_core"))
	entry({"admin", "services", "openclash", "one_key_update"}, call("action_one_key_update"))
	entry({"admin", "services", "openclash", "one_key_update_check"}, call("action_one_key_update_check"))
	entry({"admin", "services", "openclash", "switch_mode"}, call("action_switch_mode"))
	entry({"admin", "services", "openclash", "op_mode"}, call("action_op_mode"))
	entry({"admin", "services", "openclash", "sub_info_get"}, call("sub_info_get"))
	entry({"admin", "services", "openclash", "config_name"}, call("action_config_name"))
	entry({"admin", "services", "openclash", "switch_config"}, call("action_switch_config"))
	entry({"admin", "services", "openclash", "toolbar_show"}, call("action_toolbar_show"))
	entry({"admin", "services", "openclash", "toolbar_show_sys"}, call("action_toolbar_show_sys"))
	entry({"admin", "services", "openclash", "diag_connection"}, call("action_diag_connection"))
	entry({"admin", "services", "openclash", "diag_dns"}, call("action_diag_dns"))
	entry({"admin", "services", "openclash", "gen_debug_logs"}, call("action_gen_debug_logs"))
	entry({"admin", "services", "openclash", "get_debug_logs"}, call("action_get_debug_logs"))
	entry({"admin", "services", "openclash", "log_level"}, call("action_log_level"))
	entry({"admin", "services", "openclash", "switch_log"}, call("action_switch_log"))
	entry({"admin", "services", "openclash", "rule_mode"}, call("action_rule_mode"))
	entry({"admin", "services", "openclash", "switch_rule_mode"}, call("action_switch_rule_mode"))
	entry({"admin", "services", "openclash", "switch_run_mode"}, call("action_switch_run_mode"))
	entry({"admin", "services", "openclash", "dashboard_type"}, call("action_dashboard_type"))
	entry({"admin", "services", "openclash", "switch_dashboard"}, call("action_switch_dashboard"))
	entry({"admin", "services", "openclash", "delete_dashboard"}, call("action_delete_dashboard"))
	entry({"admin", "services", "openclash", "default_dashboard"}, call("action_default_dashboard"))
	entry({"admin", "services", "openclash", "get_run_mode"}, call("action_get_run_mode"))
	entry({"admin", "services", "openclash", "create_file"}, call("create_file"))
	entry({"admin", "services", "openclash", "rename_file"}, call("rename_file"))
	entry({"admin", "services", "openclash", "manual_stream_unlock_test"}, call("manual_stream_unlock_test"))
	entry({"admin", "services", "openclash", "all_proxies_stream_test"}, call("all_proxies_stream_test"))
	entry({"admin", "services", "openclash", "set_subinfo_url"}, call("set_subinfo_url"))
	entry({"admin", "services", "openclash", "check_core"}, call("action_check_core"))
	entry({"admin", "services", "openclash", "core_download"}, call("core_download"))
	entry({"admin", "services", "openclash", "announcement"}, call("action_announcement"))
	entry({"admin", "services", "openclash", "settings"},cbi("openclash/settings"),_("Plugin Settings"), 30).leaf = true
	entry({"admin", "services", "openclash", "config-overwrite"},cbi("openclash/config-overwrite"),_("Overwrite Settings"), 40).leaf = true
	entry({"admin", "services", "openclash", "config-subscribe"},alias("admin", "services", "openclash", "config"), nil).leaf = true
	entry({"admin", "services", "openclash", "config-edit"},cbi("openclash/config-subscribe-edit"), nil).leaf = true
	entry({"admin", "services", "openclash", "config-backup"},form("openclash/config-backup"), nil).leaf = true
	entry({"admin", "services", "openclash", "servers"},cbi("openclash/servers"),nil).leaf = true
	entry({"admin", "services", "openclash", "other-rules-edit"},alias("admin", "services", "openclash", "config-overwrite"), nil).leaf = true
	entry({"admin", "services", "openclash", "custom-dns-edit"},cbi("openclash/custom-dns-edit"), nil).leaf = true
	entry({"admin", "services", "openclash", "other-file-edit"},cbi("openclash/other-file-edit"), nil).leaf = true
	entry({"admin", "services", "openclash", "proxy-providers-file-manage"},form("openclash/proxy-providers-file-manage"), nil).leaf = true
	entry({"admin", "services", "openclash", "rule-providers-file-manage"},form("openclash/rule-providers-file-manage"), nil).leaf = true
	entry({"admin", "services", "openclash", "config-subscribe-edit"},cbi("openclash/config-subscribe-edit"), nil).leaf = true
	entry({"admin", "services", "openclash", "proxies-config"},cbi("openclash/proxies-config"), nil).leaf = true
	entry({"admin", "services", "openclash", "proxy-groups-config"},cbi("openclash/proxy-groups-config"), nil).leaf = true
	entry({"admin", "services", "openclash", "proxy-providers-config"},cbi("openclash/proxy-providers-config"), nil).leaf = true
	entry({"admin", "services", "openclash", "config"},form("openclash/config"),_("Config Manage"), 80).leaf = true
	entry({"admin", "services", "openclash", "log"},cbi("openclash/log"),_("Server Logs"), 90).leaf = true
	entry({"admin", "services", "openclash", "myip_check"}, call("action_myip_check"))
	entry({"admin", "services", "openclash", "website_check"}, call("action_website_check"))
	entry({"admin", "services", "openclash", "unlock_check"}, call("action_unlock_check"))
	entry({"admin", "services", "openclash", "unlock_services"}, call("action_unlock_services"))
	entry({"admin", "services", "openclash", "version_history"}, call("action_version_history"))
	entry({"admin", "services", "openclash", "addr_info"}, call("action_cdn_info"))
	entry({"admin", "services", "openclash", "save_github_address_mod"}, call("action_save_github_address_mod"))
	entry({"admin", "services", "openclash", "save_custom_addr"}, call("action_save_custom_addr"))
	entry({"admin", "services", "openclash", "proxy_info"}, call("action_proxy_info"))
	entry({"admin", "services", "openclash", "oc_settings"}, call("action_oc_settings"))
	entry({"admin", "services", "openclash", "switch_oc_setting"}, call("action_switch_oc_setting"))
	entry({"admin", "services", "openclash", "generate_pac"}, call("action_generate_pac"))
	entry({"admin", "services", "openclash", "action"}, call("action_oc_action"))
	entry({"admin", "services", "openclash", "config_file_list"}, call("action_config_file_list"))
	entry({"admin", "services", "openclash", "config_file_read"}, call("action_config_file_read"))
	entry({"admin", "services", "openclash", "config_file_save"}, call("action_config_file_save"))
	entry({"admin", "services", "openclash", "upload_config"}, call("action_upload_config"))
	entry({"admin", "services", "openclash", "restore_backup"}, call("action_restore_backup"))
	entry({"admin", "services", "openclash", "add_subscription"}, call("action_add_subscription"))
	entry({"admin", "services", "openclash", "config_stats"}, call("action_config_stats"))
	entry({"admin", "services", "openclash", "runtime_stats"}, call("action_runtime_stats"))
	entry({"admin", "services", "openclash", "template_preview"}, call("action_template_preview"))
	entry({"admin", "services", "openclash", "subconverter_version"}, call("action_subconverter_version"))
	entry({"admin", "services", "openclash", "generate_age_key"}, call("action_generate_age_key"))
	entry({"admin", "services", "openclash", "cal_age_public_key"}, call("action_cal_age_public_key"))
	entry({"admin", "services", "openclash", "add_age_config"}, call("action_add_age_config"))
	entry({"admin", "services", "openclash", "upload_overwrite"}, call("action_upload_overwrite"))
	entry({"admin", "services", "openclash", "overwrite_subscribe_info"}, call("action_overwrite_subscribe_info"))
	entry({"admin", "services", "openclash", "overwrite_module_preview"}, call("action_overwrite_module_preview"))
	entry({"admin", "services", "openclash", "overwrite_file_list"}, call("action_overwrite_file_list"))
	entry({"admin", "services", "openclash", "delete_overwrite_file"}, call("delete_overwrite_file"))
	entry({"admin", "services", "openclash", "duplicate_overwrite_module"}, call("duplicate_overwrite_module"))
	entry({"admin", "services", "openclash", "get_subscribe_data"}, call("action_get_subscribe_data"))
	entry({"admin", "services", "openclash", "get_subscribe_info_data"}, call("action_get_subscribe_info_data"))
	entry({"admin", "services", "openclash", "oix_info"}, call("oix_info"))
	entry({"admin", "services", "openclash", "oix_checkin"}, call("oix_checkin"))
	entry({"admin", "services", "openclash", "oix_logout"}, call("oix_logout"))
	entry({"admin", "services", "openclash", "oix_login"}, call("oix_login"))
	entry({"admin", "services", "openclash", "oix_google_begin"}, call("oix_google_begin"))
	entry({"admin", "services", "openclash", "oix_web_link"}, call("oix_web_link"))
	entry({"admin", "services", "openclash", "oix_login_info_save"}, call("oix_login_info_save"))
	entry({"admin", "services", "openclash", "theme_get"}, call("action_theme_get"))
	entry({"admin", "services", "openclash", "theme_save"}, call("action_theme_save"))
end

local SYS = require "luci.sys"
local HTTP = require "luci.http"
local DISP = require "luci.dispatcher"
local UTIL = require "luci.util"
local fs = require "luci.openclash"
local is_safe_filename = fs.is_safe_filename
local json = require "luci.jsonc"
local uci = require("luci.model.uci").cursor()
local datatype = require "luci.cbi.datatypes"
local opkg
local device_name = uci:get("system", "@system[0]", "hostname")
local device_arh = SYS.exec("uname -m |tr -d '\n'")

if pcall(require, "luci.model.ipkg") then
	opkg = require "luci.model.ipkg"
else
	opkg = nil
end

meta_core_path = fs.meta_core_path()

local function is_running()
	return SYS.call("pidof clash >/dev/null") == 0
end

-- the procd instance state is the authority after an init.d restart, pidof can still
-- see a dying process; nil means ubus itself is unavailable
local function service_running()
	local out = SYS.exec("ubus call service list '{\"name\":\"openclash\"}' 2>/dev/null")
	if not out or out == "" then
		return nil
	end
	local ok, data = pcall(json.parse, out)
	if not ok or type(data) ~= "table" or type(data.openclash) ~= "table" then
		return nil
	end
	local instances = data.openclash.instances
	if type(instances) ~= "table" then
		return false
	end
	for _, inst in pairs(instances) do
		if type(inst) == "table" and inst.running == true then
			return true
		end
	end
	return false
end

local CONFIG_PATH_PREFIX = "/etc/openclash/config/"
local CONFIG_PATH_PREFIX_LEN = #CONFIG_PATH_PREFIX + 1

local function is_start()
	return process_status("/etc/init.d/openclash")
end

local function cn_port()
	return fs.uci_get_config("config", "cn_port") or "9090"
end

local function mode()
	return fs.uci_get_config("config", "en_mode")
end

local function daip()
	return fs.lanip()
end

local function dase()
	return fs.uci_get_config("config", "dashboard_password")
end

-- curl startup is slow on some builds, uclient-fetch (aliased as wget on newer images) is slower than curl
local function core_http_client()
	if fs.access("/usr/bin/wget") then
		local target = nixio.fs.readlink("/usr/bin/wget")
		if not (target and target:find("uclient%-fetch", 1)) then
			return "wget"
		end
	end
	return "curl"
end

-- the core answers in a millisecond, curl startup on weak routers costs far more
local function core_api_get(path)
	local ip = daip()
	local port = cn_port()
	if not ip or not port then
		return nil
	end
	local url = string.format("http://%s:%s%s", ip, port, path)
	local auth = UTIL.shellquote("Authorization: Bearer " .. (dase() or ""))
	local out
	if core_http_client() == "wget" then
		out = SYS.exec("wget -q -T 5 -O - --header=" .. auth .. " " .. UTIL.shellquote(url) .. " 2>/dev/null")
	else
		out = SYS.exec("curl -sL -m 5 --retry 1 -H " .. auth .. " " .. UTIL.shellquote(url) .. " 2>/dev/null")
	end
	if not out or out == "" then
		return nil
	end
	return out
end

-- the core API write path
local function core_api_post(path)
	local ip = daip()
	local port = cn_port()
	if not ip or not port then
		return ""
	end
	local url = string.format("http://%s:%s%s", ip, port, path)
	local auth = UTIL.shellquote("Authorization: Bearer " .. (dase() or ""))
	local out
	if core_http_client() == "wget" then
		out = SYS.exec("wget -q -T 3 -t 2 -O - --header=" .. auth .. " --header='Content-Type: application/json' --post-data='' " .. UTIL.shellquote(url) .. " 2>/dev/null")
	else
		out = SYS.exec("curl -sL -m 3 --retry 2 -H 'Content-Type: application/json' -H " .. auth .. " -XPOST " .. UTIL.shellquote(url) .. " 2>/dev/null")
	end
	return out or ""
end

local function dashboard_forward_domain()
	return fs.uci_get_config("config", "dashboard_forward_domain")
end

local function dashboard_forward_port()
	return fs.uci_get_config("config", "dashboard_forward_port")
end

local function dashboard_forward_ssl()
	return fs.uci_get_config("config", "dashboard_forward_ssl") or 0
end

local function dashboard_custom_url()
	return fs.uci_get_config("config", "dashboard_custom_url")
end

local function dashboard_custom_clash_compatible()
	return fs.uci_get_config("config", "dashboard_custom_clash_compatible") or 0
end

local function coremodel()
	local rel = fs.readfile("/etc/openwrt_release")
	if rel then
		local arch = rel:match("DISTRIB_ARCH='([^']+)'")
		if arch and arch ~= "" then
			return arch
		end
	end
	if opkg then
		local info = opkg.info("libc")
		if info and info["libc"] and info["libc"]["Architecture"] then
			return info["libc"]["Architecture"]
		end
	end
	if fs.pkg_type() == "opkg" then
		return fs.read_pkg_field("libc", "Architecture")
	else
		return fs.read_pkg_field("libc", "A")
	end
end

local function check_core()
	if not fs.access(meta_core_path) then
		return "0"
	else
		return "1"
	end
end

local function parse_subconverter_version_url(raw_url)
	raw_url = (raw_url or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if raw_url == "" then return nil, "empty" end
	if not raw_url:match("^[a-zA-Z][a-zA-Z0-9+%.%-]*://") then
		raw_url = "https://" .. raw_url
	end

	local scheme, authority, path = raw_url:match("^(https?)://([^/?#]+)([^?#]*)")
	if not scheme or not authority then return nil, "invalid" end
	if authority:find("@", 1, true) then return nil, "invalid" end
	if authority:match("%s") then return nil, "invalid" end
	if raw_url:find("?", 1, true) or raw_url:find("#", 1, true) then return nil, "invalid" end

	local host, port
	if authority:sub(1, 1) == "[" then
		host, port = authority:match("^(%[[0-9a-fA-F:%.]+%]):?(%d*)$")
	else
		host, port = authority:match("^([^:]+):?(%d*)$")
	end
	if not host or host == "" then return nil, "invalid" end
	if port and port ~= "" then
		port = tonumber(port)
		if not port or port < 1 or port > 65535 then return nil, "invalid" end
	end

	path = (path and path ~= "") and path or "/"
	if path ~= "/version" and not path:match("/version$") then return nil, "invalid" end

	return scheme .. "://" .. authority .. path
end

local function sanitize_subconverter_version_text(text)
	text = tostring(text or ""):gsub("\r", "\n")
	local lines = {}
	for line in text:gmatch("[^\n]+") do
		line = line:gsub("^%s+", ""):gsub("%s+$", "")
		if line ~= "" then lines[#lines + 1] = line end
	end
	text = table.concat(lines, " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" or #text > 220 then return "" end
	if text:match("<%s*/?%s*[%a!][^>]*>") then
		return ""
	end
	if not text:lower():match("subconverter") and not text:lower():match("backend") and not text:lower():match("version") and not text:match("v?%d+%.%d+") then
		return ""
	end
	return text
end

local ov = dofile("/usr/share/openclash/openclash_version.lua")

local function coremetacv()
	if not fs.access(meta_core_path) then
		return "0"
	end

	local st = nixio.fs.stat(meta_core_path)
	local key = st and (tostring(st.mtime) .. "-" .. tostring(st.size)) or ""

	local v = fs.cached_value("core_cv_cache", key, function()
		local out = SYS.exec(string.format("%s -v 2>/dev/null |awk -F ' ' '{print $3}' |head -1 |tr -d '\n'", meta_core_path))
		if not out or out == "" then return nil end
		return out
	end)

	return v or "0"
end

function release_branch()
	return fs.uci_get_config("config", "release_branch") or "master"
end

local function smart_enable()
	return fs.uci_get_config("config", "smart_enable") or "0"
end

local function is_oix()
	local token = fs.uci_get_config("config", "oix_token")
	return token ~= nil and token ~= ""
end

local function corever()
	return fs.uci_get_config("config", "core_version") or "0"
end

local function corelv()
	local core_meta_lv = ""
	local core_smart_enable = fs.uci_get_config("config", "smart_enable") or "0"
	local oix_token = fs.uci_get_config("config", "oix_token") or ""

	local cache = ov.fetch_version_history(release_branch(), false)
	if cache then
		if oix_token ~= "" then
			core_meta_lv = cache.oix_ver or ""
		elseif core_smart_enable == "1" then
			core_meta_lv = (cache.core_smart and cache.core_smart[1] and cache.core_smart[1].version) or ""
		else
			core_meta_lv = (cache.core_meta and cache.core_meta[1] and cache.core_meta[1].version) or ""
		end
	end

	if core_meta_lv and core_meta_lv ~= "" then
		return core_meta_lv
	end

	return "loading..."
end

local function opcv()
	local v
	local info = opkg and opkg.info("luci-app-openclash")
	if info and info["luci-app-openclash"] and info["luci-app-openclash"]["Version"] and info["luci-app-openclash"]["Installed-Time"] then
		v = info["luci-app-openclash"]["Version"]
	else
		v = fs.oc_version()
		if v == "0" then
			return "0"
		end
		if fs.pkg_type() ~= "opkg" then
			v = v:match("[%d%.]+") or ""
		end
	end
	if v and v ~= "" then
		return "v" .. v
	else
		return "0"
	end
end

local function oplv()
	local oplv = ""

	local cache = ov.fetch_version_history(release_branch(), false)
	if cache and cache.plugin and cache.plugin[1] and cache.plugin[1].version then
		return cache.plugin[1].version
	end

	return "loading..."
end

local function opup()
	return SYS.call("/usr/share/openclash/openclash_update.sh >/dev/null 2>&1 &")
end

local function coreup()
	uci:set("openclash", "config", "enable", "1")
	uci:commit("openclash")
	local type = HTTP.formvalue("core_type")
	return SYS.call(string.format("/usr/share/openclash/openclash_core.sh %s >/dev/null 2>&1 &", UTIL.shellquote(type)))
end

local function save_corever_branch()
	if HTTP.formvalue("core_ver") then
		uci:set("openclash", "config", "core_version", HTTP.formvalue("core_ver"))
	end
	if HTTP.formvalue("release_branch") then
		uci:set("openclash", "config", "release_branch", HTTP.formvalue("release_branch"))
	end
	if HTTP.formvalue("smart_enable") then
		uci:set("openclash", "config", "smart_enable", HTTP.formvalue("smart_enable"))
	end
	uci:commit("openclash")
	return "success"
end

function core_download()
	local download_url = HTTP.formvalue("download_url")
	local target_version = HTTP.formvalue("version")
	local core_type = is_oix() and "Oix" or "Meta"

	if download_url and download_url ~= "" then
		SYS.call(string.format("/usr/share/openclash/openclash_core.sh %s %s %s %s >/dev/null 2>&1 &", UTIL.shellquote(core_type), UTIL.shellquote(download_url), UTIL.shellquote(""), UTIL.shellquote(target_version or "")))
	else
		SYS.call(string.format("/usr/share/openclash/openclash_core.sh %s >/dev/null 2>&1 &", UTIL.shellquote(core_type)))
	end

end

function action_flush_dns_cache()
	local fake_ip_state = ""
	local dns_state = ""
	if is_running() then
		fake_ip_state = core_api_post("/cache/fakeip/flush")
		dns_state = core_api_post("/cache/dns/flush")
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		fakeip_flush = fake_ip_state;
		dns_flush = dns_state;
		flush_status = (fake_ip_state == "" and dns_state == "") and "" or (fake_ip_state ~= "" and fake_ip_state or dns_state);
	})
end

function action_flush_smart_cache()
	local flush_state = ""
	if is_running() then
		flush_state = core_api_post("/cache/smart/flush")
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		flush_status = flush_state;
	})
end

-- no_restart is passed by the config upload flow, which restarts at its own switch step
function action_update_config()
	-- filename is basename
	local filename = HTTP.formvalue("filename")

	HTTP.prepare_content("application/json")

	if not filename then
		HTTP.write_json({
			status = "error",
			message = "Config file not found"
		})
		return
	end

	if not is_safe_filename(filename) then
		HTTP.write_json({
			status = "error",
			message = "Invalid filename"
		})
		return
	end

	local no_restart = HTTP.formvalue("no_restart")
	local restart_arg = no_restart == "1" and " norestart" or ""
	local config_file = HTTP.formvalue("config_file")
	local target_env = ""
	if config_file and config_file ~= "" then
		local base = config_file:match("^/etc/openclash/config/([^/]+)$")
		if not base or not is_safe_filename(base) then
			HTTP.write_json({
				status = "error",
				message = "Invalid config file path"
			})
			return
		end
		target_env = "OPENCLASH_TARGET_CONFIG=" .. UTIL.shellquote(config_file) .. " "
	end

	local update_result = SYS.call(string.format("%s/usr/share/openclash/openclash.sh %s%s >/dev/null 2>&1", target_env, UTIL.shellquote(filename), restart_arg))

	if update_result == 0 then
		HTTP.write_json({
			status = "success",
			message = "Config update started successfully",
			filename = filename
		})
	else
		HTTP.write_json({
			status = "error",
			message = luci.i18n.translate("Subscription update failed; existing configuration was kept")
		})
	end
end

function action_restore_config()
	uci:set("openclash", "config", "enable", "0")
	uci:commit("openclash")
	SYS.call("mkdir -p /etc/openclash/custom >/dev/null 2>&1")
	SYS.call("mkdir -p /etc/openclash/overwrite >/dev/null 2>&1")
	SYS.call("mkdir -p /etc/openclash/rule_provider >/dev/null 2>&1")
	SYS.call("/etc/init.d/openclash stop >/dev/null 2>&1")
	SYS.call("cp -f /usr/share/openclash/backup/openclash /etc/config/openclash >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/openclash_custom* /etc/openclash/custom/ >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/openclash_force_sniffing* /etc/openclash/custom/ >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/openclash_sniffing* /etc/openclash/custom/ >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/china_ip_route.ipset /etc/openclash/china_ip_route.ipset >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/china_ip6_route.ipset /etc/openclash/china_ip6_route.ipset >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/overwrite/default /etc/openclash/overwrite/default >/dev/null 2>&1 &")
	SYS.call("cp -f /usr/share/openclash/backup/oc-cn-domain.mrs /etc/openclash/rule_provider/oc-cn-domain.mrs >/dev/null 2>&1 &")
	SYS.call("rm -rf /etc/openclash/history/* >/dev/null 2>&1 &")
end

function action_remove_all_core()
	SYS.call("rm -rf /etc/openclash/core/* >/dev/null 2>&1")
end

function action_one_key_update()
	local cdn_url = HTTP.formvalue("url")
	local download_url = HTTP.formvalue("download_url")
	local version = HTTP.formvalue("version")
	local sha = HTTP.formvalue("sha")
	local update_type = HTTP.formvalue("update_type")

	if update_type == "plugin" then
		if download_url and download_url ~= "" then
			return SYS.call(string.format("/usr/share/openclash/openclash_update.sh 'plugin_update' %s %s >/dev/null 2>&1 &",
				UTIL.shellquote(cdn_url or ""), UTIL.shellquote(download_url)))
		elseif cdn_url and cdn_url ~= "" then
			return SYS.call(string.format("/usr/share/openclash/openclash_update.sh 'plugin_update' %s >/dev/null 2>&1 &", UTIL.shellquote(cdn_url)))
		else
			return SYS.call("/usr/share/openclash/openclash_update.sh 'plugin_update' >/dev/null 2>&1 &")
		end
	end

	if download_url and download_url ~= "" then
		-- Full download URL: pass as $3 to the update script
		return SYS.call(string.format("/usr/share/openclash/openclash_update.sh 'one_key_update' %s %s >/dev/null 2>&1 &",
			UTIL.shellquote(cdn_url or ""), UTIL.shellquote(download_url)))
	elseif cdn_url and cdn_url ~= "" then
		return SYS.call(string.format("/usr/share/openclash/openclash_update.sh 'one_key_update' %s >/dev/null 2>&1 &", UTIL.shellquote(cdn_url)))
	else
		return SYS.call("/usr/share/openclash/openclash_update.sh 'one_key_update' >/dev/null 2>&1 &")
	end
end

local function config_name()
	local e = {}
	for _, name in ipairs(fs.listdir("/etc/openclash/config/")) do
		if fs.stat("/etc/openclash/config/" .. name) then
			e[#e + 1] = { name = name }
		end
	end
	return e
end

local function config_path()
	local p = fs.uci_get_config("config", "config_path")
	return p and string.sub(p, CONFIG_PATH_PREFIX_LEN) or ""
end

function action_switch_config()
	local config_file = HTTP.formvalue("config_file")
	local config_name = HTTP.formvalue("config_name")

	if not config_file and config_name then
		config_file = "/etc/openclash/config/" .. config_name
	end

	if not config_file then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			status = "error",
			message = "No config file specified"
		})
		return
	end

	local saved, message = fs.save_config_selection(uci, config_file, "1")
	if not saved then
		HTTP.prepare_content("application/json")
		HTTP.write_json({ status = "error", message = message })
		return
	end

	SYS.call("/etc/init.d/openclash restart >/dev/null 2>&1 &")

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		status = "success",
		message = "Config file switched successfully",
		config_file = config_file
	})
end

function set_subinfo_url()
	local filename, url, info
	filename = HTTP.formvalue("filename")
	url = HTTP.formvalue("url")
	if not filename then
		info = "Oops: The config file name seems to be incorrect"
	end
	if url and url ~= "" and not string.find(url, "http") then
		info = "Oops: The url link format seems to be incorrect"
	end
	if not info then
		uci:foreach("openclash", "subscribe_info",
			function(s)
				if s.name == filename then
					if not url or url == "" then
						uci:delete("openclash", s[".name"])
						uci:commit("openclash")
						info = "Delete success"
						return false
					else
						local url_list = {}
						for line in string.gmatch(url, "[^\n]+") do
							if line ~= "" then
								table.insert(url_list, line)
							end
						end
						uci:delete("openclash", s[".name"], "url")
						uci:set_list("openclash", s[".name"], "url", url_list)
						uci:commit("openclash")
						info = "Success"
						return false
					end
				end
			end
		)
		if not info then
			if not url or url == "" then
				info = "Delete success"
			else
				local url_list = {}
				for line in string.gmatch(url, "[^\n]+") do
					if line ~= "" then
						url_list[#url_list + 1] = line
					end
				end
				uci:section("openclash", "subscribe_info", nil, {name = filename, url = url_list})
				uci:commit("openclash")
				info = "Success"
			end
		end
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		info = info;
	})
end

function fetch_sub_info(sub_url, sub_ua, sub_headers, raw_info)
	local info, upload, download, total, day_expire, http_code
	local used, expire, day_left, percent, surplus

	if raw_info then
		info = raw_info
	else
		local header_args = ""
		if sub_headers and sub_headers ~= "" then
			for hdr in sub_headers:gmatch("[^\n]+") do
				hdr = hdr:match("^%s*(.-)%s*$")
				if hdr and hdr ~= "" then
					header_args = header_args .. string.format(" -H '%s'", hdr:gsub("'", "'\\''"))
				end
			end
		end

		local candidates = { sub_ua }
		if sub_ua == nil or sub_ua == "" or sub_ua == "auto" then
			candidates = fs.sub_ua_candidates()
		end
		local fallback_info = ""
		for _, candidate in ipairs(candidates) do
			local out = SYS.exec(string.format("curl -sLI -X GET -m 5 --retry 2 -w 'http_code=%%{http_code}' -H %s%s %s", UTIL.shellquote("User-Agent: " .. candidate), header_args, UTIL.shellquote(sub_url)))
			fallback_info = out or ""
			local code = string.match(fallback_info, "http_code=(%d+)")
			if code and tonumber(code) == 200 and string.lower(fallback_info):find("subscription-userinfo", 1, true) then
				info = fallback_info
				break
			end
		end
		info = info or fallback_info
	end

	local http_match = string.match(info, "http_code=(%d+)")
	if info and http_match then
		http_code = http_match
		if tonumber(http_code) == 200 then
			info = string.lower(info)
			if string.find(info, "subscription%-userinfo") then
				local sub_info_line = ""
				for line in info:gmatch("[^\r\n]+") do
					if string.find(line, "subscription%-userinfo") then
						sub_info_line = line
						break
					end
				end
				info = sub_info_line
				local upload_match = string.match(info, "upload=(%d+)")
				local download_match = string.match(info, "download=(%d+)")
				local total_match = string.match(info, "total=(%d+)")
				local expire_match = string.match(info, "expire=(%d+)")

				upload = upload_match and tonumber(upload_match) or nil
				download = download_match and tonumber(download_match) or nil
				total = total_match and tonumber(string.format("%.1f", total_match)) or nil
				used = upload and download and tonumber(string.format("%.1f", upload + download)) or nil
				day_expire = expire_match and tonumber(expire_match) or nil

				if day_expire and day_expire == 0 then
					expire = luci.i18n.translate("Long-term")
				elseif day_expire then
					expire = os.date("%Y-%m-%d %H:%M:%S", day_expire) or "null"
				else
					expire = "null"
				end

				if day_expire and day_expire ~= 0 and os.time() <= day_expire then
					day_left = math.ceil((day_expire - os.time()) / (3600*24))
					if math.ceil(day_left / 365) > 50 then
						day_left = "∞"
					end
				elseif day_expire and day_expire == 0 then
					day_left = "∞"
				elseif day_expire == nil then
					day_left = "null"
				else
					day_left = 0
				end

				if used and total and used <= total and total > 0 then
					percent = string.format("%.1f",((total-used)/total)*100) or "100"
					surplus = fs.filesize(total - used)
				elseif used and total and used > total and total > 0 then
					percent = "0"
					surplus = "-"..fs.filesize(total - used)
				elseif used and total and used < total and total == 0.0 then
					percent = "0"
					surplus = fs.filesize(total - used)
				elseif used and total and used == total and total == 0.0 then
					percent = "0"
					surplus = "0.0 KB"
				elseif used and total and used > total and total == 0.0 then
					percent = "100"
					surplus = fs.filesize(total - used)
				elseif used == nil and total and total > 0.0 then
					percent = 100
					surplus = fs.filesize(total)
				elseif used == nil and total and total == 0.0 then
					percent = 100
					surplus = "∞"
				else
					percent = 0
					surplus = "null"
				end

				local total_formatted, used_formatted
				if total and total > 0 then
					total_formatted = fs.filesize(total)
				elseif total and total == 0.0 then
					total_formatted = "∞"
				else
					total_formatted = "null"
				end
				used_formatted = fs.filesize(used)

				return {
					http_code = http_code,
					surplus = surplus,
					used = used_formatted,
					total = total_formatted,
					percent = percent,
					day_left = day_left,
					expire = expire
				}
			end
		end
	end

	return nil
end

-- subscription links may carry "#name=xxx&ua=xxx" markers after the url
local function parse_sub_url(raw_url)
	local url, fragment = string.match(raw_url, "^(.-)#(.+)$")
	if url then
		local name, ua
		for key, value in string.gmatch(fragment, "([%w_%-]+)=([^&]*)") do
			if value ~= "" then
				if key == "name" then
					name = value
				elseif key == "ua" then
					ua = value
				end
			end
		end
		if name or ua then
			return url, name, ua
		end
	end
	return raw_url
end

-- must match the openclash.sh config_get default and the dialog's first <option>
local SUB_UA_DEFAULT = "auto"

-- stored URL may carry no #ua marker; the subscription entry knows which UA it downloads with
local function config_subscribe_ua(filename)
        local ua
        uci:foreach("openclash", "config_subscribe",
                function(s)
                        if s.name == filename then
                                ua = s.sub_ua
                                return false
                        end
                end
        )
        if ua == nil or ua == "" then ua = SUB_UA_DEFAULT end
        return ua
end

-- one line per source; a source without #ua= takes the entry's UA, or the download default
local function with_config_ua(result, filename)
        if not result then return result end
        local fallback = config_subscribe_ua(filename)
        if not fallback then return result end
        if result.type == "single" then
                if result.ua == nil or result.ua == "" then result.ua = fallback end
        elseif result.providers then
                for _, provider in ipairs(result.providers) do
                        if provider.ua == nil or provider.ua == "" then provider.ua = fallback end
                end
        end
        return result
end

function get_sub_url(filename, config_file)
	if config_file and fs.age_config_name(config_file) ~= filename then return nil end
	local sub_url, sub_url_ua = nil, nil
	local info_tb = {}
	local providers = {}

	-- Priority 1: subscribe_info
	uci:foreach("openclash", "subscribe_info",
		function(s)
			if s.name == filename and s.url then
				if type(s.url) == "table" then
					for _, v in ipairs(s.url) do
						info_tb[#info_tb + 1] = v
					end
				else
					string.gsub(s.url, '[^\n]+', function(w) info_tb[#info_tb + 1] = w end)
				end
				if #info_tb == 1 then
					local url, name, ua = parse_sub_url(info_tb[1])
					if name then
						providers[#providers + 1] = {name = name, url = url, ua = ua}
					else
						sub_url = url
						sub_url_ua = ua
					end
				elseif #info_tb > 1 then
					for _, raw in ipairs(info_tb) do
						local url, name, ua = parse_sub_url(raw)
						providers[#providers + 1] = {name = name or filename, url = url, ua = ua}
					end
				end
				return false
			end
		end
	)

	if sub_url then
		return with_config_ua({type = "single", url = sub_url, ua = sub_url_ua}, filename)
	end

	if #providers > 0 then
		return with_config_ua({type = "multiple", providers = providers}, filename)
	end

	-- Priority 2: YAML proxy-providers (use actual config file content first)
	local config_path = "/etc/openclash/config/" .. fs.basename(config_file or filename .. ".yaml")

	if fs.access(config_path) then
		local ruby_result = SYS.exec(string.format([[
			ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e '
			begin
				config = YAML.load_file(ARGV[0])
				providers = []
				if config.is_a?(Hash) && config["proxy-providers"].is_a?(Hash)
					config["proxy-providers"].each do |name, provider|
						# The account provider keeps a placeholder address that cannot be requested
						next unless provider.is_a?(Hash)
						url = provider["url"].to_s
						next if url.empty? || url.include?(".invalid/")
						providers << [name.to_s, url]
					end
				end
				# Manual JSON output (ruby-json is not a dependency)
				escape = lambda do |value|
					value.gsub(/[\\"\x00-\x1f]/) do |char|
						case char
						when "\\" then "\\\\"
						when "\"" then "\\\""
						when "\n" then "\\n"
						when "\r" then "\\r"
						when "\t" then "\\t"
						when "\b" then "\\b"
						when "\f" then "\\f"
						else "\\u" + char.ord.to_s(16).rjust(4, "0")
						end
					end
				end
				result = "["
				providers.each_with_index do |p, i|
					result << "," if i > 0
					result << "{\"name\":\"" + escape.call(p[0]) + "\",\"url\":\"" + escape.call(p[1]) + "\"}"
				end
				result << "]"
				puts result
			rescue => e
				puts "[]"
			end
			' %s 2>/dev/null || echo '[]'
		]], UTIL.shellquote(config_path))):gsub("\n", "")

		if ruby_result and ruby_result ~= "" and ruby_result ~= "[]" then
			local success, parsed_providers = pcall(function()
				return json.parse(ruby_result)
			end)

			if success and parsed_providers and #parsed_providers > 0 then
				return {type = "multiple", providers = parsed_providers}
			end
		end
	end

	-- Priority 3: config_subscribe table (last fallback)
	if config_file and fs.age_config_name(config_file) ~= filename then return nil end
	uci:foreach("openclash", "config_subscribe",
		function(s)
			if s.name == filename and s.address and string.find(s.address, "http") then
				string.gsub(s.address, '[^\n]+', function(w) info_tb[#info_tb + 1] = w end)
				if #info_tb == 1 then
					local url, _, ua = parse_sub_url(info_tb[1])
					sub_url = url
					sub_url_ua = ua
				elseif #info_tb > 1 then
					for _, raw in ipairs(info_tb) do
						local url, name, ua = parse_sub_url(raw)
						providers[#providers + 1] = {name = name or filename, url = url, ua = ua}
					end
				end
			end
		end
	)

	if sub_url then
		return with_config_ua({type = "single", url = sub_url, ua = sub_url_ua}, filename)
	end

	if #providers > 0 then
		return with_config_ua({type = "multiple", providers = providers}, filename)
	end

	return nil
end

function sub_info_get()
	local sub_ua, sub_headers, filename, sub_info, url_result
	local managed = false
	local providers_data = {}

	filename = HTTP.formvalue("filename")
	local config_file = HTTP.formvalue("config_file")
	sub_info = ""
	sub_ua = SUB_UA_DEFAULT
	sub_headers = ""
	uci:foreach("openclash", "config_subscribe",
		function(s)
			if s.name == filename and (not config_file or fs.age_config_name(config_file) == filename) then
				if s.sub_ua then
					sub_ua = s.sub_ua
				end
				managed = s.name == "oixCloud" or s.name == "oixCloud - smart"
				local raw = uci:get_list("openclash", s['.name'], "sub_headers")
				if raw then
					sub_headers = table.concat(raw, "\n")
				end
				return false
			end
		end
	)

	local token = fs.uci_get_config("config", "oix_token")
	if managed and (not token or token == "") then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			providers = {},
			get_time = os.time(),
			code = "auth",
			error = luci.i18n.translate("Sign-in token is invalid or expired, please sign in again")
		})
		return
	end

	if managed and token and not is_start() then
		local reply = fs.oix_current_config({token = token})
		if reply and reply.code == "auth" then
			HTTP.prepare_content("application/json")
			HTTP.write_json({
				providers = {},
				get_time = os.time(),
				code = "auth",
				error = luci.i18n.translate(reply.error or "Sign-in token is invalid or expired, please sign in again")
			})
			return
		end
		url_result = {type = "single"}
		local info = reply and reply.subscription_info
			and fetch_sub_info(nil, nil, nil, "subscription-userinfo: " .. reply.subscription_info .. "\nhttp_code=200")
		if info then
			providers_data[#providers_data + 1] = info
		end
	elseif filename and not is_start() then
		url_result = get_sub_url(filename, config_file)

		if url_result then
			if url_result.type == "single" then
				local info = fetch_sub_info(url_result.url, url_result.ua or sub_ua, sub_headers)
				if info then
					providers_data[#providers_data + 1] = info
				end
			elseif #url_result.providers <= 1 then
				for i, provider in ipairs(url_result.providers) do
					local info = fetch_sub_info(provider.url, provider.ua or sub_ua, sub_headers)
					if info then
						info.provider_name = provider.name
						providers_data[#providers_data + 1] = info
					end
				end
			else
				local header_args = ""
				if sub_headers and sub_headers ~= "" then
					for hdr in sub_headers:gmatch("[^\n]+") do
						hdr = hdr:match("^%s*(.-)%s*$")
						if hdr and hdr ~= "" then
							header_args = header_args .. string.format(" -H '%s'", hdr:gsub("'", "'\\''"))
						end
					end
				end

				local function fork_provider_curl(url, ua)
					local fdi, fdo = nixio.pipe()
					if not fdi or not fdo then return nil end
					local quoted_url = UTIL.shellquote(url)
					local candidates = { ua }
					if ua == nil or ua == "" or ua == "auto" then
						candidates = fs.sub_ua_candidates()
					end
					local ua_list = ""
					for _, candidate in ipairs(candidates) do
						ua_list = ua_list .. " " .. UTIL.shellquote(candidate)
					end
					local cmd = string.format([[
OUT=""
for UA in%s; do
OUT=$(curl -sLI -X GET -m 5 --retry 2 -w "http_code=%%{http_code}" -H "User-Agent: $UA"%s %s 2>/dev/null)
CODE=$(echo "$OUT" | grep -o "http_code=[0-9]*" | head -1 | cut -d= -f2)
if [ -n "$OUT" ] && [ "$CODE" = "200" ] && echo "$OUT" | grep -qi "subscription-userinfo"; then echo "$OUT"; exit 0; fi
done
echo "$OUT"
]], ua_list, header_args, quoted_url)
					local child = nixio.fork()
					if child > 0 then
						fdo:close()
						return {pid = child, fdi = fdi, buf = ""}
					elseif child == 0 then
						nixio.dup(fdo, nixio.stdout)
						fdi:close()
						fdo:close()
						nixio.exec("/bin/sh", "-c", cmd)
					else
						if fdi then fdi:close() end
						if fdo then fdo:close() end
						return nil
					end
				end

				local providers = url_result.providers
				local jobs = {}

				for i, provider in ipairs(providers) do
					local job = fork_provider_curl(provider.url, provider.ua or sub_ua)
					if job then
						job.idx = i
						job.name = provider.name
						jobs[#jobs + 1] = job
					end
				end

				if #jobs > 0 then
					local done_count = 0
					local delay = 50000000
					local max_wait = 40
					for _ = 1, max_wait do
						for _, job in ipairs(jobs) do
							if not job.done then
								local buf = try_read(job.fdi, 4096)
								if buf then job.buf = job.buf .. buf end
								if nixio.waitpid(job.pid, "nohang") then
									while true do
										local b = try_read(job.fdi, 4096)
										if not b then break end
										job.buf = job.buf .. b
									end
									pcall(job.fdi.close, job.fdi)
									job.done = true
									done_count = done_count + 1
								end
							end
						end
						if done_count >= #jobs then break end
						nixio.nanosleep(0, delay)
						delay = math.min(delay * 2, 200000000)
					end
					for _, job in ipairs(jobs) do
						if not job.done then
							pcall(job.fdi.close, job.fdi)
							nixio.kill(job.pid, 9)
						end
					end
					for _, job in ipairs(jobs) do
						if job.done and job.buf ~= "" then
							local provider = providers[job.idx]
							local info = fetch_sub_info(provider.url, provider.ua or sub_ua, sub_headers, job.buf)
							if info then
								info.provider_name = job.name
								providers_data[#providers_data + 1] = info
							end
						end
					end
				end
				-- Fallback: if all forks failed, try serial
				if #providers_data == 0 then
					for i, provider in ipairs(providers) do
						local info = fetch_sub_info(provider.url, provider.ua or sub_ua, sub_headers)
						if info then
							info.provider_name = provider.name
							providers_data[#providers_data + 1] = info
						end
					end
				end
			end
		end
	end

	if #providers_data == 0 then
		if not url_result then
			HTTP.status(500, "Subscription information not found")
			return
		end
	end

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		providers = providers_data,
		get_time = os.time(),
		url_result = url_result
	})
end

function action_rule_mode(internal)
	local mode
	if is_running() then
		local daip_val = daip()
		local cn_port_val = cn_port()
		if daip_val and cn_port_val then
			local configs_raw = core_api_get("/configs")
			local info = configs_raw and json.parse(configs_raw) or nil
			if info and info["mode"] then
				mode = info["mode"]
			end
		end
	end
	mode = mode or fs.uci_get_config("config", "proxy_mode") or "rule"
	if internal then return { mode = mode } end
	HTTP.prepare_content("application/json")
	HTTP.write_json({ mode = mode })
end

function action_switch_rule_mode()
	local mode, info
	local daip = daip()
	local dase = dase() or ""
	local cn_port = cn_port()
	mode = HTTP.formvalue("rule_mode")

	if not mode then
		HTTP.status(500, "Missing parameters")
		return
	end

	if is_running() then
		if not daip or not cn_port then HTTP.status(500, "Switch Failed") return end
		info = SYS.exec(fs.core_api_command("-m 3 --retry 2", "PATCH", dase, daip, cn_port, "/configs", string.format('{"mode": "%s"}', mode)))
		if info ~= "" then
			HTTP.status(500, "Switch Failed")
		end
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			info = info;
		})
	end
	uci:set("openclash", "config", "proxy_mode", mode)
	uci:set("openclash", "@overwrite[0]", "proxy_mode", mode)
	uci:commit("openclash")
end

function action_get_run_mode()
	if mode() then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			mode = mode();
		})
	else
		HTTP.status(500, "Get Failed")
		return
	end
end

function action_switch_run_mode()
	local mode, operation_mode
	mode = HTTP.formvalue("run_mode")
	operation_mode = fs.uci_get_config("config", "operation_mode")
	if operation_mode == "redir-host" then
		uci:set("openclash", "config", "en_mode", "redir-host"..mode)
		uci:set("openclash", "@overwrite[0]", "en_mode", "redir-host"..mode)
	elseif operation_mode == "fake-ip" then
		uci:set("openclash", "config", "en_mode", "fake-ip"..mode)
		uci:set("openclash", "@overwrite[0]", "en_mode", "fake-ip"..mode)
	end
	uci:commit("openclash")
	if is_running() then
		SYS.exec("/etc/init.d/openclash restart >/dev/null 2>&1")
	end
end

function action_log_level()
	local level, info
	if is_running() then
		local daip = daip()
		local cn_port = cn_port()
		if not daip or not cn_port then return end
		local configs_raw = core_api_get("/configs")
		info = configs_raw and json.parse(configs_raw) or nil
		if info then
			level = info["log-level"]
		else
			level = fs.uci_get_config("config", "log_level") or "info"
		end
	else
		level = fs.uci_get_config("config", "log_level") or "info"
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		log_level = level;
	})
end

function action_switch_log()
	local level, info
	if is_running() then
		local daip = daip()
		local dase = dase() or ""
		local cn_port = cn_port()
		level = HTTP.formvalue("log_level")
		if not daip or not cn_port or not level then HTTP.status(500, "Switch Failed") return end
		info = SYS.exec(fs.core_api_command("-m 3 --retry 2", "PATCH", dase, daip, cn_port, "/configs", string.format('{"log-level": "%s"}', level)))
		if info ~= "" then
			HTTP.status(500, "Switch Failed")
		end
	else
		HTTP.status(500, "Switch Failed")
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		info = info;
	})
end

local function proc_cpu_count()
	local content = nixio.fs.readfile("/proc/cpuinfo")
	if not content then
		return "1"
	end
	local count = 0
	for line in content:gmatch("[^\n]+") do
		if line:match("^processor") then
			count = count + 1
		end
	end
	return count > 0 and tostring(count) or "1"
end

local function proc_find_core_pid()
	local iter = nixio.fs.dir("/proc")
	if not iter then
		return nil
	end
	local pids = {}
	for entry in iter do
		if entry:match("^%d+$") then
			pids[#pids + 1] = tonumber(entry)
		end
	end
	table.sort(pids)
	for _, pid in ipairs(pids) do
		local cmdline = nixio.fs.readfile("/proc/" .. pid .. "/cmdline")
		if cmdline and cmdline:gsub("%z", " "):match("^[^ ]*clash") then
			return tostring(pid)
		end
	end
	return nil
end

-- utime+stime in ticks, read once; the page turns two samples into a percentage
local function proc_core_cpu_ticks(pid)
	local stat = fs.readfile("/proc/" .. pid .. "/stat")
	if not stat then return nil end
	local last_bracket = 0
	for pos in stat:gmatch("()%)") do
		last_bracket = pos
	end
	if last_bracket == 0 then return nil end
	local fields = {}
	for field in stat:sub(last_bracket + 1):gmatch("%S+") do
		fields[#fields + 1] = field
	end
	local utime = tonumber(fields[12])
	local stime = tonumber(fields[13])
	if not utime or not stime then return nil end
	return utime + stime
end

function action_toolbar_show_sys()
	local load_avg = "0"
	local cpu_ticks = "0"
	local cpu_count = tonumber(proc_cpu_count()) or 1
	local pid = proc_find_core_pid()

	if pid and pid ~= "" then
		local ticks = proc_core_cpu_ticks(pid)
		if ticks then
			cpu_ticks = tostring(ticks)
		end

		local loadavg = nixio.fs.readfile("/proc/loadavg")
		if loadavg then
			load_avg = loadavg:match("^%S+%s+(%S+)") or "0"
		end

		if not string.match(load_avg, "^[0-9]*%.?[0-9]*$") then
			load_avg = "0"
		end
	end

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		cpu_ticks = cpu_ticks,
		cpu_count = tostring(cpu_count),
		load_avg = tostring(tonumber(load_avg) / cpu_count * 100);
	})
end

function action_toolbar_show()
	local pid = proc_find_core_pid()
	local connection, up_total, down_total = "0", "0", "0"
	local sample_valid = false
	local mem, cpu_ticks = 0, 0
	local load_avg = "0"
	local cpu_count = proc_cpu_count()
	if pid and pid ~= "" then
		local daip = daip()
		local cn_port = cn_port()
		if not daip or not cn_port then return end

		-- the totals are cumulative, the page turns two samples into the current rate
		local connections_raw = core_api_get("/connections")
		local connections = connections_raw and json.parse(connections_raw) or nil
		if type(connections) == "table" and type(connections.uploadTotal) == "number"
			and type(connections.downloadTotal) == "number" and connections.uploadTotal >= 0
			and connections.downloadTotal >= 0 then
			connection = type(connections.connections) == "table" and #connections.connections or 0
			sample_valid = true
			up_total = connections.uploadTotal
			down_total = connections.downloadTotal
		end

		mem = tonumber((fs.readfile("/proc/" .. pid .. "/status") or ""):match("VmRSS:%s+(%d+)")) or 0
		mem = mem * 1024
		cpu_ticks = proc_core_cpu_ticks(pid) or 0

		load_avg = (nixio.fs.readfile("/proc/loadavg") or ""):match("^%S+%s+(%S+)") or "0"
		if not string.match(load_avg, "^[0-9]*%.?[0-9]*$") then
			load_avg = "0"
		end
	end

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		sample_valid = sample_valid,
		connections = connection,
		up_total = up_total,
		down_total = down_total,
		mem = mem,
		cpu_ticks = tostring(cpu_ticks),
		cpu_count = tostring(cpu_count),
		load_avg = tostring(tonumber(load_avg) / tonumber(cpu_count) * 100);
	})
end

function action_config_name()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		config_name = config_name(),
		config_path = config_path();
	})
end

function action_save_corever_branch()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		save_corever_branch = save_corever_branch();
	})
end

function action_one_key_update_check()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		corever = corever();
	})
end

local function is_dashboard_installed(path)
	if not fs.isdirectory(path) then
		return false
	end
	local index_path = path .. "/index.html"
	if not fs.isfile(index_path) then
		return false
	end
	local size = fs.stat(index_path, "size")
	return type(size) == "number" and size > 0
end

function action_dashboard_type()
	local dashboard_type = fs.uci_get_config("config", "dashboard_type") or "Official"
	local yacd_type = fs.uci_get_config("config", "yacd_type") or "Official"
	local default_dashboard = fs.uci_get_config("config", "default_dashboard") or ""
	if default_dashboard == "" or not is_dashboard_installed("/usr/share/openclash/ui/" .. default_dashboard) then
		default_dashboard = ""
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		dashboard_type = dashboard_type,
		yacd_type = yacd_type,
		yacd = is_dashboard_installed("/usr/share/openclash/ui/yacd"),
		dashboard = is_dashboard_installed("/usr/share/openclash/ui/dashboard"),
		metacubexd = is_dashboard_installed("/usr/share/openclash/ui/metacubexd"),
		zashboard = is_dashboard_installed("/usr/share/openclash/ui/zashboard"),
		default_dashboard = default_dashboard;
	})
end

function action_default_dashboard()
	local default_dashboard = HTTP.formvalue("name")
	if not default_dashboard or (default_dashboard ~= "Dashboard" and default_dashboard ~= "Yacd" and default_dashboard ~= "Metacubexd" and default_dashboard ~= "Zashboard") then
		HTTP.status(500, "Set Failed")
		return
	end
	if not is_dashboard_installed("/usr/share/openclash/ui/" .. string.lower(default_dashboard)) then
		HTTP.status(500, "Set Failed")
		return
	end
	uci:set("openclash", "config", "default_dashboard", string.lower(default_dashboard))
	uci:commit("openclash")
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		default_dashboard = default_dashboard;
	})
end

function action_switch_dashboard()
	local switch_name = HTTP.formvalue("name")
	local switch_type = HTTP.formvalue("type")
	local state = SYS.call(string.format('/usr/share/openclash/openclash_download_dashboard.sh %s %s >/dev/null 2>&1', UTIL.shellquote(switch_name), UTIL.shellquote(switch_type)))
	if switch_name == "Dashboard" and tonumber(state) == 0 then
		if switch_type == "Official" then
			uci:set("openclash", "config", "dashboard_type", "Official")
			uci:commit("openclash")
		else
			uci:set("openclash", "config", "dashboard_type", "Meta")
			uci:commit("openclash")
		end
	elseif switch_name == "Yacd" and tonumber(state) == 0 then
		if switch_type == "Official" then
			uci:set("openclash", "config", "yacd_type", "Official")
			uci:commit("openclash")
		else
			uci:set("openclash", "config", "yacd_type", "Meta")
			uci:commit("openclash")
		end
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		download_state = state;
	})
end

function action_delete_dashboard()
	local delete_name = HTTP.formvalue("name")
	local delete_path = type(delete_name) == "string"
		and string.format("/usr/share/openclash/ui/%s", string.lower(delete_name)) or nil

	local panels = {
		"/usr/share/openclash/ui/dashboard",
		"/usr/share/openclash/ui/yacd",
		"/usr/share/openclash/ui/metacubexd",
		"/usr/share/openclash/ui/zashboard"
	}
	local known = false
	for _, path in ipairs(panels) do
		if path == delete_path then
			known = true
			break
		end
	end
	if not known then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			delete_state = 0,
			error = "Unknown dashboard"
		})
		return
	end

	local existing_panels = 0
	for _, path in ipairs(panels) do
		if is_dashboard_installed(path) then
			existing_panels = existing_panels + 1
		end
	end

	if is_dashboard_installed(delete_path) and existing_panels <= 1 then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			delete_state = 0,
			error = "Cannot delete the last remaining dashboard"
		})
		return
	end

	local state = SYS.call(string.format("rm -rf %s >/dev/null 2>&1", UTIL.shellquote(delete_path))) == 0 and 1 or 0
	if tonumber(state) == 1 then
		if delete_name == "Dashboard" then
			uci:set("openclash", "config", "dashboard_type", "Official")
			uci:commit("openclash")
		elseif delete_name == "Yacd" then
			uci:set("openclash", "config", "yacd_type", "Official")
			uci:commit("openclash")
		end
		if fs.uci_get_config("config", "default_dashboard") == string.lower(delete_name) then
			uci:set("openclash", "config", "default_dashboard", "")
			uci:commit("openclash")
		end
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		delete_state = state;
	})
end

function action_op_mode()
	local op_mode = fs.uci_get_config("config", "operation_mode")
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		op_mode = op_mode;
	})
end

function action_switch_mode()
	local switch_mode = fs.uci_get_config("config", "operation_mode")
	if switch_mode == "redir-host" then
		uci:set("openclash", "config", "operation_mode", "fake-ip")
		uci:commit("openclash")
	else
		uci:set("openclash", "config", "operation_mode", "redir-host")
		uci:commit("openclash")
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		switch_mode = switch_mode;
	})
end

function action_conn_status(internal)
	local data = {
		clash = uci:get("openclash", "config", "enable") == "1",
		daip = daip(),
		dase = dase(),
		-- Keep the misspelled JSON keys for compatibility with existing views.
		db_foward_port = dashboard_forward_port(),
		db_foward_domain = dashboard_forward_domain(),
		db_forward_ssl = dashboard_forward_ssl(),
		cn_port = cn_port()
	}
	if internal then return data end
	HTTP.prepare_content("application/json")
	HTTP.write_json(data)
end

-- Serve page js files with translations compiled server-side: the <%:Message%> markers and
-- <%=...%> islands inside them are only valid after this rendering step.
function action_translate_js()
	local name = HTTP.formvalue("f") or ""
	local src = name:match("^[%w_]+$") and fs.readfile("/www/luci-static/resources/openclash/js/" .. name .. ".js")
	if not src then
		HTTP.status(404, "Not Found")
		return
	end
	-- loadc is absent on the ucode-based LuCI, where the catalogs load with the language
	local i18n = require("luci.i18n")
	if i18n.loadc then i18n.loadc("openclash") end
	HTTP.prepare_content("application/javascript; charset=UTF-8")
	-- safe to cache long: the htm templates stamp the script URL per release
	HTTP.header("Cache-Control", "private, max-age=31536000, immutable")
	require("luci.template").render_string(src)
end

-- Serves the plugin's compiled phrase catalog so the browser can translate log lines
-- itself. The .lmo layout (values, then a 16-byte index entry per phrase, then the index
-- start) is the one read by tools/po2lmo/src/template_lmo.c; the client hashes a phrase
-- with the same sfh_hash to find its entry. Immutably cached per language and version,
-- like the rendered js bundles.
function action_translate_lmo()
	local lang = (HTTP.formvalue("l") or ""):lower()
	local i18n = require("luci.i18n")
	local dir = i18n.i18ndir or "/usr/lib/lua/luci/i18n/"
	local path
	for _, candidate in ipairs({ lang, lang:match("^(%a%a)") }) do
		if candidate and candidate:match("^[%a]+%-?[%a]*$") then
			path = dir .. "openclash." .. candidate .. ".lmo"
			if fs.access(path) then
				break
			end
			path = nil
		end
	end
	if not path then
		HTTP.status(404, "Not Found")
		return
	end
	HTTP.prepare_content("application/octet-stream")
	HTTP.header("Cache-Control", "private, max-age=31536000, immutable")
	HTTP.write(fs.readfile(path) or "")
end

function action_status()
	local status_data = action_conn_status(true)
	local rule_data = action_rule_mode(true)
	local oc_data = action_oc_settings(true)
	local proxy_data = action_proxy_info(true)

	local result = {
		-- status fields
		clash = status_data.clash,
		running = is_running(),
		daip = status_data.daip,
		dase = status_data.dase,
		db_foward_port = status_data.db_foward_port,
		db_foward_domain = status_data.db_foward_domain,
		db_forward_ssl = status_data.db_forward_ssl,
		dashboard_custom_url = dashboard_custom_url(),
		dashboard_custom_clash_compatible = dashboard_custom_clash_compatible(),
		cn_port = status_data.cn_port,
		yacd = is_dashboard_installed("/usr/share/openclash/ui/yacd"),
		dashboard = is_dashboard_installed("/usr/share/openclash/ui/dashboard"),
		metacubexd = is_dashboard_installed("/usr/share/openclash/ui/metacubexd"),
		zashboard = is_dashboard_installed("/usr/share/openclash/ui/zashboard"),
		core_type = fs.uci_get_config("config", "core_type") or "Meta",
		-- run_mode
		run_mode = mode(),
		-- rule_mode
		rule_mode = rule_data.mode,
		-- oc_settings
		meta_sniffer = oc_data.meta_sniffer,
		respect_rules = oc_data.respect_rules,
		oversea = oc_data.oversea,
		stream_unlock = oc_data.stream_unlock,
		-- proxy_info
		mixed_port = proxy_data.mixed_port,
		auth_user = proxy_data.auth_user,
		auth_pass = proxy_data.auth_pass,
	}

	HTTP.prepare_content("application/json")
	HTTP.write_json(result)
end

-- Streaming output. uhttpd forwards every write at once; the ucode based LuCI buffers
-- stdout instead, and that buffer is flushed whenever the request blocks on its popen
-- reader, so no filler chunk is needed to make a stream live. The first write still
-- disables the buffer as a safety net and tells nginx not to batch (X-Accel-Buffering).
-- pcall must never wrap the write itself: on old LuCI HTTP.write yields and Lua 5.1
-- cannot yield across a C call.
local stream_started = false

local function stream_chunk(data)
	if not stream_started then
		if L and L.http then
			L.http:header("X-Accel-Buffering", "no")
		else
			HTTP.header("X-Accel-Buffering", "no")
		end
		pcall(function() io.stdout:setvbuf("no") end)
		stream_started = true
	end
	if L and L.http then
		L.http:write(data)
	else
		HTTP.write(data)
	end
end


-- Line oriented writer for the NDJSON endpoints and the plain text streams.
local function stream_line(data)
	stream_chunk(data .. "\n")
end


-- Hands the child output over line by line; a last line that never got its newline
-- (killed child, progress without trailing "\n") is flushed instead of being dropped.
local function stream_reader_lines(reader, emit)
	local buf = ""
	while true do
		local chunk = reader()
		if not chunk then break end
		buf = buf .. chunk
		while true do
			local nl = buf:find("\n")
			if not nl then break end
			emit(buf:sub(1, nl - 1))
			buf = buf:sub(nl + 1)
		end
	end
	if buf ~= "" then emit(buf) end
end

function try_read(fd, maxlen)
	local pfds = {
		{ fd = fd, events = nixio.poll_flags("in", "hup", "err") }
	}
	local nfds = nixio.poll(pfds, 0)
	if nfds and nfds > 0 then
		local buf = fd:read(maxlen or 4096)
		if buf and #buf > 0 then
			return buf
		end
	end
	return nil
end

-- process_status answers whether any process command line matches name, which is a
-- grep pattern (service_running passes the init script path).
function process_status(name)
	local cmd = string.format("%s |grep %s |grep -v grep", fs.ps_cmd(), UTIL.shellquote(name))
	local result = SYS.exec(cmd)
	return result ~= nil and result ~= "" and not result:match("^%s*$")
end

-- One definition of "an updater or the restart it triggers is still running": every
-- updater keeps a PID file in the job registry until it exits, and the restart runs as
-- the init script. The watcher defines it as a shell function, the Lua side calls it once.
local OP_RUNNING_DEF =
	"if [ \"$(ps --version 2>&1 | grep -c procps-ng)\" -eq 1 ]; then PS_CMD='ps -efw'; else PS_CMD='ps -w'; fi; " ..
	"op_running() { ls /tmp/openclash_jobs.d 2>/dev/null | grep -q '^[0-9]' && return 0; " ..
	"[ \"$($PS_CMD | grep -v grep | grep -c '/etc/init.d/openclash')\" -gt 0 ]; }; "

-- start_log_op_running answers whether an updater or the restart it triggers can still
-- write the log.
local function start_log_op_running()
	return SYS.call(OP_RUNNING_DEF .. "op_running") == 0
end

-- The start-log session records its owning job in a sidecar written by log.sh, while the
-- job registry keeps active entries and .last for the job that most recently owned the log.
-- A replay window covers the redirect page load after a fast job has already finished.
local START_LOG_SOURCE = "/tmp/openclash_start.log.source"
local JOB_REGISTRY_DIR = "/tmp/openclash_jobs.d"
local START_LOG_REPLAY_WINDOW = 10

local function read_start_log_jobs()
	local active = {}
	for _, name in ipairs(fs.listdir(JOB_REGISTRY_DIR) or {}) do
		if name:match("^%d+$") then
			local pid, started = (nixio.fs.readfile(JOB_REGISTRY_DIR .. "/" .. name) or ""):match("^(%d+)%s+(%d+)")
			if pid then
				active[pid .. ":" .. started] = true
			end
		end
	end
	local last_id, _, last_end = (nixio.fs.readfile(JOB_REGISTRY_DIR .. "/.last") or ""):match("^(%S+)%s+(%d+)%s+(%d+)")
	local last = last_id and last_end and { id = last_id, finish = tonumber(last_end) } or nil
	local owner_id, owner_start = (nixio.fs.readfile(START_LOG_SOURCE) or ""):match("^(%S+)%s+(%d+)")
	local owner = owner_id and { id = owner_id, start = tonumber(owner_start) or 0 } or nil
	return active, last, owner
end

-- grep patterns for the script a viewer asked to follow; the bracket around the first
-- character keeps the pattern from matching grep itself
local function liveness_patterns(script)
	if script == "init" then
		return { "/etc/init.d/[o]penclash" }
	end
	local escaped = script:gsub("%.", "\\.")
	return { "[" .. escaped:sub(1, 1) .. "]" .. escaped:sub(2), "/etc/init.d/[o]penclash" }
end

-- A start-log session starts at the first line written after an operation entry
-- truncated the file; its clock is derived from that line, never from a click.
local function start_log_hash(text)
	local h = 0
	for i = 1, #text do
		h = (h * 31 + text:byte(i)) % 2147483647
	end
	return h
end

local function start_log_time(line)
	local y, mo, d, h, mi, se = line:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)")
	if not y then return nil end
	return os.time({
		year = tonumber(y), month = tonumber(mo), day = tonumber(d),
		hour = tonumber(h), min = tonumber(mi), sec = tonumber(se)
	})
end

-- One SSE frame. The id carries "<session token>-<line index>", so a reconnect tells
-- the server both which run the client was reading and how many lines it already has.
-- The whole frame goes out as one write: a frame is never split across chunks.
local function sse_frame(id, name, data)
	stream_chunk((id and ("id: " .. id .. "\n") or "") .. "event: " .. name .. "\ndata: " .. data .. "\n\n")
end

-- Reads the watch output and turns it into SSE frames (session/line/end/done) or, for
-- plain clients, raw lines closed by ##FINISHED##. ##OC-REPLAY-RESET## marks a new
-- session: the file was rewritten, so the line counter and the resume token restart.
-- Lines travel untranslated: the browser owns the phrase catalog, which keeps this
-- loop free of per-line table lookups (measured: 85% of the old refresh cost).
-- opts: { sse = bool, skip_token = "<hash>", skip_index = n }
local function stream_log_and_parse(reader, opts)
	local finished = false
	local replay_start = true
	local reset_next = false
	local token = nil
	local line_index = 0
	local first_ts = nil
	local last_ts = nil
	local session_first = nil
	local skip_token = opts.skip_token
	local skip_index = opts.skip_index or 0

	local function emit_session(reset)
		if not opts.sse then return end
		local age = first_ts and math.max(0, os.time() - first_ts) or 0
		sse_frame(nil, "session", string.format('{"token":%d,"age":%d,"reset":%d}', token or 0, age, reset and 1 or 0))
	end

	local function handle_line(line)
		line = line:gsub("^%s+", ""):gsub("%s+$", "")
		if line == "" then
			return
		end
		if line == "##OC-REPLAY-RESET##" then
			replay_start = true
			reset_next = true
			skip_token = nil
			skip_index = 0
			line_index = 0
			return
		end
		if line == "##FINISHED##" then
			finished = true
			if opts.sse then
				if first_ts and last_ts then
					sse_frame(nil, "end", string.format('{"duration":%d}', math.max(0, last_ts - first_ts)))
				end
				sse_frame(nil, "done", "{}")
			else
				stream_line("##FINISHED##")
			end
			return
		end
		if replay_start then
			token = start_log_hash(line)
			first_ts = start_log_time(line)
			last_ts = first_ts
			session_first = line
			local reset = reset_next or (skip_token ~= nil and tostring(token) ~= skip_token)
			emit_session(reset)
			replay_start = false
			reset_next = false
		end
		local ts = start_log_time(line)
		if ts then
			if first_ts == nil then first_ts = ts end
			last_ts = ts
		end
		line_index = line_index + 1
		local resume = skip_token ~= nil and tostring(token) == skip_token
		if resume and line_index <= skip_index then
			return
		end
		if opts.sse then
			sse_frame(tostring(token) .. "-" .. line_index, "line", line)
		else
			stream_line(line)
		end
	end

	stream_reader_lines(reader, handle_line)
	reader.kill()
	return finished, session_first
end

-- Streams the start log over SSE or plain text. A page-load probe (probe=1) uses the job
-- registry and the log's source sidecar: when a job runs and owns the log it tails from
-- the current session; when a job runs but the file still holds an earlier session (or is
-- empty) it skips that content and waits for the job to write its own first line. Without
-- a running job only the log of the job that just finished owning this session is replayed
-- inside a short window, which covers operations that finish before the redirect lands
-- (e.g. a geo database that reports No Change in about a second).
function action_start()
	-- script names reach a grep pattern and a string.format template, so only file-name characters pass
	local logfile = "/tmp/openclash_start.log"
	local sse = HTTP.formvalue("sse") == "1"
	if sse then
		HTTP.prepare_content("text/event-stream; charset=utf-8")
		HTTP.header("Cache-Control", "no-cache")
	else
		HTTP.prepare_content("text/plain; charset=utf-8")
	end
	-- the browser resends the last id it saw: "<session token>-<line index>", so a
	-- reconnect resumes the run it was reading instead of replaying from the top
	local last_id = HTTP.getenv("HTTP_LAST_EVENT_ID") or ""
	local resume_token, resume_index = last_id:match("^(%d+)%-(%d+)$")
	local fresh = HTTP.formvalue("fresh") == "1"
	-- "view" (and an empty name) means the caller only wants whatever session is on
	-- disk; any other name is the script that caller just started to follow
	local script = (HTTP.formvalue("script") or ""):gsub("[^%w_.%-]", "")
	local patterns = (script ~= "" and script ~= "view") and liveness_patterns(script) or nil
	-- a viewer that just started an operation must not replay a finished session: a run
	-- that is not live cannot own the file, even when its last line is still inside the
	-- settle window. EventSource repeats the whole URL on every reconnect, so a running
	-- operation's file must not be wiped here: its replay is skipped by line id and the
	-- tail survives
	if fresh and not start_log_op_running() then
		fs.writefile(logfile, "")
		fs.unlink(START_LOG_SOURCE)
	end

	local cmd
	local show_init = true
	if patterns then
		local pattern_cases = {}
		for idx, p in ipairs(patterns) do
			pattern_cases[#pattern_cases + 1] = string.format(
				"%d) %s | grep -v grep | grep \"%s\" | grep -v \"openclash_start\" | grep -c \"^\";;",
				idx, "$PS_CMD", p
			)
		end
		local check_fn = string.format(
			"check_liveness() { case \"$1\" in %s *) echo 0;; esac; }; ",
			table.concat(pattern_cases, " ")
		)
		cmd = string.format(
			"logfile='%s'; " ..
			check_fn ..
			"if [ \"$(ps --version 2>&1 | grep -c procps-ng)\" -eq 1 ]; then PS_CMD='ps -efw'; else PS_CMD='ps -w'; fi; " ..
			"bytes=$(wc -c < \"$logfile\" 2>/dev/null); bytes=${bytes:-0}; " ..
			"[ \"$bytes\" -gt 0 ] && tail -c +1 \"$logfile\" 2>/dev/null; " ..
			"first_line=$(head -n1 \"$logfile\" 2>/dev/null); " ..
			"seen=0; [ \"$bytes\" -gt 0 ] && seen=1; " ..
			"elapsed=0; i=1; miss=0; total=%d; " ..
			"while true; do " ..
			"new_bytes=$(wc -c < \"$logfile\" 2>/dev/null); new_bytes=${new_bytes:-0}; " ..
			"cur_first=$(head -n1 \"$logfile\" 2>/dev/null); " ..
			"if [ -n \"$cur_first\" ] && [ \"$cur_first\" != \"$first_line\" ]; then " ..
			"first_line=$cur_first; echo '##OC-REPLAY-RESET##'; tail -c +1 \"$logfile\" 2>/dev/null; bytes=$new_bytes; seen=1; " ..
			"elif [ \"$new_bytes\" -gt \"$bytes\" ] 2>/dev/null; then " ..
			"if [ -z \"$(tail -c 1 \"$logfile\" 2>/dev/null | tr -d '\\n')\" ]; then " ..
			"tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null; bytes=$new_bytes; " ..
			"else tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk '{ if (p) printf \"%%s\\n\", prev; prev = $0; p = 1 }'; " ..
			"bytes=$((new_bytes - $(tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk 'END { print length($0) }'))); " ..
			"fi; seen=1; " ..
			"elif [ \"$new_bytes\" -lt \"$bytes\" ] 2>/dev/null; then " ..
			"first_line=$(head -n1 \"$logfile\" 2>/dev/null); echo '##OC-REPLAY-RESET##'; " ..
			"if [ -z \"$(tail -c 1 \"$logfile\" 2>/dev/null | tr -d '\\n')\" ]; then " ..
			"tail -c +1 \"$logfile\" 2>/dev/null; bytes=$new_bytes; " ..
			"else tail -c +1 \"$logfile\" 2>/dev/null | awk '{ if (p) printf \"%%s\\n\", prev; prev = $0; p = 1 }'; " ..
			"bytes=$((new_bytes - $(tail -c +1 \"$logfile\" 2>/dev/null | awk 'END { print length($0) }'))); " ..
			"fi; seen=1; " ..
			"fi; " ..
			"found=0; i=1; " ..
			"while [ \"$i\" -le \"$total\" ]; do " ..
			"liveness=$(check_liveness \"$i\"); " ..
			"if [ \"$liveness\" -gt 0 ] 2>/dev/null; then found=1; seen=1; break; fi; " ..
			"i=$((i + 1)); " ..
			"done; " ..
			"if [ \"$found\" = \"1\" ]; then miss=0; " ..
			"if [ \"$elapsed\" -ge 50 ]; then exit 0; fi; " ..
			"else " ..
			"miss=$((miss + 1)); " ..
			"if [ \"$seen\" -eq 1 ] && [ \"$miss\" -ge 3 ]; then echo '##FINISHED##'; exit 0; fi; " ..
			"if [ \"$elapsed\" -ge 8 ]; then echo '##FINISHED##'; exit 0; fi; " ..
			"fi; " ..
			"sleep 1; elapsed=$((elapsed + 1)); " ..
			"done",
			logfile, #patterns
		)
	else
		if HTTP.formvalue("probe") == "1" then
			local st = nixio.fs.stat(logfile)
			local has_log = st and (tonumber(st.size) or 0) > 0
			local active, last, owner = read_start_log_jobs()
			local any_active = next(active) ~= nil
			if owner and owner.id ~= "direct" and active[owner.id] then
				show_init = has_log and true or false
			elseif owner and owner.id == "direct" then
				if not start_log_op_running() then
					if sse then
						sse_frame(nil, "done", "{}")
					else
						stream_line("##FINISHED##")
					end
					return
				end
				show_init = has_log and true or false
			elseif any_active or start_log_op_running() then
				show_init = false
			elseif has_log and owner and last and owner.id == last.id
				and os.time() - last.finish <= START_LOG_REPLAY_WINDOW then
				show_init = true
			else
				if sse then
					sse_frame(nil, "done", "{}")
				else
					stream_line("##FINISHED##")
				end
				return
			end
		end
		cmd = string.format(
			"logfile='%s'; " ..
			OP_RUNNING_DEF ..
			"bytes=$(wc -c < \"$logfile\" 2>/dev/null); bytes=${bytes:-0}; " ..
			"first_line=$(head -n1 \"$logfile\" 2>/dev/null); " ..
			"observed=0; show_init=%d; " ..
			"if [ \"$show_init\" -eq 1 ] && [ \"$bytes\" -gt 0 ]; then tail -c +1 \"$logfile\" 2>/dev/null; observed=1; fi; " ..
			"elapsed=0; idle=0; " ..
			"while true; do " ..
			"new_bytes=$(wc -c < \"$logfile\" 2>/dev/null); new_bytes=${new_bytes:-0}; " ..
			"cur_first=$(head -n1 \"$logfile\" 2>/dev/null); " ..
			"if [ -n \"$cur_first\" ] && [ \"$cur_first\" != \"$first_line\" ]; then " ..
			"first_line=$cur_first; echo '##OC-REPLAY-RESET##'; tail -c +1 \"$logfile\" 2>/dev/null; bytes=$new_bytes; observed=1; idle=0; " ..
			"elif [ \"$new_bytes\" -gt \"$bytes\" ] 2>/dev/null; then " ..
			"if [ -z \"$(tail -c 1 \"$logfile\" 2>/dev/null | tr -d '\\n')\" ]; then " ..
			"tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null; bytes=$new_bytes; " ..
			"else tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk '{ if (p) printf \"%%s\\n\", prev; prev = $0; p = 1 }'; " ..
			"bytes=$((new_bytes - $(tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk 'END { print length($0) }'))); " ..
			"fi; observed=1; idle=0; " ..
			"elif [ \"$new_bytes\" -lt \"$bytes\" ] 2>/dev/null; then " ..
			"first_line=$(head -n1 \"$logfile\" 2>/dev/null); echo '##OC-REPLAY-RESET##'; " ..
			"if [ -z \"$(tail -c 1 \"$logfile\" 2>/dev/null | tr -d '\\n')\" ]; then " ..
			"tail -c +1 \"$logfile\" 2>/dev/null; bytes=$new_bytes; " ..
			"else tail -c +1 \"$logfile\" 2>/dev/null | awk '{ if (p) printf \"%%s\\n\", prev; prev = $0; p = 1 }'; " ..
			"bytes=$((new_bytes - $(tail -c +1 \"$logfile\" 2>/dev/null | awk 'END { print length($0) }'))); " ..
			"fi; observed=1; idle=0; " ..
			"else idle=$((idle + 1)); fi; " ..
			"if [ \"$observed\" -eq 1 ] && [ \"$idle\" -ge 10 ] && ! op_running; then echo '##FINISHED##'; exit 0; fi; " ..
			"if [ \"$elapsed\" -ge 50 ]; then exit 0; fi; " ..
			"if [ \"$observed\" -eq 0 ] && [ \"$elapsed\" -ge 3 ] && ! op_running; then echo '##FINISHED##'; exit 0; fi; " ..
			"sleep 1; elapsed=$((elapsed + 1)); " ..
			"done",
			logfile, show_init and 1 or 0
		)
	end

	local reader = ltn12_popen(cmd)
	if not reader then return end

	if sse then
		-- the watch stops after 50s so the CGI never hangs: ask for a quick reconnect
		stream_chunk("retry: 1500\n\n")
	end

	local finished, watched_first = stream_log_and_parse(reader, {
		sse = sse,
		skip_token = resume_token,
		skip_index = tonumber(resume_index) or 0
	})
	-- clear the log once the watched run ended so a later page load cannot replay it;
	-- the first-line check keeps a session started in the same moment from being wiped
	if patterns and finished then
		local now_first = (fs.readfile(logfile) or ""):match("^([^\n]*)") or ""
		if now_first == "" or (watched_first and now_first == watched_first) then
			fs.writefile(logfile, "")
			fs.unlink(START_LOG_SOURCE)
		end
	end
end

function action_update()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		coremodel = coremodel(),
		corever = corever(),
		release_branch = release_branch(),
		smart_enable = smart_enable(),
		oix_core = is_oix(),
		pkg_type = fs.pkg_type(),
		coremetacv = coremetacv(),
		opcv = opcv(),
		github_address_mod = fs.uci_get_config("config", "github_address_mod") or "0",
		cdn_list = fs.cdn_list();
	})
end

function action_save_github_address_mod()
	local value = HTTP.formvalue("value") or ""
	uci:set("openclash", "config", "github_address_mod", value)
	uci:commit("openclash")
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		success = true;
	})
end

function action_save_custom_addr()
	local addr = HTTP.formvalue("addr") or ""
	addr = addr:gsub("^%s+", ""):gsub("%s+$", "")
	local success = false
	if addr ~= "" and #addr <= 256 and addr:match("^https?://%S+$") then
		local list = {}
		local seen = {}
		local custom = uci:get("openclash", "config", "github_addr_custom")
		if type(custom) == "table" then
			for _, v in ipairs(custom) do
				if v ~= "" and not seen[v] then
					seen[v] = true
					list[#list + 1] = v
				end
			end
		elseif type(custom) == "string" then
			for v in custom:gmatch("%S+") do
				if not seen[v] then
					seen[v] = true
					list[#list + 1] = v
				end
			end
		end
		if not seen[addr] then
			list[#list + 1] = addr
			uci:set_list("openclash", "config", "github_addr_custom", list)
			uci:commit("openclash")
		end
		success = true
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		success = success;
	})
end

function action_last_version()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		corelv = corelv(),
		oplv = oplv();
	})
end

function action_opupdate()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		opup = opup();
	})
end

function action_check_core()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		core_status = check_core();
	})
end

function action_coreupdate()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		coreup = coreup();
	})
end

function action_close_all_connection()
	return SYS.call("sh /usr/share/openclash/openclash_history_get.sh 'close_all_conection'")
end

function action_reload_firewall()
	return SYS.call("/etc/init.d/openclash reload 'manual' >/dev/null 2>&1 &")
end

function action_download_rule()
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		rule_download_status = download_rule();
	})
end

-- Incremental tail of the runtime log. The page sends the byte offset it already holds
-- and gets everything after it verbatim: the OC/core split, the mihomo header noise,
-- the phrase translation and line accounting all run in the browser now. Normal polls
-- seek to pos and read only the new bytes; reading the whole file and scanning it for
-- newlines cost ~80ms of router CPU per poll on oc140. The full-file pass stays on the
-- initial/reset response only, because plugin_log must collect the latest plugin lines
-- from the whole file even when the core tail is truncated to LOG_TAIL_LIMIT.
local LOG_TAIL_LIMIT = 512 * 1024
local LOG_LINE_LIMIT = 5000

-- Returns the last limit plugin lines (complete lines only) in file order, plus the
-- newline count of data (trailing unterminated line not counted, matching gsub).
local function extract_plugin_log_lines(data, limit)
	local buffer, start, count = {}, 1, 0
	local pos, line_count = 1, 0
	while true do
		local nl = data:find("\n", pos, true)
		if not nl then break end
		line_count = line_count + 1
		if data:find("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d", pos) then
			if count < limit then
				buffer[count + 1] = data:sub(pos, nl - 1)
				count = count + 1
			else
				buffer[start] = data:sub(pos, nl - 1)
				start = start + 1
				if start > limit then start = 1 end
			end
		end
		pos = nl + 1
	end
	if count == 0 then return "", line_count end
	local out = {}
	if count < limit then
		for i = 1, count do out[i] = buffer[i] end
	else
		for i = 0, count - 1 do
			out[#out + 1] = buffer[(start - 1 + i) % limit + 1]
		end
	end
	return table.concat(out, "\n"), line_count
end

function action_refresh_log()
	local logfile = "/tmp/openclash.log"
	local pos = tonumber(HTTP.formvalue("pos")) or 0
	local initial_param = HTTP.formvalue("initial")
	local initial = initial_param == "1" or (initial_param == nil and pos == 0)
	local limit = tonumber(HTTP.formvalue("limit")) or LOG_LINE_LIMIT
	if limit < 2 or limit > LOG_LINE_LIMIT then
		limit = LOG_LINE_LIMIT
	end
	local prev_size = tonumber(HTTP.formvalue("size"))
	local file = io.open(logfile, "rb")
	local size = 0
	if file then
		size = file:seek("end") or 0
	end
	local reset = pos > size or (prev_size ~= nil and size < prev_size)
	if not reset and pos > 0 and file then
		file:seek("set", pos - 1)
		if file:read(1) ~= "\n" then
			reset = true
		end
	end
	local response
	if initial or reset then
		if file then
			file:close()
			file = nil
		end
		local data = fs.readfile(logfile) or ""
		size = #data
		local total_lines
		local plugin_log
		plugin_log, total_lines = extract_plugin_log_lines(data, limit)
		if reset then pos = 0 end
		-- the initial/reset response only needs the tail; start at a line boundary
		if pos == 0 and size > LOG_TAIL_LIMIT then
			pos = data:find("\n", size - LOG_TAIL_LIMIT, true) or size
		end
		local chunk = data:sub(pos + 1)
		-- never hand out a partial line: it is re-read once its newline arrived
		local cut = chunk:match(".*()\n") or 0
		response = {
			pos = pos + cut,
			size = size,
			total_lines = total_lines,
			reset = reset,
			log = chunk:sub(1, cut),
			plugin_log = plugin_log,
		}
	elseif file then
		if pos == 0 and size > LOG_TAIL_LIMIT then
			local tail_start = size - LOG_TAIL_LIMIT - 1
			file:seek("set", tail_start)
			local tail = file:read("*a") or ""
			local nl = tail:find("\n", 1, true)
			pos = nl and (tail_start + nl) or size
		end
		file:seek("set", pos)
		local chunk = file:read("*a") or ""
		file:close()
		file = nil
		local cut = chunk:match(".*()\n") or 0
		response = {
			pos = pos + cut,
			size = size,
			reset = false,
			log = chunk:sub(1, cut),
		}
	else
		response = {
			pos = 0,
			size = 0,
			reset = false,
			log = "",
		}
	end
	if file then file:close() end
	HTTP.prepare_content("application/json")
	HTTP.write_json(response)
end

function action_del_log()
	local log_type = HTTP.formvalue("type")
	if log_type == "debug" then
		SYS.exec(": > /tmp/openclash_debug.log")
	else
		SYS.exec(": > /tmp/openclash.log")
	end
	return
end

function action_del_start_log()
	fs.writefile("/tmp/openclash_start.log", "")
   fs.unlink(START_LOG_SOURCE)
end

function action_diag_connection()
	local addr = HTTP.formvalue("addr")
	if addr and (datatype.hostname(addr) or datatype.ipaddr(addr)) then
		HTTP.prepare_content("text/plain")
		local reader = ltn12_popen(string.format("/usr/share/openclash/openclash_debug_getcon.lua %s", UTIL.shellquote(addr)))
		if not reader then return end
		stream_reader_lines(reader, stream_line)
		reader.kill()
		return
	end
	HTTP.status(500, "Bad address")
end

function action_diag_dns()
	local addr = HTTP.formvalue("addr")
	if addr and datatype.hostname(addr) then
		HTTP.prepare_content("text/plain")
		local reader = ltn12_popen(string.format("/usr/share/openclash/openclash_debug_dns.lua %s", UTIL.shellquote(addr)))
		if not reader then return end
		stream_reader_lines(reader, stream_line)
		reader.kill()
		return
	end
	HTTP.status(500, "Bad address")
end

function action_gen_debug_logs()
	HTTP.prepare_content("text/plain; charset=utf-8")
	local logfile = "/tmp/openclash_debug.log"

	local cmd = string.format(
		"logfile='%s'; : > \"$logfile\"; " ..
		"/usr/share/openclash/openclash_debug.sh >/dev/null 2>&1 & DEBUG_PID=$!; " ..
		"bytes=0; elapsed=0; while true; do " ..
		"new_bytes=$(wc -c < \"$logfile\" 2>/dev/null); new_bytes=${new_bytes:-0}; " ..
		"if [ \"$new_bytes\" -gt \"$bytes\" ] 2>/dev/null; then " ..
		"if [ \"$(tail -c 1 \"$logfile\" 2>/dev/null)\" = \"$(printf '\\n')\" ]; then " ..
		"tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null; bytes=$new_bytes; " ..
		"else tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk '{ if (p) printf \"%%s\\n\", prev; prev = $0; p = 1 }'; " ..
		"bytes=$((new_bytes - $(tail -c +$((bytes + 1)) \"$logfile\" 2>/dev/null | awk 'END { print length($0) }'))); " ..
		"fi; elapsed=0; fi; " ..
		"if ! kill -0 $DEBUG_PID 2>/dev/null; then " ..
		"exit 0; " ..
		"fi; sleep 1; elapsed=$((elapsed + 1)); " ..
		"if [ $elapsed -ge 60 ]; then exit 0; fi; done",
		logfile
	)
	local reader = ltn12_popen(cmd)
	if not reader then return end
	stream_reader_lines(reader, stream_line)
	reader.kill()
end

function action_get_debug_logs()
	local logfile = "/tmp/openclash_debug.log"
	if not fs.access(logfile) then
		return
	end
	HTTP.prepare_content("text/plain; charset=utf-8")
	local reader = ltn12_popen("exec cat '" .. logfile .. "'")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup()
	local reader = ltn12_popen(fs.backup_command("."))

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup_ex_core()
	local reader = ltn12_popen(fs.backup_command(".", "core"))

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-Exclude-Cores-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup_only_config()
	local reader = ltn12_popen("exec tar -C '/etc/openclash' -cz './config' 2>/dev/null")

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-Config-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup_only_core()
	local reader = ltn12_popen("exec tar -C '/etc/openclash' -cz './core' 2>/dev/null")

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-Cores-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup_only_rule()
	local reader = ltn12_popen("exec tar -C '/etc/openclash' -cz './rule_provider' 2>/dev/null")

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-Only-Rule-Provider-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function action_backup_only_proxy()
	local reader = ltn12_popen(fs.backup_command("./proxy_provider"))

	HTTP.header(
		'Content-Disposition', 'attachment; filename="Backup-OpenClash-Proxy-Provider-%s-%s-%s.tar.gz"' %{
			device_name, device_arh, os.date("%Y-%m-%d-%H-%M-%S")
		})

	HTTP.prepare_content("application/x-targz")
	luci.ltn12.pump.all(reader, HTTP.write)
	reader.kill()
end

function ltn12_popen(command)
	local fdi, fdo = nixio.pipe()
	if not fdi or not fdo then return nil end

	local pid = nixio.fork()

	if pid > 0 then
		fdo:close()
		local reaped = false

		local function pipe_read()
			local ok_r, buffer = pcall(try_read, fdi, 16384)
			if ok_r and buffer then
				return buffer
			end

			if not reaped then
				local ok_w, wpid = pcall(nixio.waitpid, pid, "nohang")
				if ok_w and wpid then
					reaped = true
				end
			end

			if reaped then
				local ok_l, last = pcall(try_read, fdi, 16384)
				if ok_l and last then
					return last
				end
				pcall(fdi.close, fdi)
				return nil
			else
				nixio.nanosleep(0, 50000000)
				return ""
			end
		end

		local function pipe_kill()
			if not reaped then
				pcall(nixio.kill, pid, nixio.const.SIGTERM)
				nixio.nanosleep(0, 100000000)
				pcall(nixio.kill, pid, nixio.const.SIGKILL)
				nixio.waitpid(pid)
				reaped = true
			end
			pcall(fdi.close, fdi)
		end

		-- Lua 5.1 does not allow setting fields on functions.
		-- Use a callable table: reader() invokes __call, reader.kill() is a table field.
		local wrapper = { kill = pipe_kill }
		setmetatable(wrapper, { __call = function(_, ...) return pipe_read(...) end })
		return wrapper
	elseif pid == 0 then
		nixio.dup(fdo, nixio.stdout)
		fdi:close()
		fdo:close()
		nixio.exec("/bin/sh", "-c", command)
		os.exit(127)
	else
		fdi:close()
		fdo:close()
		return nil
	end
end

-- Only the plugin's own directories may be written, and the directory comes from this
-- table instead of the request; names are validated by is_safe_filename().
local plugin_file_dirs = {
	["/etc/openclash/config/"] = true,
	["/etc/openclash/proxy_provider/"] = true,
	["/etc/openclash/rule_provider/"] = true,
}

-- Creates the file only when the name is still free; an existing config must not be truncated.
local function create_new_file(file_path)
	if file_path:match("^/etc/openclash/config/") then
		local alias = fs.age_config_name(file_path)
		local _, err = fs.get_age_keys(alias, uci, file_path)
		if err then
			HTTP.status(409, "A file with this name already exists")
			return false
		end
	end
	local file, err = nixio.open(file_path, nixio.open_flags("wronly", "creat", "excl"))
	if file then
		file:close()
		return true
	end
	if err == nixio.const.EEXIST then
		HTTP.status(409, "A file with this name already exists")
	else
		HTTP.status(500, "Create File Failed")
	end
	return false
end

function create_file()
	local file_name = HTTP.formvalue("filename")
	local file_dir = HTTP.formvalue("filepath")
	if not plugin_file_dirs[file_dir] or not is_safe_filename(file_name) then
		HTTP.status(400, "Invalid file path")
		return
	end
	local created
	if file_dir == "/etc/openclash/config/" then
		created = fs.with_config_lock(function()
			local profile = require("luci.openclash_profiles").find(file_dir .. file_name, fs, uci)
			if profile and profile.remote then
				HTTP.status(409, "Target configuration already belongs to a subscription")
				return false
			end
			return create_new_file(file_dir .. file_name)
		end)
	else
		created = create_new_file(file_dir .. file_name)
	end
	if not created then return end
	local sub_overwrite_url = HTTP.formvalue("sub_overwrite_url") or ""
	if file_dir == "/etc/openclash/config/" and sub_overwrite_url ~= "" then
		fs.apply_sub_overwrite_links(sub_overwrite_url, (file_name:gsub("%.ya?ml$", "")), file_dir .. file_name, "auto")
	end
end

function rename_file()
	local new_file_name = HTTP.formvalue("new_file_name")
	local file_path = HTTP.formvalue("file_path")
	local old_file_name = HTTP.formvalue("file_name")
	if not plugin_file_dirs[file_path] or not is_safe_filename(old_file_name) or not is_safe_filename(new_file_name) then
		HTTP.status(400, "Invalid file path")
		return
	end
	local old_file_path = file_path .. old_file_name
	if file_path == "/etc/openclash/config/" and not new_file_name:match("%.ya?ml$") then
		HTTP.status(400, "Configuration file must have a .yaml or .yml extension")
		return
	end
	local new_file_path = file_path .. new_file_name
	local config = file_path == "/etc/openclash/config/"
	local function move()
		if not fs.isfile(old_file_path) then
			HTTP.status(404, "File not found")
			return true
		end
		if old_file_path == new_file_path then return true end
		if config then
			if require("luci.openclash_profiles").running_name(nixio.fs, SYS) == old_file_name then
				HTTP.status(409, "Switch and apply another configuration before renaming the running configuration")
				return true
			end
			-- Automatic updates always write <name>.yaml, including before the first download.
			local target = fs.age_config_name(new_file_name)
			local conflict = false
			if target ~= fs.age_config_name(old_file_name) then
				local keys, err = fs.get_age_keys(target, uci, new_file_name)
				if err then return false end
				conflict = keys.section ~= nil
			end
			local _, err = uci:foreach("openclash", "config_subscribe", function(s)
				local download = (s.name or "config") .. ".yaml"
				if (download == old_file_name and new_file_name ~= target .. ".yaml") or download == new_file_name then
					conflict = true
				end
			end)
			if err then return false end
			if conflict then
				HTTP.status(409, "A file with this name already exists")
				return true
			end
		end
		if not create_new_file(new_file_path) then return true end
		if not os.rename(old_file_path, new_file_path) then
			fs.unlink(new_file_path)
			return false
		end
		if config then
			if not fs.commit_config_change(uci, function()
				return fs.migrate_config(uci, old_file_path, new_file_path, false)
			end) then
				os.rename(new_file_path, old_file_path)
				return false
			end
			fs.rename_config_history(old_file_path, new_file_path)
			local old_run_file_path = "/etc/openclash/" .. old_file_name
			if fs.isfile(old_run_file_path) then
				fs.rename(old_run_file_path, "/etc/openclash/" .. new_file_name)
			end
			SYS.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")
		end
		HTTP.status(200, "Rename File Successful")
		return true
	end
	if not fs.with_config_lock(move) then HTTP.status(500, "Rename File Failed") end
end

-- The probe prints while curl children still hold stdout, so the stream must end on the
-- script's own exit instead of waiting for EOF: ltn12_popen reaps the direct child and
-- closes the pipe, which io.popen could not do without a ps fork after every line.
function manual_stream_unlock_test()
	local type = HTTP.formvalue("type")
	local cmd = string.format('/usr/share/openclash/openclash_streaming_unlock.lua %s', UTIL.shellquote(type))
	if HTTP.formvalue("result") == "1" then
		cmd = cmd .. ' "result"'
	end
	HTTP.prepare_content("text/plain; charset=utf-8")
	local reader = ltn12_popen(cmd)
	if not reader then
		HTTP.status(500, "Something Wrong While Testing...")
		return
	end
	stream_reader_lines(reader, function(line)
		if line ~= "" then stream_line(line) end
	end)
	reader.kill()
end

function all_proxies_stream_test()
	local type = HTTP.formvalue("type")
	HTTP.prepare_content("text/plain; charset=utf-8")
	local reader = ltn12_popen(string.format('/usr/share/openclash/openclash_streaming_unlock.lua %s "all"', UTIL.shellquote(type)))
	if not reader then
		HTTP.status(500, "Something Wrong While Testing...")
		return
	end
	stream_reader_lines(reader, function(line)
		if line ~= "" then stream_line(line) end
	end)
	reader.kill()
end

function action_announcement()
	if not fs.access("/tmp/openclash_announcement") or fs.readfile("/tmp/openclash_announcement") == "" or fs.mtime("/tmp/openclash_announcement") < (os.time() - 86400) then
		local HTTP_CODE = SYS.exec("curl -SsL -m 5 -w '%{http_code}' -o /tmp/openclash_announcement https://raw.githubusercontent.com/vernesong/OpenClash/dev/announcement 2>/dev/null")
		if HTTP_CODE ~= "200" then
			fs.unlink("/tmp/openclash_announcement")
		end
	end
	local info = SYS.exec("cat /tmp/openclash_announcement 2>/dev/null") or ""
	HTTP.prepare_content("application/json")
	HTTP.write_json({
		content = info;
	})
end

function action_myip_check()
	local result = {}
	local random = math.random(100000000)
	HTTP.prepare_content("text/plain; charset=utf-8")

	local services = {
		{
			name = "pcol",
			url = string.format("https://whois.pconline.com.cn/ipJson.jsp?json=true&z=%d", random),
			parser = function(data)
				if data and data ~= "" then
					-- json.parse tolerates GBK bytes in string values (JSON structure is ASCII)
					local ok, parsed = pcall(json.parse, data)
					if ok and parsed and parsed.ip then
						local geo_parts = {}
						if parsed.pro and parsed.pro ~= "" then
							table.insert(geo_parts, parsed.pro)
						end
						if parsed.city and parsed.city ~= "" then
							table.insert(geo_parts, parsed.city)
						end
						if parsed.addr and parsed.addr ~= "" then
							local isp = string.match(parsed.addr, "%s(%S+)$")
							if isp then
								table.insert(geo_parts, isp)
							end
						end
						local geo = table.concat(geo_parts, " ")
						return {
							ip = parsed.ip,
							geo = HTTP.urlencode(geo),
							raw = true
						}
					end
				end
				return nil
			end
		},
		{
			name = "ipip",
			url = string.format("http://myip.ipip.net?z=%d", random),
			parser = function(data)
				if data and data ~= "" then
					local ip = string.match(data, "当前 IP：([%x:%.]+)")
					local geo = string.match(data, "来自于：(.+)")

					if ip and geo then
						geo = string.gsub(geo, "%s+", " ")
						geo = string.gsub(geo, "^%s*(.-)%s*$", "%1")

						return {
							ip = ip,
							geo = geo
						}
					end
				end
				return nil
			end
		},
		{
			name = "ipsb",
			url = string.format("https://api.ip.sb/geoip?z=%d", random),
			parser = function(data)
				if data and data ~= "" then
					local ok, ipsb_json = pcall(json.parse, data)
					if ok and ipsb_json and ipsb_json.ip then
						local geo_parts = {}
						if ipsb_json.country and ipsb_json.country ~= "" then
							table.insert(geo_parts, ipsb_json.country)
						end
						if ipsb_json.isp and ipsb_json.isp ~= "" then
							table.insert(geo_parts, ipsb_json.isp)
						end

						return {
							ip = ipsb_json.ip,
							geo = table.concat(geo_parts, " ")
						}
					end
				end
				return nil
			end
		},
		{
			name = "ipify",
			url = string.format("https://api.ipify.org/?format=json&z=%d", random),
			parser = function(data)
				if data and data ~= "" then
					local ok, ipify_json = pcall(json.parse, data)
					if ok and ipify_json and ipify_json.ip then
						return {
							ip = ipify_json.ip,
							geo = ""
						}
					end
				end
				return nil
			end
		}
	}

	local function create_concurrent_query(service)
		local fdi, fdo = nixio.pipe()
		if not fdi or not fdo then
			return nil
		end

		local cmd = string.format(
			'curl -SsL -m 10 -A "%s" "%s" 2>/dev/null',
			fs.user_agent, service.url
		)

		local pid = nixio.fork()

		if pid > 0 then
			fdo:close()
			return {
				pid = pid,
				service_name = service.name,
				fdi = fdi,
				closed = false,
				reader = function()
					return try_read(fdi, 4096)
				end,
				close = function()
					if fdi and not fdi.closed then
						pcall(fdi.close, fdi)
						fdi.closed = true
					end
				end
			}
		elseif pid == 0 then
			nixio.dup(fdo, nixio.stdout)
			fdi:close()
			fdo:close()

			nixio.exec("/bin/sh", "-c", cmd)
		else
			if fdi then fdi:close() end
			if fdo then fdo:close() end
			return nil
		end
	end

	local queries = {}
	local pending_services = {}
	local MAX_CONCURRENT = 3

	for _, service in ipairs(services) do
		table.insert(pending_services, service)
	end

	for _ = 1, MAX_CONCURRENT do
		if #pending_services == 0 then break end
		local s = table.remove(pending_services, 1)
		local query = create_concurrent_query(s)
		if query then
			queries[s.name] = {
				query = query,
				parser = s.parser,
				data = ""
			}
		end
	end

	if next(queries) == nil then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			error = "Failed to create any queries"
		})
		return
	end

	local max_iterations = 150
	local iteration = 0
	local delay = 50000000
	local completed = {}

	while iteration < max_iterations do
		iteration = iteration + 1
		local new_queries = {}

		for name, info in pairs(queries) do
			if not completed[name] then
				local ok_w, wpid = pcall(nixio.waitpid, info.query.pid, "nohang")
				local ok_r, buffer = pcall(info.query.reader)

				if ok_r and buffer then
					info.data = info.data .. buffer
				end

				if ok_w and wpid then
					pcall(info.query.close)
					completed[name] = true

					local parsed_result = info.parser(info.data)
					if parsed_result then
						result[name] = parsed_result
						local ok_j, jdata = pcall(json.stringify, {
							service = name,
							ip = parsed_result.ip,
							geo = parsed_result.geo,
							raw = parsed_result.raw
						})
						if ok_j and jdata then stream_line(jdata) end
					end

					while #pending_services > 0 do
						local next_s = table.remove(pending_services, 1)
						local next_q = create_concurrent_query(next_s)
						if next_q then
							new_queries[next_s.name] = {
								query = next_q,
								parser = next_s.parser,
								data = ""
							}
							break
						end
					end
				else
					local ok_k, still_running = pcall(nixio.kill, info.query.pid, 0)
					if not (ok_k and still_running) then
						pcall(info.query.close)
						completed[name] = true

						local parsed_result = info.parser(info.data)
						if parsed_result then
							result[name] = parsed_result
							local ok_j, jdata = pcall(json.stringify, {
								service = name,
								ip = parsed_result.ip,
								geo = parsed_result.geo,
								raw = parsed_result.raw
							})
							if ok_j and jdata then stream_line(jdata) end
						end

						while #pending_services > 0 do
							local next_s = table.remove(pending_services, 1)
							local next_q = create_concurrent_query(next_s)
							if next_q then
								new_queries[next_s.name] = {
									query = next_q,
									parser = next_s.parser,
									data = ""
								}
								break
							end
						end
					end
				end
			end
		end

		for name, _ in pairs(queries) do
			if completed[name] then
				queries[name] = nil
			end
		end
		for name, info in pairs(new_queries) do
			queries[name] = info
		end

		if next(queries) == nil then
			break
		end

		nixio.nanosleep(0, delay)
		delay = math.min(delay * 2, 200000000)
	end

	for name, info in pairs(queries) do
		if not completed[name] then
			result[name] = { ip = "", geo = "", error = "timeout" }
			stream_line(json.stringify({ service = name, error = "timeout" }))
			pcall(nixio.kill, info.query.pid, nixio.const.SIGTERM)
			local reaped = false
			for _ = 1, 20 do
				local ok_w, wpid = pcall(nixio.waitpid, info.query.pid, "nohang")
				if ok_w and wpid then reaped = true break end
				local ok_k, alive = pcall(nixio.kill, info.query.pid, 0)
				if not (ok_k and alive) then
					pcall(nixio.waitpid, info.query.pid, 0)
					reaped = true
					break
				end
				nixio.nanosleep(0, 50000000)
			end
			if not reaped then
				pcall(nixio.kill, info.query.pid, nixio.const.SIGKILL)
				pcall(nixio.waitpid, info.query.pid, 0)
			end
			pcall(info.query.close)
		end
	end

	if result.ipify and result.ipify.ip and result.ipify.ip ~= "" then
		local geo_cmd = string.format(
			'wget -q -T 10 -O - -U %s %s 2>/dev/null',
			UTIL.shellquote(fs.user_agent), UTIL.shellquote("https://api.ip.sb/geoip/" .. result.ipify.ip)
		)
		local geo_data = SYS.exec(geo_cmd)

		if geo_data and geo_data ~= "" then
			local ok_geo, geo_json = pcall(json.parse, geo_data)
			if ok_geo and geo_json and geo_json.ip then
				local geo_parts = {}
				if geo_json.country and geo_json.country ~= "" then
					table.insert(geo_parts, geo_json.country)
				end
				if geo_json.isp and geo_json.isp ~= "" then
					table.insert(geo_parts, geo_json.isp)
				end
				local geo = table.concat(geo_parts, " ")
				result.ipify.geo = geo
				stream_line(json.stringify({ service = "ipify", geo = geo }))
			end
		end
	end

	stream_line(json.stringify({ complete = true }))
end

function latency_test(addr, on_result)
	local result = { success = false, response_time = 0, error = "" }

	if not addr then
		result.error = "Missing domain parameter"
		return result
	end

	if addr:match("^https?://") then
		addr = addr:gsub("^https?://([^/]+)/?.*$", "%1")
	end

	local urls = {}
	table.insert(urls, "https://" .. addr .. "/favicon.ico")
	table.insert(urls, "https://" .. addr)

	local queries = {}
	for _, test_url in ipairs(urls) do
		local fdi, fdo = nixio.pipe()
		if fdi and fdo then
			local cmd = string.format(
				'curl -sI -m 10 --connect-timeout 3 -w "%%{http_code},%%{time_total},%%{time_connect},%%{time_appconnect}" %s -o /dev/null 2>/dev/null',
				UTIL.shellquote(test_url)
			)
			local pid = nixio.fork()
			if pid > 0 then
				fdo:close()
				table.insert(queries, { pid = pid, fdi = fdi, data = "" })
			elseif pid == 0 then
				nixio.dup(fdo, nixio.stdout)
				fdi:close()
				fdo:close()
				nixio.exec("/bin/sh", "-c", cmd)
			else
				if fdi then fdi:close() end
				if fdo then fdo:close() end
			end
		end
	end

	local function parse_output(data)
		if not data or data == "" then
			return nil, "No response"
		end
		local http_code, time_total, time_connect, time_appconnect =
			data:match("(%d+),([%d%.]+),([%d%.]+),([%d%.]+)")
		if not http_code then
			http_code, time_total, time_appconnect = data:match("(%d+),([%d%.]+),([%d%.]+)")
		end
		if http_code and tonumber(http_code) then
			local code = tonumber(http_code)
			local rt = 0
			if time_appconnect and tonumber(time_appconnect) > 0 then
				rt = math.floor(tonumber(time_appconnect) * 1000)
			elseif time_connect and tonumber(time_connect) > 0 then
				rt = math.floor(tonumber(time_connect) * 1000)
			else
				rt = math.floor((tonumber(time_total) or 0) * 1000)
			end
			if (code >= 200 and code < 400) or code == 403 or code == 404 then
				return rt, nil
			else
				return rt, "HTTP " .. code
			end
		end
		return nil, "Invalid response"
	end

	local completed = {}
	local delay = 50000000
	local max_iter = 140
	local iter = 0
	local first_success = nil
	local last_failure = { response_time = 0, error = "No response" }

	while iter < max_iter do
		iter = iter + 1
		for i, q in ipairs(queries) do
			if not completed[i] then
				local ok_r, buf = pcall(try_read, q.fdi, 4096)
				if ok_r and buf then q.data = q.data .. buf end
				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				if ok_w and wpid then
					while true do
						local ok_b, b = pcall(try_read, q.fdi, 4096)
						if not ok_b or not b then break end
						q.data = q.data .. b
					end
					pcall(q.fdi.close, q.fdi)
					completed[i] = true
					local rt, err = parse_output(q.data)
					if rt and not err then
						if not first_success then
							first_success = rt
						end
					else
						last_failure.response_time = rt or 0
						last_failure.error = err or "No response"
					end
				else
					local ok_k, alive = pcall(nixio.kill, q.pid, 0)
					if not (ok_k and alive) then
						while true do
							local ok_b, b = pcall(try_read, q.fdi, 4096)
							if not ok_b or not b then break end
							q.data = q.data .. b
						end
						pcall(q.fdi.close, q.fdi)
						completed[i] = true
						local rt, err = parse_output(q.data)
						if rt and not err then
							if not first_success then
								first_success = rt
							end
						else
							last_failure.response_time = rt or 0
							last_failure.error = err or "No response"
						end
					end
				end
			end
		end

		if first_success then
			for i, q in ipairs(queries) do
				if not completed[i] then
					pcall(nixio.kill, q.pid, nixio.const.SIGTERM)
					local reaped = false
					for _ = 1, 20 do
						local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
						if ok_w and wpid then reaped = true break end
						local ok_k, alive = pcall(nixio.kill, q.pid, 0)
						if not (ok_k and alive) then
							pcall(nixio.waitpid, q.pid, 0)
							reaped = true
							break
						end
						nixio.nanosleep(0, 50000000)
					end
					if not reaped then
						pcall(nixio.kill, q.pid, nixio.const.SIGKILL)
						pcall(nixio.waitpid, q.pid, 0)
					end
					pcall(q.fdi.close, q.fdi)
				end
			end
			result.success = true
			result.response_time = first_success
			result.error = ""
			if on_result then on_result(result) end
			return result
		end

		local remaining = 0
		for i, _ in ipairs(queries) do
			if not completed[i] then remaining = remaining + 1 end
		end
		if remaining == 0 then break end

		nixio.nanosleep(0, delay)
		delay = math.min(delay * 2, 200000000)
	end

	for i, q in ipairs(queries) do
		if not completed[i] then
			pcall(nixio.kill, q.pid, nixio.const.SIGTERM)
			local reaped = false
			for _ = 1, 20 do
				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				if ok_w and wpid then reaped = true break end
				local ok_k, alive = pcall(nixio.kill, q.pid, 0)
				if not (ok_k and alive) then
					pcall(nixio.waitpid, q.pid, 0)
					reaped = true
					break
				end
				nixio.nanosleep(0, 50000000)
			end
			if not reaped then
				pcall(nixio.kill, q.pid, nixio.const.SIGKILL)
				pcall(nixio.waitpid, q.pid, 0)
			end
			pcall(q.fdi.close, q.fdi)
		end
	end

	result.success = false
	result.response_time = last_failure.response_time
	result.error = last_failure.error
	if on_result then on_result(result) end
	return result
end

local unlock_service_keys = { "prime_video", "bahamut", "bilibili", "claude", "dazn", "discovery", "disney", "gemini", "google", "hbo_max", "netflix", "openai", "paramount", "spotify", "steam", "tvb", "ytb" }
local unlock_service_labels = {
	prime_video = "Amazon Prime Video",
	bahamut = "Bahamut Anime",
	bilibili = "Bilibili",
	claude = "Claude",
	dazn = "DAZN",
	discovery = "Discovery Plus",
	disney = "Disney Plus",
	gemini = "Gemini",
	google = "Google Service",
	hbo_max = "HBO Max",
	netflix = "Netflix",
	openai = "OpenAI",
	paramount = "Paramount Plus",
	spotify = "Spotify",
	steam = "Steam",
	tvb = "TVB Anywhere+",
	ytb = "YouTube Premium",
}
local unlock_service_default = { "netflix", "ytb", "openai", "claude" }

function action_unlock_check()
	local service = HTTP.formvalue("service")
	local services = {}
	if service and service ~= "" then
		for _, name in ipairs(unlock_service_keys) do
			if name == service then
				services[#services + 1] = name
			end
		end
	else
		local selected = uci:get("openclash", "config", "unlock_check_services") or ""
		local seen = {}
		for name in selected:gmatch("[^,]+") do
			name = name:match("^%s*(.-)%s*$")
			if name ~= "" and not seen[name] and #services < 4 then
				for _, key in ipairs(unlock_service_keys) do
					if key == name then
						seen[key] = true
						services[#services + 1] = key
						break
					end
				end
			end
		end
		if #services == 0 then
			services = unlock_service_default
		end
	end

	HTTP.prepare_content("text/plain; charset=utf-8")

	if #services == 0 then
		stream_line(json.stringify({ complete = true }))
		return
	end

	local queries = {}
	for _, name in ipairs(services) do
		local fdi, fdo = nixio.pipe()
		if fdi and fdo then
			local cmd = string.format('lua "/usr/share/openclash/openclash_streaming_unlock.lua" "%s" "check"', unlock_service_labels[name] or name)
			local pid = nixio.fork()
			if pid > 0 then
				fdo:close()
				queries[#queries + 1] = { pid = pid, name = name, fdi = fdi, data = "", done = false }
			elseif pid == 0 then
				nixio.dup(fdo, nixio.stdout)
				fdi:close()
				fdo:close()
				nixio.exec("/bin/sh", "-c", cmd)
			else
				if fdi then fdi:close() end
				if fdo then fdo:close() end
			end
		end
	end

	if #queries == 0 then
		HTTP.prepare_content("application/json")
		HTTP.write_json({ error = "Failed to create any queries" })
		return
	end

	local pending = #queries
	local delay = 50000000
	local max_iterations = 280

	for _ = 1, max_iterations do
		for _, q in ipairs(queries) do
			if not q.done then
				local ok_r, buf = pcall(try_read, q.fdi, 4096)
				if ok_r and buf then
					q.data = q.data .. buf
				end

				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				local finished = false
				if ok_w and wpid then
					finished = true
				else
					local ok_k, alive = pcall(nixio.kill, q.pid, 0)
					if not (ok_k and alive) then
						finished = true
						pcall(nixio.waitpid, q.pid, 0)
					end
				end

				if finished then
					local guard = 0
					while guard < 64 do
						guard = guard + 1
						local ok_b, b = pcall(try_read, q.fdi, 4096)
						if not ok_b or not b then break end
						q.data = q.data .. b
					end
					pcall(q.fdi.close, q.fdi)
					q.done = true
					pending = pending - 1

					local st = 0
					local region = ""
					local node = ""
					local ok_j, parsed = pcall(json.parse, string.gsub(q.data or "", "%s+$", ""))
					if ok_j and parsed and type(parsed) == "table" and parsed.st then
						st = tonumber(parsed.st) or 0
						region = parsed.region or ""
						node = parsed.node or ""
					end
					stream_line(json.stringify({ service = q.name, st = st, region = region, node = node }))
				end
			end
		end

		if pending == 0 then
			break
		end

		nixio.nanosleep(0, delay)
		delay = math.min(delay * 2, 200000000)
	end

	for _, q in ipairs(queries) do
		if not q.done then
			stream_line(json.stringify({ service = q.name, st = 0, region = "", node = "" }))
			pcall(nixio.kill, q.pid, nixio.const.SIGTERM)
			local reaped = false
			for _ = 1, 20 do
				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				if ok_w and wpid then reaped = true break end
				local ok_k, alive = pcall(nixio.kill, q.pid, 0)
				if not (ok_k and alive) then
					pcall(nixio.waitpid, q.pid, 0)
					reaped = true
					break
				end
				nixio.nanosleep(0, 50000000)
			end
			if not reaped then
				pcall(nixio.kill, q.pid, nixio.const.SIGKILL)
				pcall(nixio.waitpid, q.pid, 0)
			end
			pcall(q.fdi.close, q.fdi)
		end
	end

	stream_line(json.stringify({ complete = true }))
end

function action_unlock_services()
	local valid = {}
	for _, name in ipairs(unlock_service_keys) do
		valid[name] = true
	end
	local input = HTTP.formvalue("services")
	local saved = false
	local raw = uci:get("openclash", "config", "unlock_check_services") or ""
	if input and input ~= "" then
		raw = input
		saved = true
	end
	local seen = {}
	local list = {}
	for item in raw:gmatch("[^,]+") do
		item = item:gsub("^%s+", ""):gsub("%s+$", "")
		if valid[item] and not seen[item] and #list < 4 then
			seen[item] = true
			list[#list + 1] = item
		end
	end
	if #list == 0 then
		list = unlock_service_default
	elseif saved then
		uci:set("openclash", "config", "unlock_check_services", table.concat(list, ","))
		uci:commit("openclash")
	end
	local enable = fs.uci_get_config("config", "enable") == "1"
	local self_proxy = fs.uci_get_config("config", "router_self_proxy")
	if self_proxy == nil then self_proxy = "1" end
	HTTP.prepare_content("application/json")
	HTTP.write_json({ services = list, enable = enable, auto_ready = enable and self_proxy == "1" })
end

function action_website_check()
	local domains_raw = HTTP.formvalue("domains")
	local domain = HTTP.formvalue("domain")

	local domain_list = {}
	if domains_raw and domains_raw ~= "" then
		for d in domains_raw:gmatch("[^,]+") do
			d = d:gsub("^%s+", ""):gsub("%s+$", "")
			if d ~= "" then domain_list[#domain_list + 1] = d end
		end
	elseif domain and domain ~= "" then
		domain_list[#domain_list + 1] = domain
	end

	if #domain_list == 0 then
		HTTP.prepare_content("application/json")
		HTTP.write_json({
			success = false,
			response_time = 0,
			error = "Missing domain parameter"
		})
		return
	end

	HTTP.prepare_content("text/plain; charset=utf-8")

	if #domain_list == 1 then
		latency_test(domain_list[1], function(r)
			stream_line(json.stringify(r))
		end)
		return
	end

	local MAX_CONCURRENT_DOMAINS = 2
	local pending_domains = {}
	for _, d in ipairs(domain_list) do
		table.insert(pending_domains, d)
	end

	local function launch_domain(d)
		local urls = {
			"https://" .. d .. "/favicon.ico",
			"https://" .. d
		}
		local sub_queries = {}
		for _, test_url in ipairs(urls) do
			local fdi, fdo = nixio.pipe()
			if fdi and fdo then
				local cmd = string.format(
					'curl -sI -m 10 --connect-timeout 3 -w "%%{http_code},%%{time_total},%%{time_connect},%%{time_appconnect}" %s -o /dev/null 2>/dev/null',
					UTIL.shellquote(test_url)
				)
				local pid = nixio.fork()
				if pid > 0 then
					fdo:close()
					sub_queries[#sub_queries + 1] = { pid = pid, fdi = fdi, data = "", done = false }
				elseif pid == 0 then
					nixio.dup(fdo, nixio.stdout)
					fdi:close()
					fdo:close()
					nixio.exec("/bin/sh", "-c", cmd)
				else
					if fdi then fdi:close() end
					if fdo then fdo:close() end
				end
			end
		end
		return sub_queries
	end

	local function kill_domain_queries(sub_queries)
		for _, sq in ipairs(sub_queries) do
			if not sq.done then
				pcall(nixio.kill, sq.pid, nixio.const.SIGTERM)
				local reaped = false
				for _ = 1, 20 do
					local ok_w, wpid = pcall(nixio.waitpid, sq.pid, "nohang")
					if ok_w and wpid then reaped = true break end
					local ok_k, alive = pcall(nixio.kill, sq.pid, 0)
					if not (ok_k and alive) then
						pcall(nixio.waitpid, sq.pid, 0)
						reaped = true
						break
					end
					nixio.nanosleep(0, 50000000)
				end
				if not reaped then
					pcall(nixio.kill, sq.pid, nixio.const.SIGKILL)
					pcall(nixio.waitpid, sq.pid, 0)
				end
				pcall(sq.fdi.close, sq.fdi)
				sq.done = true
			end
		end
	end

	local function parse_latency(data)
		if not data or data == "" then return nil, "No response" end
		local http_code, time_total, time_connect, time_appconnect =
			data:match("(%d+),([%d%.]+),([%d%.]+),([%d%.]+)")
		if not http_code then
			http_code, time_total, time_appconnect = data:match("(%d+),([%d%.]+),([%d%.]+)")
		end
		if http_code and tonumber(http_code) then
			local code = tonumber(http_code)
			local rt = 0
			if time_appconnect and tonumber(time_appconnect) > 0 then
				rt = math.floor(tonumber(time_appconnect) * 1000)
			elseif time_connect and tonumber(time_connect) > 0 then
				rt = math.floor(tonumber(time_connect) * 1000)
			else
				rt = math.floor((tonumber(time_total) or 0) * 1000)
			end
			if (code >= 200 and code < 400) or code == 403 or code == 404 then
				return rt, nil
			else
				return rt, "HTTP " .. code
			end
		end
		return nil, "Invalid response"
	end

	local function check_sub_query(sq)
		local ok_r, buf = pcall(try_read, sq.fdi, 4096)
		if ok_r and buf then sq.data = sq.data .. buf end
		local ok_w, wpid = pcall(nixio.waitpid, sq.pid, "nohang")
		if ok_w and wpid then
			while true do
				local ok_b, b = pcall(try_read, sq.fdi, 4096)
				if not ok_b or not b then break end
				sq.data = sq.data .. b
			end
			pcall(sq.fdi.close, sq.fdi)
			sq.done = true
			return parse_latency(sq.data)
		else
			local ok_k, alive = pcall(nixio.kill, sq.pid, 0)
			if not (ok_k and alive) then
				while true do
					local ok_b, b = pcall(try_read, sq.fdi, 4096)
					if not ok_b or not b then break end
					sq.data = sq.data .. b
				end
				pcall(sq.fdi.close, sq.fdi)
				sq.done = true
				return parse_latency(sq.data)
			end
		end
		return nil, nil  -- still running
	end

	local active_domains = {}  -- { [domain] = { sub_queries, domain_done } }
	local domains_completed = {}
	local delay = 50000000
	local max_iter = 150
	local iter = 0

	while #pending_domains > 0 and #active_domains < MAX_CONCURRENT_DOMAINS do
		local d = table.remove(pending_domains, 1)
		local sqs = launch_domain(d)
		if #sqs > 0 then
			active_domains[d] = { sub_queries = sqs, domain_done = false }
		else
			domains_completed[d] = true
			stream_line(json.stringify({ domain = d, success = false, response_time = 0, error = "Failed to launch" }))
		end
	end

	while iter < max_iter do
		iter = iter + 1

		for d, ad in pairs(active_domains) do
			if not ad.domain_done then
				local first_success_result = nil
				local last_failure_result = nil
				local all_done = true

				for _, sq in ipairs(ad.sub_queries) do
					if not sq.done then
						local rt, err = check_sub_query(sq)
						if rt and not err then
							first_success_result = { success = true, response_time = rt, error = "" }
						elseif rt or err then
							last_failure_result = { success = false, response_time = rt or 0, error = err or "No response" }
						else
							all_done = false
						end
					end
				end

				if first_success_result or all_done then
					ad.domain_done = true
					domains_completed[d] = true
					kill_domain_queries(ad.sub_queries)

					local result = first_success_result or last_failure_result or { success = false, response_time = 0, error = "No response" }
					result.domain = d
					stream_line(json.stringify(result))

					while #pending_domains > 0 do
						local next_d = table.remove(pending_domains, 1)
						local sqs = launch_domain(next_d)
						if #sqs > 0 then
							active_domains[next_d] = { sub_queries = sqs, domain_done = false }
							break
						else
							domains_completed[next_d] = true
							stream_line(json.stringify({ domain = next_d, success = false, response_time = 0, error = "Failed to launch" }))
						end
					end
				end
			end
		end

		local all_done = true
		for _, d in ipairs(domain_list) do
			if not domains_completed[d] then all_done = false; break end
		end
		if all_done then break end

		nixio.nanosleep(0, delay)
		delay = math.min(delay * 2, 200000000)
	end

	for d, ad in pairs(active_domains) do
		if not domains_completed[d] then
			kill_domain_queries(ad.sub_queries)
			domains_completed[d] = true
			stream_line(json.stringify({ domain = d, success = false, response_time = 0, error = "timeout" }))
		end
	end

	for _, d in ipairs(pending_domains) do
		stream_line(json.stringify({ domain = d, success = false, response_time = 0, error = "timeout" }))
	end
end

function action_version_history()
	local branch = HTTP.formvalue("branch") or "master"
	local force = HTTP.formvalue("force") == "1"
	local parsed = ov.fetch_version_history(branch, force)

	HTTP.prepare_content("text/plain; charset=utf-8")
	if parsed.plugin then
		for _, entry in ipairs(parsed.plugin) do
			entry.type = "plugin"
			stream_line(json.stringify(entry))
		end
	end
	if parsed.core_meta then
		for _, entry in ipairs(parsed.core_meta) do
			entry.type = "core_meta"
			stream_line(json.stringify(entry))
		end
	end
	if parsed.core_smart then
		for _, entry in ipairs(parsed.core_smart) do
			entry.type = "core_smart"
			stream_line(json.stringify(entry))
		end
	end
	local complete_line = {complete = true}
	if parsed.error then
		complete_line.error = parsed.error
	end
	stream_line(json.stringify(complete_line))
end

-- action_cdn_info: stream per-CDN plugin/core version + latency via forked
-- subprocesses (text/plain JSON-lines, one line per CDN + a complete line).
-- LuCI ucode-bridge caveats that were fixed here:
--   * fork children must not call uci/fs.uci_get_config (inherits the parent
--     uci lock -> deadlock); build all URLs and the shell cmd in the parent.
--   * children must do zero Lua work and exec immediately, otherwise the
--     leftover LuCI/ucode runtime renders a 500 page into the pipe.
--   * MAX_CONCURRENT=4; curl -m 5 and max_iter=250: the poll loop waits at
--     most ~50s (delay ramps 50ms->200ms), covering 15 CDNs / 4 waves x 15s
--     (2 curls + core fallback at 5s each), still within the uhttpd 60s
--     script_timeout; core curl falls back to raw.githubusercontent.com
--     when the CDN fails.
function action_cdn_info()
	HTTP.prepare_content("text/plain; charset=utf-8")
	local cdns_raw = HTTP.formvalue("addrs")
	local branch = HTTP.formvalue("branch") or "dev"
	local plugin_ver = HTTP.formvalue("plugin_ver") or ""
	local core_ver = HTTP.formvalue("core_ver") or ""

	if not cdns_raw or cdns_raw == "" then
		stream_line('{"complete":true,"error":"Missing addrs parameter"}')
		return
	end

	local cdns = {}
	local seen = {}
	for c in cdns_raw:gmatch("[^,]+") do
		c = c:gsub("^%s+", ""):gsub("%s+$", "")
		if c ~= "" and not seen[c] then
			seen[c] = true
			table.insert(cdns, c)
		end
	end

	if #cdns == 0 then
		stream_line('{"complete":true,"error":"No valid CDNs"}')
		return
	end

	-- Read cache (skip if forced refresh)
	local force = HTTP.formvalue("force") == "1"
	local merge = HTTP.formvalue("merge") == "1"
	local cur_oix = is_oix()
	local function version_ident(v)
		if v ~= "" and v ~= "__latest__" then return v end
		return nil
	end
	local p_ident = version_ident(plugin_ver)
	local c_ident = version_ident(core_ver)
	local ver_key
	if p_ident and c_ident then
		ver_key = (p_ident == c_ident) and p_ident or (p_ident .. "_" .. c_ident)
	elseif p_ident then
		ver_key = p_ident
	elseif c_ident then
		ver_key = c_ident
	else
		ver_key = "latest"
	end
	local cache_key = branch .. "_" .. ver_key
	local cache_file = "/tmp/openclash_cdn_info.json"
	local parsed_cache = nil
	if fs.access(cache_file) then
		local cached = fs.readfile(cache_file)
		if cached then
			local ok, parsed = pcall(json.parse, cached)
			if ok and parsed and type(parsed) == "table" then
				local entry = parsed[cache_key]
				if entry and entry.cached_at and entry.oix == cur_oix then
					local ttl = entry.cache_ttl or 300
					if (os.time() - entry.cached_at) < ttl then
						parsed_cache = entry
					end
				end
			end
		end
	end

	if not force and not merge and parsed_cache then
		if parsed_cache.result then
			for cdn, info in pairs(parsed_cache.result) do
				info.addr = cdn
				stream_line(json.stringify(info))
			end
		end
		local complete_line = {complete = true}
		if parsed_cache.result and parsed_cache.result.error then
			complete_line.error = parsed_cache.result.error
		end
		stream_line(json.stringify(complete_line))
		return
	end

	local function classify_cdn(url)
		if not url or url == "" then return "raw" end
		if url:match("raw%.githubusercontent%.com") then return "raw" end
		if url:match("jsdelivr") or url:match("fastly") or url:match("testingcf") then return "jsdelivr" end
		if url:match("dl%.dler%.io") then return "dler" end
		return "proxy"
	end

	local function build_version_url(cdn, file_type)
		if file_type == "core" and is_oix() then
			local oix_version = "https://github.com/vernesong/mihomo-oix/releases/download/Pre-Alpha/version.txt"
			local oix_dler = "https://dl.dler.io/mihomo-oix/version.txt?tag=Pre-Alpha"
			local ctype = classify_cdn(cdn)
			if ctype == "dler" then
				return oix_dler
			elseif ctype == "proxy" then
				return cdn .. oix_version
			elseif ctype == "jsdelivr" then
				return oix_dler
			end
			return oix_version
		end

		local file = file_type == "plugin" and branch .. "/version" or branch .. "/core_version"
		local ref
		if file_type == "plugin" then
			ref = (plugin_ver ~= "" and plugin_ver ~= "__latest__") and plugin_ver or "package"
		else
			ref = (core_ver ~= "" and core_ver ~= "__latest__") and core_ver or "core"
		end
		local ctype = classify_cdn(cdn)

		if ctype == "raw" then
			return "https://raw.githubusercontent.com/vernesong/OpenClash/" .. ref .. "/" .. file
		elseif ctype == "jsdelivr" then
			return cdn .. "gh/vernesong/OpenClash@" .. ref .. "/" .. file
		else
			return cdn .. "https://raw.githubusercontent.com/vernesong/OpenClash/" .. ref .. "/" .. file
		end
	end

	local function parse_cdn_data(data)
		if not data or data == "" then return nil end
		local ok, parsed = pcall(json.parse, data)
		if not ok or not parsed or type(parsed) ~= "table" then return nil end
		if parsed.plugin_ver and not ov.is_valid_version(parsed.plugin_ver) then parsed.plugin_ver = "" end
		if parsed.core_meta_ver and not ov.is_valid_version(parsed.core_meta_ver) then parsed.core_meta_ver = "" end
		if parsed.core_smart_ver and not ov.is_valid_version(parsed.core_smart_ver) then parsed.core_smart_ver = "" end
		return parsed
	end

	local queries = {}
	local result = {}
	local pending_cdns = {}
	local MAX_CONCURRENT = 4
	local active = 0
	local completed = {}
	local delay = 50000000
	local max_iter = 250
	local iter = 0

	local oix_mode, oix_core_ver, oix_core_error = ov.prepare_oix_cdn_data(force)

	if merge and parsed_cache and parsed_cache.result then
		for cdn, info in pairs(parsed_cache.result) do
			if seen[cdn] and type(info) == "table" and not result[cdn] then
				result[cdn] = info
				result[cdn].addr = cdn
				stream_line(json.stringify(info))
			end
		end
	end

	for _, cdn in ipairs(cdns) do
		if not result[cdn] then
			table.insert(pending_cdns, cdn)
		end
	end

	local function launch_cdn(cdn)
		pcall(io.flush)
		local plugin_url = build_version_url(cdn, "plugin")
		local core_url = build_version_url(cdn, "core")
		local raw_core_url = ""
		if not is_oix() then
			local raw_ref = (core_ver ~= "" and core_ver ~= "__latest__") and core_ver or "core"
			raw_core_url = "https://raw.githubusercontent.com/vernesong/OpenClash/" .. raw_ref .. "/" .. branch .. "/core_version"
		end
		local cmd = string.format([[
PLUGIN_VER=""
CORE_META_VER=%s
CORE_SMART_VER=""
CORE_ERR=%s
OIX_MODE="%s"
RAW_CORE_URL=%s
LATENCY="null"

PLUGIN_RAW=$(curl -sL -m 5 -w '\n%%{http_code} %%{time_starttransfer}' %s 2>/dev/null)
P_EXIT=$?

if [ $P_EXIT -eq 0 ] && [ -n "$PLUGIN_RAW" ]; then
	P_CODE=$(echo "$PLUGIN_RAW" | tail -1 | awk '{print $1}')
	P_TIME=$(echo "$PLUGIN_RAW" | tail -1 | awk '{printf "%%d", $2 * 1000}')
	if [ "$P_CODE" -ge 200 ] 2>/dev/null && [ "$P_CODE" -lt 400 ] 2>/dev/null && [ "$P_TIME" -gt 0 ] 2>/dev/null; then
		PLUGIN_VER=$(echo "$PLUGIN_RAW" | sed '$d' | head -1 | tr -d '\n\r')
		LATENCY=$P_TIME
	else
		[ "$P_CODE" = "404" ] && LATENCY=-3 || LATENCY=-2
	fi
elif [ $P_EXIT -ne 0 ]; then
	LATENCY=-1
else
	LATENCY=-2
fi

CORE_RAW=$(curl -sL -m 5 -w '\n%%{http_code} %%{time_starttransfer}' %s 2>/dev/null)
C_EXIT=$?
if [ $C_EXIT -ne 0 ] && [ -n "$RAW_CORE_URL" ]; then
	CORE_RAW=$(curl -sL -m 5 -w '\n%%{http_code} %%{time_starttransfer}' "$RAW_CORE_URL" 2>/dev/null)
	C_EXIT=$?
fi

if [ $C_EXIT -eq 0 ] && [ -n "$CORE_RAW" ]; then
	C_CODE=$(echo "$CORE_RAW" | tail -1 | awk '{print $1}')
	C_TIME=$(echo "$CORE_RAW" | tail -1 | awk '{printf "%%d", $2 * 1000}')
	if [ "$C_CODE" -ge 200 ] 2>/dev/null && [ "$C_CODE" -lt 400 ] 2>/dev/null && [ "$C_TIME" -gt 0 ] 2>/dev/null; then
		CORE_META_VER=$(echo "$CORE_RAW" | sed '$d' | sed -n '1p' | tr -d '\n\r')
		CORE_SMART_VER=$(echo "$CORE_RAW" | sed '$d' | sed -n '2p' | tr -d '\n\r')
		CORE_ERR=""
		if [ "$LATENCY" = "null" ] || [ "$C_TIME" -lt "$LATENCY" ] 2>/dev/null; then
			LATENCY=$C_TIME
		fi
	elif [ "$LATENCY" != "null" ] && [ "$LATENCY" != "-3" ]; then
		CORE_ERR="denied"
	else
		[ "$C_CODE" = "404" ] && LATENCY=-3 || LATENCY=-2
		CORE_ERR="denied"
	fi
elif [ $C_EXIT -ne 0 ]; then
	[ "$LATENCY" = "null" ] && LATENCY=-1
	CORE_ERR="timeout"
else
	[ "$LATENCY" = "null" ] && LATENCY=-2
	CORE_ERR="denied"
fi

printf '{"plugin_ver":"%%s","core_meta_ver":"%%s","core_smart_ver":"%%s","latency":%%s,"core_error":"%%s"}\n' \
	"$PLUGIN_VER" "$CORE_META_VER" "$CORE_SMART_VER" "${LATENCY:-null}" "$CORE_ERR"
]], UTIL.shellquote(oix_core_ver), UTIL.shellquote(oix_core_error), oix_mode and "1" or "0", UTIL.shellquote(raw_core_url), UTIL.shellquote(plugin_url), UTIL.shellquote(core_url))
		local fdi, fdo = nixio.pipe()
		if fdi and fdo then
			local pid = nixio.fork()
			if pid > 0 then
				fdo:close()
				queries[cdn] = { pid = pid, fdi = fdi, data = "" }
				active = active + 1
			elseif pid == 0 then
				nixio.dup(fdo, nixio.stdout)
				fdi:close()
				fdo:close()
				nixio.exec("/bin/sh", "-c", cmd)
			else
				if fdi then fdi:close() end
				if fdo then fdo:close() end
			end
		end
	end

	while active < MAX_CONCURRENT do
		local next_cdn = nil
		for i, cdn in ipairs(pending_cdns) do
			if not completed[cdn] then
				next_cdn = cdn
				table.remove(pending_cdns, i)
				break
			end
		end
		if not next_cdn then break end
		launch_cdn(next_cdn)
	end

	if next(queries) == nil then
		if next(result) == nil then
			stream_line('{"complete":true,"error":"Failed to create queries"}')
			return
		end
	end

	iter = 0

	while iter < max_iter do
		iter = iter + 1

		for cdn, q in pairs(queries) do
			if not completed[cdn] then
				local ok_r, buf = pcall(try_read, q.fdi, 4096)
				if ok_r and buf then q.data = q.data .. buf end
				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				if ok_w and wpid then
					while true do
						local ok_b, b = pcall(try_read, q.fdi, 4096)
						if not ok_b or not b then break end
						q.data = q.data .. b
					end
					pcall(q.fdi.close, q.fdi)
					completed[cdn] = true
					active = active - 1
					local parsed = parse_cdn_data(q.data)
					if parsed then result[cdn] = parsed end
					if not result[cdn] then
						result[cdn] = { plugin_ver = "", core_meta_ver = "", latency = -1 }
					end
					result[cdn].addr = cdn
					local ok_j, jdata = pcall(json.stringify, result[cdn])
					if ok_j and jdata then stream_line(jdata) end
					queries[cdn] = nil
				else
					local ok_k, alive = pcall(nixio.kill, q.pid, 0)
					if not (ok_k and alive) then
						while true do
							local ok_b, b = pcall(try_read, q.fdi, 4096)
							if not ok_b or not b then break end
							q.data = q.data .. b
						end
						pcall(q.fdi.close, q.fdi)
						completed[cdn] = true
						active = active - 1
						local parsed = parse_cdn_data(q.data)
						if parsed then result[cdn] = parsed end
						if not result[cdn] then
							result[cdn] = { plugin_ver = "", core_meta_ver = "", latency = -1 }
						end
						result[cdn].addr = cdn
						local ok_j, jdata = pcall(json.stringify, result[cdn])
						if ok_j and jdata then stream_line(jdata) end
						queries[cdn] = nil
					end
				end
			end
		end

		while active < MAX_CONCURRENT do
			local next_cdn = nil
			for i, cdn in ipairs(pending_cdns) do
				if not completed[cdn] then
					next_cdn = cdn
					table.remove(pending_cdns, i)
					break
				end
			end
			if not next_cdn then break end
			launch_cdn(next_cdn)
		end

		local remaining = 0
		for _ in pairs(queries) do remaining = remaining + 1 end
		for _ in pairs(pending_cdns) do remaining = remaining + 1 end
		if remaining == 0 then break end

		nixio.nanosleep(0, delay)
		delay = math.min(delay * 2, 200000000)
	end

	for cdn, q in pairs(queries) do
		if not completed[cdn] then
			pcall(nixio.kill, q.pid, nixio.const.SIGTERM)
			local reaped = false
			for _ = 1, 20 do
				local ok_w, wpid = pcall(nixio.waitpid, q.pid, "nohang")
				if ok_w and wpid then reaped = true break end
				local ok_k, alive = pcall(nixio.kill, q.pid, 0)
				if not (ok_k and alive) then
					pcall(nixio.waitpid, q.pid, 0)
					reaped = true
					break
				end
				nixio.nanosleep(0, 50000000)
			end
			if not reaped then
				pcall(nixio.kill, q.pid, nixio.const.SIGKILL)
				pcall(nixio.waitpid, q.pid, 0)
			end
			while true do
				local ok_b, b = pcall(try_read, q.fdi, 4096)
				if not ok_b or not b then break end
				q.data = q.data .. b
			end
			pcall(q.fdi.close, q.fdi)
			local parsed = parse_cdn_data(q.data)
			if parsed then result[cdn] = parsed end
			if not result[cdn] then
				result[cdn] = { plugin_ver = "", core_meta_ver = "", latency = -1 }
			end
			result[cdn].addr = cdn
			local ok_j, jdata = pcall(json.stringify, result[cdn])
			if ok_j and jdata then stream_line(jdata) end
		end
	end

	for _, cdn in ipairs(pending_cdns) do
		if not result[cdn] then
			result[cdn] = { plugin_ver = "", core_meta_ver = "", latency = -1 }
			result[cdn].addr = cdn
			local ok_j, jdata = pcall(json.stringify, result[cdn])
			if ok_j and jdata then stream_line(jdata) end
		end
	end

	-- Determine cache TTL
	local cache_ttl = 300
	local has_data = false
	local all_stale = true
	for _, v in pairs(result) do
		if (v.plugin_ver and v.plugin_ver ~= "") or (v.core_meta_ver and v.core_meta_ver ~= "") or (v.latency and v.latency > 0) then
			has_data = true
			all_stale = false
			break
		end
		if v.latency ~= -3 then
			all_stale = false
		end
	end
	if not has_data then
		cache_ttl = 5
	end
	if all_stale and next(result) ~= nil then
		result.error = "version_stale"
		stream_line('{"complete":true,"error":"version_stale"}')
	else
		stream_line('{"complete":true}')
	end

	local cdn_cache = {}
	if fs.access(cache_file) then
		local cached = fs.readfile(cache_file)
		if cached then
			local ok, parsed = pcall(json.parse, cached)
			if ok and parsed and type(parsed) == "table" then
				cdn_cache = parsed
			end
		end
	end
	local now = os.time()
	for k, v in pairs(cdn_cache) do
		if type(v) == "table" and v.cached_at then
			local ttl = v.cache_ttl or 300
			if now - v.cached_at > ttl then
				cdn_cache[k] = nil
			end
		end
	end
	cdn_cache[cache_key] = {
		result = result,
		cache_ttl = cache_ttl,
		cached_at = now,
		oix = cur_oix
	}
	fs.writefile(cache_file, json.stringify(cdn_cache))
end

function action_proxy_info(internal)
	local result = {
		mixed_port = "",
		auth_user = "",
		auth_pass = ""
	}

	local mixed_port = fs.uci_get_config("config", "mixed_port")
	if mixed_port and mixed_port ~= "" then
		result.mixed_port = mixed_port
	else
		result.mixed_port = "7893"
	end

	uci:foreach("openclash", "authentication", function(section)
		if section.enabled == "1" and result.auth_user == "" then
			if section.username and section.username ~= "" then
				result.auth_user = section.username
			end
			if section.password and section.password ~= "" then
				result.auth_pass = section.password
			end
			return false
		end
	end)

	if internal then return result end
	HTTP.prepare_content("application/json")
	HTTP.write_json(result)
end

function action_oc_settings(internal)
	local result = {
		meta_sniffer = "0",
		respect_rules = "0",
		oversea = "0",
		stream_unlock = "0"
	}

	local meta_sniffer = fs.uci_get_config("config", "enable_meta_sniffer")
	if meta_sniffer == "1" then
		result.meta_sniffer = "1"
	end

	local respect_rules = fs.uci_get_config("config", "enable_respect_rules")
	if respect_rules == "1" then
		result.respect_rules = "1"
	end

	local oversea = fs.uci_get_config("config", "china_ip_route")
	if oversea == "1" then
		result.oversea = "1"
	elseif oversea == "2" then
		result.oversea = "2"
	else
		result.oversea = "0"
	end

	local stream_unlock = fs.uci_get_config("config", "stream_auto_select")
	if stream_unlock == "1" then
		result.stream_unlock = "1"
	end

	if internal then return result end
	HTTP.prepare_content("application/json")
	HTTP.write_json(result)
end

function action_switch_oc_setting()
	local setting = HTTP.formvalue("setting")
	local value = HTTP.formvalue("value")

	if not setting or not value then
		HTTP.status(500, "Missing parameters")
		return
	end

	local function get_runtime_config_path()
		local config_path = fs.uci_get_config("config", "config_path")
		if not config_path then
			return nil
		end
		local config_filename = fs.basename(config_path)
		return "/etc/openclash/" .. config_filename
	end

	local function update_runtime_config(ruby_cmd)
		local runtime_config_path = get_runtime_config_path()
		if not runtime_config_path then
			HTTP.status(500, "No config path found")
			return false
		end

		local ruby_result = SYS.call(ruby_cmd)
		if ruby_result ~= 0 then
			HTTP.status(500, "Failed to modify config file")
			return false
		end

		local daip = daip()
		local dase = dase() or ""
		local cn_port = cn_port()
		if not daip or not cn_port then
			HTTP.status(500, "Switch Failed")
			return false
		end

		local reload_result = SYS.exec(fs.core_api_command("-m 5 --connect-timeout 2 --retry 2", "PUT", dase, daip, cn_port, "/configs?force=true", string.format('{"path":"%s"}', runtime_config_path)) .. " 2>&1")

		if reload_result ~= "" then
			HTTP.status(500, "Switch Failed")
			return false
		end

		return true
	end

	if setting == "meta_sniffer" then
		if is_running() then
			local runtime_config_path = get_runtime_config_path()
			local ruby_cmd

			if value == "1" then
				ruby_cmd = string.format([[
					OC_CONFIG_PATH=%s ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e "
					begin
						config_path = ENV['OC_CONFIG_PATH']

						config = File.exist?(config_path) ? YAML.load_file(config_path) : {}
						config = {} unless config.is_a?(Hash)
						sniffer = config['sniffer']

						if sniffer.is_a?(Hash) && sniffer['enable'] == true &&
						   sniffer['parse-pure-ip'] == true &&
						   sniffer['sniff']
							exit 0
						end

						config['sniffer'] = {
							'enable' => true,
							'parse-pure-ip' => true,
							'override-destination' => true
						}

						custom_sniffer_path = '/etc/openclash/custom/openclash_custom_sniffer.yaml'
						if File.exist?(custom_sniffer_path)
							begin
								custom_sniffer = YAML.load_file(custom_sniffer_path)
								if custom_sniffer.is_a?(Hash) && custom_sniffer['sniffer'].is_a?(Hash)
									config['sniffer'].merge!(custom_sniffer['sniffer'])
								end
							rescue
							end
						end

						unless config['sniffer']['sniff']
							config['sniffer']['sniff'] = {
								'QUIC' => { 'ports' => [443] },
								'TLS' => { 'ports' => [443, '8443'] },
								'HTTP' => { 'ports' => [80, '8080-8880'], 'override-destination' => true }
							}
						end

						unless config['sniffer']['force-domain']
							config['sniffer']['force-domain'] = ['+.netflix.com', '+.nflxvideo.net', '+.amazonaws.com']
						end

						unless config['sniffer']['skip-domain']
							config['sniffer']['skip-domain'] = ['+.apple.com', 'Mijia Cloud', 'dlg.io.mi.com']
						end

						YAML.dump(config, config_path)

					rescue => e
						exit 1
					end
					" 2>/dev/null
				]], UTIL.shellquote(runtime_config_path))
			else
				ruby_cmd = string.format([[
					OC_CONFIG_PATH=%s ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e "
					begin
						config_path = ENV['OC_CONFIG_PATH']

						config = File.exist?(config_path) ? YAML.load_file(config_path) : {}
						config = {} unless config.is_a?(Hash)
						sniffer = config['sniffer']
						if sniffer.is_a?(Hash) && sniffer['enable'] == false
							exit 0
						end
						config['sniffer'] = { 'enable' => false }

						YAML.dump(config, config_path)

					rescue => e
						exit 1
					end
					" 2>/dev/null
				]], UTIL.shellquote(runtime_config_path))
			end

			if not update_runtime_config(ruby_cmd) then
				return
			end
		end
		uci:set("openclash", "config", "enable_meta_sniffer", tonumber(value))
		uci:set("openclash", "config", "enable_meta_sniffer_pure_ip", tonumber(value))
		uci:set("openclash", "@overwrite[0]", "enable_meta_sniffer", tonumber(value))
		uci:set("openclash", "@overwrite[0]", "enable_meta_sniffer_pure_ip", tonumber(value))
		uci:commit("openclash")
	elseif setting == "respect_rules" then
		if is_running() then
			local runtime_config_path = get_runtime_config_path()
			local target_value = (value == "1") and "true" or "false"

			local ruby_cmd = string.format([[
				OC_CONFIG_PATH=%s ruby -ryaml -rYAML -I "/usr/share/openclash" -E UTF-8 -e "
				begin
					config_path = ENV['OC_CONFIG_PATH']
					target_value = %s

					config = File.exist?(config_path) ? YAML.load_file(config_path) : {}
					config = {} unless config.is_a?(Hash)
					config['dns'] = {} unless config['dns'].is_a?(Hash)
					dns = config['dns']
					nameservers = dns['proxy-server-nameserver']

					if dns['respect-rules'] == target_value
						if target_value == false || (nameservers.is_a?(Array) && !nameservers.empty?)
							exit 0
						end
					end

					dns['respect-rules'] = target_value

					if target_value == true
						if !nameservers.is_a?(Array) || nameservers.empty?
							dns['proxy-server-nameserver'] = ['114.114.114.114', '119.29.29.29', '8.8.8.8', '1.1.1.1']
						end
					end

					YAML.dump(config, config_path)

				rescue => e
					exit 1
				end
				" 2>/dev/null
			]], UTIL.shellquote(runtime_config_path), target_value)

			if not update_runtime_config(ruby_cmd) then
				return
			end
		end
		uci:set("openclash", "config", "enable_respect_rules", tonumber(value))
		uci:set("openclash", "@overwrite[0]", "enable_respect_rules", tonumber(value))
		uci:commit("openclash")
	elseif setting == "oversea" then
		oversea_v6_setting = fs.uci_get_config("config", "ipv6_enable") or "0"
		if oversea_v6_setting ~= "0" then
			uci:set("openclash", "config", "china_ip6_route", value)
		end
		uci:set("openclash", "config", "china_ip_route", value)
		uci:commit("openclash")
		if is_running() then
			if oversea_v6_setting ~= "0" then
				uci:set("openclash", "@overwrite[0]", "china_ip6_route", value)
			end
			uci:set("openclash", "@overwrite[0]", "china_ip_route", value)
			uci:commit("openclash")
			SYS.exec("/etc/init.d/openclash restart >/dev/null 2>&1")
		end
	elseif setting == "stream_unlock" then
		uci:set("openclash", "config", "stream_auto_select", value)
		if not fs.uci_get_config("config", "stream_auto_select_interval") then
			uci:set("openclash", "config", "stream_auto_select_interval", "10")
		end
		if not fs.uci_get_config("config", "stream_auto_select_logic") then
			uci:set("openclash", "config", "stream_auto_select_logic", "Urltest")
		end
		if not fs.uci_get_config("config", "stream_auto_select_expand_group") then
			uci:set("openclash", "config", "stream_auto_select_expand_group", "0")
		end

		uci:set("openclash", "config", "stream_auto_select_netflix", "1")
		if not fs.uci_get_config("config", "stream_auto_select_group_key_netflix") then
			uci:set("openclash", "config", "stream_auto_select_group_key_netflix", "Netflix|奈飞")
		end

		uci:set("openclash", "config", "stream_auto_select_disney", "1")
		if not fs.uci_get_config("config", "stream_auto_select_group_key_disney") then
			uci:set("openclash", "config", "stream_auto_select_group_key_disney", "Disney|迪士尼")
		end

		uci:set("openclash", "config", "stream_auto_select_hbo_max", "1")
		if not fs.uci_get_config("config", "stream_auto_select_group_key_hbo_max") then
			uci:set("openclash", "config", "stream_auto_select_group_key_hbo_max", "HBO|HBO Max")
		end
		uci:commit("openclash")
	else
		HTTP.status(500, "Invalid setting")
		return
	end

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		status = "success",
		setting = setting,
		value = value
	})
end

function action_generate_pac()
	local result = {
		pac_url = "",
		error = ""
	}

	local auth_user = ""
	local auth_pass = ""

	uci:foreach("openclash", "authentication", function(section)
		if section.enabled == "1" and section.username and section.username ~= ""
			and section.password and section.password ~= "" then
			auth_user = section.username
			auth_pass = section.password
			return false
		end
	end)

	local proxy_ip = daip()
	local mixed_port = fs.uci_get_config("config", "mixed_port") or "7893"

	if not proxy_ip then
		result.error = luci.i18n.translate("Unable to get proxy IP")
		HTTP.prepare_content("application/json")
		HTTP.write_json(result)
		return
	end

	local function generate_random_string()
		local random_cmd = "tr -cd 'a-zA-Z0-9' </dev/urandom 2>/dev/null| head -c16 || date +%N| md5sum |head -c16"
		local random_string = SYS.exec(random_cmd):gsub("\n", "")
		return random_string
	end

	local function count_pac_lines(content)
		if not content or content == "" then
			return 0
		end
		local lines = 0
		for _ in content:gmatch("[^\n]*\n?") do
			lines = lines + 1
		end
		if not content:match("\n$") then
			lines = lines - 1
		end
		return lines
	end

	local new_proxy_string = string.format("PROXY %s:%s; DIRECT", proxy_ip, mixed_port)
	local new_pac_content = generate_pac_content(proxy_ip, mixed_port, auth_user, auth_pass)
	local new_pac_lines = count_pac_lines(new_pac_content)

	local pac_dir = "/www/luci-static/resources/openclash/pac/"
	local pac_filename = nil
	local pac_file_path = nil
	local random_suffix = nil
	local need_update = true

	SYS.call("mkdir -p " .. pac_dir)

	local find_cmd = "find " .. pac_dir .. " -name 'pac_*' -type f 2>/dev/null"
	local existing_files = SYS.exec(find_cmd)
	if existing_files and existing_files ~= "" then
		for file_path in existing_files:gmatch("[^\n]+") do
			if fs.access(file_path) then
				local file_content = fs.readfile(file_path)
				if file_content then
					local existing_proxy = string.match(file_content, 'return%s+"(PROXY%s+[^"]*)"')
					if not existing_proxy then
						existing_proxy = string.match(file_content, 'return%s*"(PROXY%s+[^"]*)"')
					end

					if existing_proxy and existing_proxy == new_proxy_string then
						local existing_lines = count_pac_lines(file_content)
						if existing_lines == new_pac_lines then
							pac_filename = file_path:match("([^/]+)$")
							pac_file_path = file_path
							random_suffix = pac_filename:match("^pac_(.+)$")
							need_update = false
							break
						else
							local file = io.open(file_path, "w")
							if file then
								file:write(new_pac_content)
								file:close()
								SYS.call("chmod 644 " .. UTIL.shellquote(file_path))

								pac_filename = file_path:match("([^/]+)$")
								pac_file_path = file_path
								random_suffix = pac_filename:match("^pac_(.+)$")
								need_update = false
								break
							end
						end
					elseif existing_proxy and string.find(existing_proxy, "^PROXY%s+[%d%.]+:[%d]+") then
						local updated_content = string.gsub(file_content,
							'return%s*"PROXY%s+[^"]*"',
							'return "' .. new_proxy_string .. '"')

						if updated_content ~= file_content then
							local updated_lines = count_pac_lines(updated_content)
							local final_content

							if updated_lines == new_pac_lines then
								final_content = updated_content
							else
								final_content = new_pac_content
							end

							local file = io.open(file_path, "w")
							if file then
								file:write(final_content)
								file:close()
								SYS.call("chmod 644 " .. UTIL.shellquote(file_path))

								pac_filename = file_path:match("([^/]+)$")
								pac_file_path = file_path
								random_suffix = pac_filename:match("^pac_(.+)$")
								need_update = false
								break
							end
						end
					end
				end
			end
		end
	end

	if need_update then
		SYS.call("rm -f " .. pac_dir .. "pac_* 2>/dev/null")

		random_suffix = generate_random_string()
		pac_filename = "pac_" .. random_suffix
		pac_file_path = pac_dir .. pac_filename

		local file = io.open(pac_file_path, "w")
		if file then
			file:write(new_pac_content)
			file:close()

			SYS.call("chmod 644 " .. UTIL.shellquote(pac_file_path))
		else
			result.error = luci.i18n.translate("Failed to write PAC file")
			HTTP.prepare_content("application/json")
			HTTP.write_json(result)
			return
		end
	else
		SYS.call(string.format("find %s -name 'pac_*' -type f ! -name %s -delete 2>/dev/null", pac_dir, UTIL.shellquote(pac_filename)))
	end

	local pac_url = generate_pac_url_with_client_info(pac_filename, random_suffix)
	result.pac_url = pac_url

	if not auth_exists then
		result.error = luci.i18n.translate("No authentication configured, please be aware of the risk of information leakage!")
	end

	HTTP.prepare_content("application/json")
	HTTP.write_json(result)
end

function generate_pac_url_with_client_info(pac_filename, random_suffix)
	local client_protocol = HTTP.formvalue("client_protocol")
	local client_hostname = HTTP.formvalue("client_hostname")
	local client_host = HTTP.formvalue("client_host")
	local client_port = HTTP.formvalue("client_port")

	local request_scheme = "http"
	local host = "localhost"

	if client_protocol and (client_protocol == "http" or client_protocol == "https") then
		request_scheme = client_protocol
	else
		if HTTP.getenv("HTTPS") == "on" or
		   HTTP.getenv("HTTP_X_FORWARDED_PROTO") == "https" or
		   HTTP.getenv("REQUEST_SCHEME") == "https" then
			request_scheme = "https"
		end
	end

	if client_host and client_host ~= "" then
		host = client_host
	elseif client_hostname and client_hostname ~= "" then
		host = client_hostname
		if client_port and client_port ~= "" then
			if (request_scheme == "http" and client_port ~= "80") or
			   (request_scheme == "https" and client_port ~= "443") then
				host = host .. ":" .. client_port
			end
		end
	else
		local server_name = HTTP.getenv("SERVER_NAME")
		local http_host = HTTP.getenv("HTTP_HOST")
		local server_port = HTTP.getenv("SERVER_PORT")
		local proxy_ip = daip()

		if http_host and http_host ~= "" then
			host = http_host
		elseif server_name and server_name ~= "" then
			host = server_name
			if server_port and server_port ~= "" then
				if (request_scheme == "http" and server_port ~= "80") or
				   (request_scheme == "https" and server_port ~= "443") then
					host = host .. ":" .. server_port
				end
			end
		elseif proxy_ip and proxy_ip ~= "" then
			host = proxy_ip
			if server_port and server_port ~= "" then
				if (request_scheme == "http" and server_port ~= "80") or
				   (request_scheme == "https" and server_port ~= "443") then
					host = host .. ":" .. server_port
				end
			end
		end
	end

	local random_param = ""
	if random_suffix and #random_suffix >= 8 then
		math.randomseed(os.time())
		for i = 1, 8 do
			local pos = math.random(1, #random_suffix)
			random_param = random_param .. string.sub(random_suffix, pos, pos)
		end
	else
		random_param = random_suffix or tostring(os.time())
	end

	local pac_url = request_scheme .. "://" .. host .. "/luci-static/resources/openclash/pac/" .. pac_filename .. "?v=" .. random_param

	return pac_url
end

function generate_pac_content(proxy_ip, proxy_port, auth_user, auth_pass)
	local proxy_string = string.format("PROXY %s:%s; DIRECT", proxy_ip, proxy_port)

	local ipv4_networks = {}
	local ipv4_file = "/etc/openclash/custom/openclash_custom_localnetwork_ipv4.list"
	if fs.access(ipv4_file) then
		local content = fs.readfile(ipv4_file)
		if content then
			for line in content:gmatch("[^\r\n]+") do
				line = line:match("^%s*(.-)%s*$")
				if line and line ~= "" and not line:match("^//") and not line:match("^#") then
					local network, mask = line:match("([%d%.]+)/(%d+)")
					if network and mask then
						local mask_bits = tonumber(mask)
						if mask_bits and mask_bits >= 0 and mask_bits <= 32 then
							local subnet_masks = {
								[0] = "0.0.0.0", [1] = "128.0.0.0", [2] = "192.0.0.0", [3] = "224.0.0.0",
								[4] = "240.0.0.0", [5] = "248.0.0.0", [6] = "252.0.0.0", [7] = "254.0.0.0",
								[8] = "255.0.0.0", [9] = "255.128.0.0", [10] = "255.192.0.0", [11] = "255.224.0.0",
								[12] = "255.240.0.0", [13] = "255.248.0.0", [14] = "255.252.0.0", [15] = "255.254.0.0",
								[16] = "255.255.0.0", [17] = "255.255.128.0", [18] = "255.255.192.0", [19] = "255.255.224.0",
								[20] = "255.255.240.0", [21] = "255.255.248.0", [22] = "255.255.252.0", [23] = "255.255.254.0",
								[24] = "255.255.255.0", [25] = "255.255.255.128", [26] = "255.255.255.192", [27] = "255.255.255.224",
								[28] = "255.255.255.240", [29] = "255.255.255.248", [30] = "255.255.255.252", [31] = "255.255.255.254",
								[32] = "255.255.255.255"
							}
							local subnet_mask = subnet_masks[mask_bits]
							if subnet_mask then
								table.insert(ipv4_networks, {network = network, mask = subnet_mask})
							end
						end
					else
						local single_ip = line:match("^([%d%.]+)$")
						if single_ip and single_ip:match("^%d+%.%d+%.%d+%.%d+$") then
							table.insert(ipv4_networks, {network = single_ip, mask = "255.255.255.255"})
						end
					end
				end
			end
		end
	end

	local ipv6_networks = {}
	local ipv6_file = "/etc/openclash/custom/openclash_custom_localnetwork_ipv6.list"
	if fs.access(ipv6_file) then
		local content = fs.readfile(ipv6_file)
		if content then
			for line in content:gmatch("[^\r\n]+") do
				line = line:match("^%s*(.-)%s*$")
				if line and line ~= "" and not line:match("^//") and not line:match("^#") then
					local prefix, prefix_len = line:match("([:%da-fA-F]+)/(%d+)")
					if prefix and prefix_len then
						table.insert(ipv6_networks, {prefix = prefix, prefix_len = tonumber(prefix_len)})
					else
						local single_ipv6 = line:match("^([:%da-fA-F]+)$")
						if single_ipv6 and single_ipv6:match("^[:%da-fA-F]+$") then
							table.insert(ipv6_networks, {prefix = single_ipv6, prefix_len = 128})
						end
					end
				end
			end
		end
	end

	local ipv4_checks = {}
	for _, net in ipairs(ipv4_networks) do
		table.insert(ipv4_checks, string.format('isInNet(resolved_ip, "%s", "%s")', net.network, net.mask))
	end
	local ipv4_check_code = ""
	if #ipv4_checks > 0 then
		ipv4_check_code = "if (" .. table.concat(ipv4_checks, " ||\n			") .. ") {\n			return \"DIRECT\";\n		}"
	end

	local ipv6_checks = {}
	for _, net in ipairs(ipv6_networks) do
		if net.prefix_len == 128 then
			table.insert(ipv6_checks, string.format('resolved_ipv6 === "%s"', net.prefix))
		else
			local prefix_hex = net.prefix:gsub(":+$", "")
			table.insert(ipv6_checks, string.format('resolved_ipv6.indexOf("%s") === 0', prefix_hex))
		end
	end
	local ipv6_check_code = ""
	if #ipv6_checks > 0 then
		ipv6_check_code = "if (" .. table.concat(ipv6_checks, " ||\n			") .. ") {\n			return \"DIRECT\";\n		}"
	end

	local pac_script = string.format([[
// OpenClash PAC File
var failureCount = 0;
var lastCheckTime = 0;
var isProxyDown = false;
var checkInterval = 300000; // 5分钟 = 300000毫秒

// Access Check
function checkNetworkConnectivity() {
	var currentTime = Date.now();

	if (currentTime - lastCheckTime < checkInterval) {
		return !isProxyDown;
	}

	lastCheckTime = currentTime;

	try {
		var test1 = dnsResolve("www.gstatic.com");
		var test2 = dnsResolve("captive.apple.com");

		if (test1 || test2) {
			if (isProxyDown) {
				isProxyDown = false;
				failureCount = 0;
			}
			return true;
		} else {
			failureCount++;
			if (failureCount >= 3) {
				isProxyDown = true;
			}
			return false;
		}
	} catch (e) {
		failureCount++;
		if (failureCount >= 3) {
			isProxyDown = true;
		}
		return false;
	}
}

function FindProxyForURL(url, host) {
	if (isPlainHostName(host) ||
		host === "127.0.0.1" ||
		host === "::1" ||
		host === "localhost") {
		return "DIRECT";
	}

	// IPv4
	var resolved_ip = dnsResolve(host);
	if (resolved_ip) {
		%s
	}

	// IPv6
	var resolved_ipv6 = dnsResolveEx(host);
	if (resolved_ipv6) {
		%s
	}

	if (checkNetworkConnectivity()) {
		return "%s";
	} else {
		return "DIRECT";
	}
}

function FindProxyForURLEx(url, host) {
	return FindProxyForURL(url, host);
}
]], ipv4_check_code, ipv6_check_code, proxy_string)

	return pac_script
end

function action_oc_action()
	local action = HTTP.formvalue("action")
	if action ~= "start" and action ~= "restart" and action ~= "stop" then
		HTTP.status(400, "Invalid action parameter")
		return
	end

	local config_path, enable
	if action == "stop" then
		enable = "0"
	else
		enable = "1"
		local config_file = HTTP.formvalue("config_file")
		if config_file and config_file ~= "" then
			config_path = "/etc/openclash/config/" .. config_file
		else
			local active = uci:get("openclash", "config", "config_path")
			if active and fs.access(active) then config_path = active end
		end
	end
	local saved, message = fs.save_config_selection(uci, config_path, enable)
	if not saved then
		HTTP.status(500, "Unable to apply settings")
		HTTP.prepare_content("application/json")
		HTTP.write_json({ status = "error", message = message })
		return
	end

	local command = action
	if command == "start" and is_running() then command = "restart" end
	if SYS.call("/etc/init.d/openclash " .. command .. " >/dev/null 2>&1") ~= 0 then
		HTTP.status(500, "Service action failed")
		return
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({status = "success", action = action})
end

function action_config_file_list()
	local config_files = {}
	local current_config = ""
	local config_path = fs.uci_get_config("config", "config_path")

	if config_path then
		current_config = config_path
	end

	local subscribe_schedules = {}
	uci:foreach("openclash", "config_subscribe", function(s)
		if s.name and s.address and s.address ~= "" then
			local schedule = fs.config_subscribe_schedule(s[".name"])
			if schedule.auto_update == "1" then
				subscribe_schedules[s.name .. ".yaml"] = {
					mode = schedule.mode,
					week = schedule.week,
					hour = schedule.hour,
					interval = schedule.interval
				}
			end
		end
	end)

	local config_dir = "/etc/openclash/config/"
	local fingerprint_parts = {}
	local cache_valid = false
	local client_fp = HTTP.formvalue("fingerprint")

	-- every visible entry is listed, a name the shell or an older version produced must
	-- not hide the other configs; a failing stat only zeroes that entry's metadata
	local dir_names = fs.listdir(config_dir)

	local fingerprint_files = {}
	for _, name in ipairs(dir_names) do
		local ok, stat = pcall(fs.stat, config_dir .. name)
		local st = ok and stat or nil
		if not st or st.type == "regular" then
			fingerprint_files[#fingerprint_files + 1] = name .. ":" .. ((st and st.mtime) or 0)
		end
	end
	fingerprint_parts[#fingerprint_parts + 1] = table.concat(fingerprint_files, "|")
	local has_age = false
	uci:foreach("openclash", "config_age_secret", function(a)
		if a.name and (a.secret or a.public) then
			has_age = true
			fingerprint_parts[#fingerprint_parts + 1] = "AGE:" .. a.name .. ":" .. (a.secret and a.secret ~= "" and "1" or "0")
		end
	end)
	local fingerprint = table.concat(fingerprint_parts, "||")

	if client_fp and client_fp == fingerprint then
		cache_valid = true
	end

	for _, file in ipairs(dir_names) do
		local full_path = config_dir .. file
		local ok, stat = pcall(fs.stat, full_path)
		local st = ok and stat or nil
		if not st or st.type == "regular" then
			local name_no_ext = fs.age_config_name(file)
			local is_age = false
			if not cache_valid and has_age then
				local cok, cfile = pcall(io.open, full_path, "r")
				if cok and cfile then
					local rok, content = pcall(cfile.read, cfile, 1024)
					cfile:close()
					if rok and content and fs.is_age_encrypted(content) then
						local key = fs.get_age_keys(name_no_ext, uci, file)
						is_age = key.hidden or (key.secret ~= nil and key.secret ~= "")
					end
				end
			end

			config_files[#config_files + 1] = {
				name = file,
				path = full_path,
				size = (st and st.size) or 0,
				mtime = (st and st.mtime) or 0,
				age = is_age,
				schedule = subscribe_schedules[file]
			}
		end
	end

	table.sort(config_files, function(a, b)
		return string.lower(a.name) < string.lower(b.name)
	end)

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		config_files = config_files,
		current_config = current_config,
		total_count = #config_files,
		fingerprint = fingerprint
	})
end

local function install_module(stage, target)
	-- Only serialize the replacement and UCI save, never the upload or network download.
	local lock = nixio.open("/tmp/lock/openclash_overwrite.lock", "a", "600")
	if not lock then return nil end
	if not lock:lock("lock") then lock:close(); return nil end
	local finish = fs.install_file(stage, target)
	if not finish then lock:close(); return nil end
	return function(saved)
		finish(saved)
		lock:close()
	end
end

-- Buffer uploads beside the destination so readers see either complete version.
local function receive_config(destination, validate, empty_message, install)
	local upload, failure
	HTTP.setfilehandler(function(meta, chunk, eof)
		if failure then return end
		if not upload then
			if not chunk then return end
			local target
			target, failure = destination(meta)
			if not target then return end
			upload, failure = fs.stage_upload(target)
			if not upload then return end
		end
		upload:write(chunk, eof)
	end)
	local parsed = pcall(HTTP.formvalue, "config_file")
	if not upload then
		return 0, failure or (not parsed and "File write verification failed") or empty_message or "Uploaded file is empty"
	end
	local err, finish = upload:finish(parsed, validate, install, empty_message)
	return upload.size, err, finish
end

local function requested_age_keys()
	return fs.validate_age_keys(HTTP.formvalue("age_secret", true), HTTP.formvalue("age_public", true), HTTP.formvalue("age_algo", true))
end

function action_upload_config()
	local kind = HTTP.formvalue("resource", true) or "config"
	local config_dir = ({config="/etc/openclash/config/", proxy="/etc/openclash/proxy_provider/", rule="/etc/openclash/rule_provider/"})[kind]
	if not config_dir then HTTP.status(400, "Invalid resource"); return end
	local filename, current, proposed
	local file_size, failure = receive_config(function(meta)
		if not meta or meta.name ~= "config_file" then return nil, "Invalid upload field" end
		local name = meta and meta.file
		if not is_safe_filename(name) then return nil, "Invalid filename" end
		local lowercase = name:lower()
		if kind ~= "config" and not (lowercase:match("%.ya?ml$") or lowercase:match("%.txt$") or lowercase:match("%.mrs$")) then
			return nil, "Invalid file extension"
		end
		filename = name
		nixio.fs.mkdir(config_dir)
		return config_dir .. filename
	end, function(stage)
		if kind ~= "config" then return end
		local path = config_dir .. filename
		local profile = require("luci.openclash_profiles").find(path, fs, luci.model.uci.cursor())
		if profile and (profile.automatic or profile.ambiguous) then
			return "Disable automatic updates and save before editing this configuration"
		end
		local err
		current, err = fs.get_age_keys(fs.age_config_name(filename), nil, filename)
		if err or current.hidden then return "Failed to save" end
		proposed, err = requested_age_keys()
		if err then return err end
		return fs.prepare_config_upload(path, stage, proposed or current)
	end, nil, function(stage, target)
		if not proposed then return os.rename(stage, target) end
		local finish = fs.install_file(stage, target)
		if not finish then return false end
		local saved = fs.change_age_keys(uci, fs.age_config_name(filename), proposed, current, target)
		finish(saved)
		return saved
	end)
	HTTP.prepare_content("application/json")
	if failure then
		HTTP.write_json({status = "error", message = failure})
		return
	end
	local sub_overwrite_url = HTTP.formvalue("sub_overwrite_url") or ""
	if kind == "config" and sub_overwrite_url ~= "" then
		fs.apply_sub_overwrite_links(sub_overwrite_url, (filename:gsub("%.ya?ml$", "")), config_dir .. filename, "auto")
	end
	HTTP.write_json({
		status = "success",
		message = "Config file uploaded successfully",
		filename = filename,
		file_path = config_dir .. filename,
		file_size = file_size,
		readable_size = fs.filesize(file_size)
	})
end

function action_restore_backup()
	local started, fp, target_path, stream_err = false, nil, nil, nil
	local backup_size = 0

	HTTP.setfilehandler(function(meta, chunk, eof)
		if not meta or meta.name ~= "backup_file" then return end
		if stream_err then
			return
		end

		if started and not fp then
			stream_err = "Failed to save backup file to disk"
			return
		end
		if not started then
			if not chunk then
				return
			end

			started = true

			local name = (meta and meta.file) or ""
			if name == "" or not is_safe_filename(name) then
				stream_err = "Invalid filename"
				return
			end

			target_path = fs.backup_upload_path()

			fp = target_path and io.open(target_path, "wb")
			if not fp then
				stream_err = "Failed to save backup file to disk"
				return
			end
		end

		if chunk and fp then
			if not fp:write(chunk) then stream_err = "Failed to save backup file to disk"
			else backup_size = backup_size + #chunk end
		end

		if (eof or stream_err) and fp then
			if not fp:close() then stream_err = "Failed to save backup file to disk" end
			fp = nil
		end
	end)

	if not pcall(HTTP.formvalue, "backup_file") then stream_err = "Failed to save backup file to disk" end
	HTTP.prepare_content("application/json")

	if fp then
		fp:close()
		stream_err = "Failed to save backup file to disk"
	end
	if stream_err then
		if target_path then
			fs.unlink(target_path)
		end

		HTTP.write_json({
			status = "error",
			message = stream_err
		})
		return
	end

	if not target_path or backup_size == 0 or fs.stat(target_path, "size") ~= backup_size then
		if target_path then fs.unlink(target_path) end
		HTTP.write_json({
			status = "error",
			message = "No file uploaded"
		})
		return
	end

	local restored = fs.restore_backup(target_path)
	fs.unlink(target_path)

	if restored then
		HTTP.write_json({
			status = "success",
			message = "Backup File Restore Successful!"
		})
	else
		HTTP.write_json({
			status = "error",
			message = "Backup File Restore Failed!"
		})
	end
end

function action_config_file_read()
	local config_file = HTTP.formvalue("config_file")

	if not config_file then
		HTTP.status(400, "Missing config_file parameter")
		return
	end

	local allow = false
	if config_file == "/etc/openclash/custom/openclash_custom_overwrite.sh" then
		allow = true
	elseif config_file:match("^/etc/openclash/overwrite/[^/]+$") and not string.find(config_file, "%.%.") then
		allow = true
	elseif config_file:match("^/etc/openclash/[^/]+$") and fs.IsYamlExt(config_file) then
		allow = true
	elseif config_file:match("^/etc/openclash/config/[^/]+$") and not string.find(config_file, "%.%.") then
		allow = true
	end

	if not allow then
		HTTP.status(403, "Invalid config file path")
		return
	end

	local stat = fs.stat(config_file)
	if stat and stat.type ~= "regular" then
		HTTP.status(500, "Config file is not a regular file")
		return
	end

	-- Keep plain files streaming. Authenticate encrypted profiles before sending any bytes.
	local file, chunk
	if stat then
		file = io.open(config_file, "rb")
		if not file then
			HTTP.status(500, "Failed to read config")
			return
		end
		chunk = file:read(65536)
		if chunk and fs.is_age_encrypted(chunk)
			and (config_file:match("^/etc/openclash/config/") or fs.IsYamlExt(config_file))
			and not config_file:match("^/etc/openclash/overwrite/") then
			local rest = file:read("*a")
			file:close()
			file = nil
			chunk = fs.with_config_lock(function()
				local keys, err = fs.get_age_keys(fs.age_config_name(config_file), nil, config_file)
				if rest and not err and not keys.hidden and keys.secret then
					return fs.age_decrypt(keys.secret, chunk .. rest)
				end
			end)
			if not chunk then
				HTTP.status(500, "Failed to decrypt config")
				return
			end
		end
	end
	HTTP.header("X-Oc-Size", stat and tostring(stat.size) or "0")
	HTTP.header("X-Oc-Mtime", stat and tostring(stat.mtime) or "0")
	HTTP.header("X-Accel-Buffering", "no")
	HTTP.prepare_content("text/plain; charset=utf-8")
	while chunk do
		stream_chunk(chunk)
		chunk = file and file:read(65536)
	end
	if file then file:close() end
end

function action_config_file_save()
	local config_file
	local _, failure = receive_config(function()
		config_file = HTTP.formvalue("config_file", true)
		if not config_file then return nil, "Missing config_file parameter" end
		if config_file ~= "/etc/openclash/custom/openclash_custom_overwrite.sh" and
			(not (config_file:match("^/etc/openclash/config/[^/]+$") or config_file:match("^/etc/openclash/overwrite/[^/]+$")) or config_file:find("..", 1, true)) then
			return nil, "Invalid config file path"
		end
		return config_file
	end, function(stage)
		if config_file:match("^/etc/openclash/config/") then
			if not require("luci.openclash_profiles").writable(config_file, fs, luci.model.uci.cursor()) then
				return "Disable automatic updates and save before editing this configuration"
			end
			return fs.prepare_config_edit(config_file, stage)
		end
	end, "Missing content parameter")
	HTTP.prepare_content("application/json")
	if failure then HTTP.write_json({status = "error", message = failure}); return end
	local stat = fs.stat(config_file)
	local file_info = {}
	if stat then
		file_info = {
			path = config_file,
			size = stat.size,
			mtime = stat.mtime,
			readable_size = fs.filesize(stat.size),
			last_modified = os.date("%Y-%m-%d %H:%M:%S", stat.mtime)
		}
	end
	HTTP.write_json({
		status = "success",
		message = "Config file saved successfully",
		file_info = file_info,
		backup_created = false
	})
end

function action_add_subscription()
	local name = HTTP.formvalue("name")
	local address = HTTP.formvalue("address")
	local sub_ua = HTTP.formvalue("sub_ua") or SUB_UA_DEFAULT
	local sub_convert = HTTP.formvalue("sub_convert") or "0"
	local convert_address = HTTP.formvalue("convert_address") or ""
	local template = HTTP.formvalue("template") or ""
	local custom_template_url = HTTP.formvalue("custom_template_url") or ""
	local emoji = HTTP.formvalue("emoji") or "false"
	local udp = HTTP.formvalue("udp") or "false"
	local skip_cert_verify = HTTP.formvalue("skip_cert_verify") or "false"
	local sort = HTTP.formvalue("sort") or "false"
	local node_type = HTTP.formvalue("node_type") or "false"
	local rule_provider = HTTP.formvalue("rule_provider") or "false"
	local tfo = HTTP.formvalue("tfo") or "false"
	local tls13 = HTTP.formvalue("tls13") or "false"
	local custom_params = HTTP.formvalue("custom_params") or ""
	local keyword_option = HTTP.formvalue("keyword_option") or "0"
	local keyword = HTTP.formvalue("keyword") or ""
	local ex_keyword = HTTP.formvalue("ex_keyword") or ""
	local de_ex_keyword = HTTP.formvalue("de_ex_keyword") or ""
	local sub_headers = HTTP.formvalue("sub_headers") or ""
	local sub_overwrite_url = HTTP.formvalue("sub_overwrite_url") or ""
	local ad_option = HTTP.formvalue("ad_option")
	local auto_update = HTTP.formvalue("auto_update")
	local update_mode = HTTP.formvalue("config_auto_update_mode")
	local update_week = HTTP.formvalue("config_update_week_time")
	local update_hour = HTTP.formvalue("auto_update_time")
	local update_interval = HTTP.formvalue("config_update_interval")
	HTTP.prepare_content("application/json")

	if address == nil then
		HTTP.write_json({ status = "error", message = luci.i18n.translate("Invalid subscription URL format") })
		return
	end

	if not name then
		HTTP.write_json({
			status = "error",
			message = "Missing name parameter"
		})
		return
	end

	if not is_safe_filename(name) then
		HTTP.write_json({
			status = "error",
			message = "Invalid filename"
		})
		return
	end

	local is_valid_url = false

	if address and address ~= "" and sub_convert == "1" then
		local prefixed_pattern = "^[^,%s]+,%a[%w+.-]*://.+"
		local encoded_prefixed_pattern = "^[^%%%s]+%%2[Cc]%a[%%%w+.-]*%%3[Aa]%%2[Ff]%%2[Ff].+"

		if string.find(address, "\n") or string.find(address, "|") then
			local links = {}
			if string.find(address, "\n") then
				for line in address:gmatch("[^\n]+") do
					table.insert(links, line:match("^%s*(.-)%s*$"))
				end
			else
				for link in address:gmatch("[^|]+") do
					table.insert(links, link:match("^%s*(.-)%s*$"))
				end
			end

			for _, link in ipairs(links) do
				if link and link ~= "" then
					if string.find(link, "^https?://")
						or string.find(link, "^[a-zA-Z]+://")
						or string.find(link, prefixed_pattern)
						or string.find(link, encoded_prefixed_pattern) then
						is_valid_url = true
						break
					end
				end
			end
		else
			if string.find(address, "^https?://")
				or string.find(address, "^[a-zA-Z]+://")
				or string.find(address, prefixed_pattern)
				or string.find(address, encoded_prefixed_pattern) then
				is_valid_url = true
			end
		end
	elseif address and address ~= "" then
		if string.find(address, "^https?://") and not string.find(address, "\n") and not string.find(address, "|") then
			is_valid_url = true
		end
	else
		is_valid_url = true
	end

	if not is_valid_url then
		local error_msg
		if sub_convert == "1" then
			error_msg = "Invalid subscription URL format. Support: HTTP/HTTPS subscription URLs, or protocol links, can be separated by newlines or |"
		else
			error_msg = "Invalid subscription URL format. Only single HTTP/HTTPS subscription URL is supported when subscription conversion is disabled"
		end

		HTTP.write_json({
			status = "error",
			message = error_msg
		})
		return
	end

	local normalized_overwrite_url = ""
	if sub_overwrite_url ~= "" and ad_option ~= "0" then
		local overwrite_links = {}
		for line in sub_overwrite_url:gmatch("[^\r\n]+") do
			local link = line:match("^%s*(.-)%s*$")
			if link ~= "" then
				table.insert(overwrite_links, link)
			end
		end
		normalized_overwrite_url = table.concat(overwrite_links, "\n")
	end

	if fs.IsYamlExt(name) then
		local _, err = fs.get_age_keys(name, uci)
		if err then
			HTTP.write_json({status = "error", message = luci.i18n.translate("Failed to save")})
			return
		end
	end
	local existing_section_id = nil
	uci:foreach("openclash", "config_subscribe", function(s)
		if s.name == name then
			existing_section_id = s['.name']
			return false
		end
	end)

	local normalized_address = address
	if sub_convert == "1" and (string.find(address, "\n") or string.find(address, "|")) then
		local links = {}
		if string.find(address, "\n") then
			for line in address:gmatch("[^\n]+") do
				local link = line:match("^%s*(.-)%s*$")
				if link and link ~= "" then
					table.insert(links, link)
				end
			end
		else
			for link in address:gmatch("[^|]+") do
				local clean_link = link:match("^%s*(.-)%s*$")
				if clean_link and clean_link ~= "" then
					table.insert(links, clean_link)
				end
			end
		end
		normalized_address = table.concat(links, "\n")
	else
		normalized_address = address:match("^%s*(.-)%s*$")
	end

	local section_id
	if existing_section_id then
		section_id = existing_section_id
	else
		section_id = uci:add("openclash", "config_subscribe")
	end

	if section_id then
		uci:set("openclash", section_id, "name", name)
		if normalized_address and normalized_address ~= "" then
			uci:set("openclash", section_id, "address", normalized_address)
		else
			uci:delete("openclash", section_id, "address")
		end
		uci:set("openclash", section_id, "sub_ua", sub_ua)

		uci:delete("openclash", section_id, "sub_headers")
		if sub_headers and sub_headers ~= "" then
			local headers = {}
			for line in sub_headers:gmatch("[^\n]+") do
				local h = line:match("^%s*(.-)%s*$")
				if h and h ~= "" then
					table.insert(headers, h)
				end
			end
			if #headers > 0 then
				uci:set_list("openclash", section_id, "sub_headers", headers)
			end
		end

		uci:delete("openclash", section_id, "sub_overwrite_option")
		if normalized_overwrite_url ~= "" then
			uci:set("openclash", section_id, "sub_overwrite_url", normalized_overwrite_url)
		else
			uci:delete("openclash", section_id, "sub_overwrite_url")
		end
		if ad_option ~= nil then
			uci:set("openclash", section_id, "ad_option", ad_option == "1" and "1" or "0")
		elseif normalized_overwrite_url ~= "" then
			uci:set("openclash", section_id, "ad_option", "1")
		end

		uci:set("openclash", section_id, "sub_convert", sub_convert)
		if sub_convert == "1" then
			uci:set("openclash", section_id, "convert_address", convert_address)
			uci:set("openclash", section_id, "template", template)
			if template == "0" then
				uci:set("openclash", section_id, "custom_template_url", custom_template_url)
			else
				uci:delete("openclash", section_id, "custom_template_url")
			end
		else
			uci:delete("openclash", section_id, "convert_address")
			uci:delete("openclash", section_id, "template")
			uci:delete("openclash", section_id, "custom_template_url")
		end
		uci:set("openclash", section_id, "emoji", emoji)
		uci:set("openclash", section_id, "udp", udp)
		uci:set("openclash", section_id, "skip_cert_verify", skip_cert_verify)
		uci:set("openclash", section_id, "sort", sort)
		uci:set("openclash", section_id, "node_type", node_type)
		uci:set("openclash", section_id, "rule_provider", rule_provider)
		uci:set("openclash", section_id, "tfo", tfo)
		uci:set("openclash", section_id, "tls13", tls13)

		uci:delete("openclash", section_id, "custom_params")
		if custom_params and custom_params ~= "" and sub_convert == "1" then
			local params = {}
			for line in custom_params:gmatch("[^\n]+") do
				local param = line:match("^%s*(.-)%s*$")
				if param and param ~= "" then
					table.insert(params, param)
				end
			end
			if #params > 0 then
				uci:set_list("openclash", section_id, "custom_params", params)
			end
		end

		uci:set("openclash", section_id, "keyword_option", keyword_option)

		uci:delete("openclash", section_id, "keyword")
		if keyword and keyword ~= "" then
			local keywords = {}
			for line in keyword:gmatch("[^\n]+") do
				local kw = line:match("^%s*(.-)%s*$")
				if kw and kw ~= "" then
					table.insert(keywords, kw)
				end
			end
			if #keywords > 0 then
				uci:set_list("openclash", section_id, "keyword", keywords)
			end
		end

		uci:delete("openclash", section_id, "ex_keyword")
		if ex_keyword and ex_keyword ~= "" then
			local ex_keywords = {}
			for line in ex_keyword:gmatch("[^\n]+") do
				local ex_kw = line:match("^%s*(.-)%s*$")
				if ex_kw and ex_kw ~= "" then
					table.insert(ex_keywords, ex_kw)
				end
			end
			if #ex_keywords > 0 then
				uci:set_list("openclash", section_id, "ex_keyword", ex_keywords)
			end
		end

		uci:set("openclash", section_id, "de_ex_keyword", de_ex_keyword)

		if auto_update ~= nil then
			uci:set("openclash", section_id, "auto_update", auto_update == "1" and "1" or "0")
		end
		if update_mode ~= nil then
			uci:set("openclash", section_id, "config_auto_update_mode", update_mode == "1" and "1" or "0")
		end
		if update_week ~= nil and (update_week == "*" or update_week:match("^[0-6]$")) then
			uci:set("openclash", section_id, "config_update_week_time", update_week)
		end
		if update_hour ~= nil and update_hour:match("^%d%d?$") and tonumber(update_hour) <= 23 then
			uci:set("openclash", section_id, "auto_update_time", tostring(tonumber(update_hour)))
		end
		if update_interval ~= nil and update_interval:match("^%d+$") and tonumber(update_interval) >= 1 and tonumber(update_interval) <= 525600 then
			uci:set("openclash", section_id, "config_update_interval", tostring(tonumber(update_interval)))
		end

		fs.sync_sub_overwrite_modules(uci, {
			raw = normalized_overwrite_url,
			sub_name = name,
			config_path = fs.config_file_path(name)
		})

		if not uci:commit("openclash") then
			HTTP.write_json({ status = "error", message = luci.i18n.translate("Failed to save subscription") })
			return
		end
		SYS.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")

		local action_msg = existing_section_id and "Subscription updated successfully" or "Subscription added successfully"
		HTTP.write_json({
			status = "success",
			message = action_msg,
			name = name,
			address = normalized_address,
			sub_ua = sub_ua,
			sub_convert = sub_convert,
			sub_overwrite_url = normalized_overwrite_url,
			multiple_links = sub_convert == "1" and (string.find(normalized_address, "\n") and true or false)
		})
	else
		HTTP.write_json({
			status = "error",
			message = "Failed to add/update subscription configuration"
		})
	end
end

function action_config_stats()
	local filename = HTTP.formvalue("filename")
	HTTP.prepare_content("application/json")

	if not filename or filename == "" then
		HTTP.write_json({ status = "error", message = "Missing filename" })
		return
	end

	local base = filename:match("([^/]+)$")
	if not base or not is_safe_filename(base) then
		HTTP.write_json({ status = "error", message = "Invalid filename" })
		return
	end

	local path = "/etc/openclash/config/" .. base
	if not fs.access(path) and not base:match("%.ya?ml$") then
		path = path .. ".yaml"
	end
	if not fs.access(path) then
		HTTP.write_json({ status = "error", message = "Config file not found" })
		return
	end

	-- a running config is answered by the core; static=1 parses the stored file instead (core unreachable)
	local active_path = fs.uci_get_config("config", "config_path")
	if active_path == path and HTTP.formvalue("static") ~= "1" then
		local st = fs.stat(path)
		HTTP.write_json({
			status = "success",
			active = true,
			size = (st and st.size) or 0,
			mtime = (st and st.mtime) and os.date("%Y-%m-%d %H:%M:%S", st.mtime) or ""
		})
		return
	end

	local stats = SYS.exec(string.format("/usr/share/openclash/yml_stats_get.sh %s 2>/dev/null", UTIL.shellquote(path)))
	stats = stats:gsub("%s+$", "")
	if stats == "" or not stats:find("{", 1, true) then
		HTTP.write_json({ status = "error", message = "Stats unavailable" })
		return
	end
	local decoded = json.parse(stats)
	if decoded and type(decoded) == "table" then
		local st = fs.stat(path)
		decoded.size = (st and st.size) or 0
		HTTP.write_json(decoded)
	else
		HTTP.write(stats)
	end
end

function action_runtime_stats()
	HTTP.prepare_content("application/json")

	local service_up = service_running()
	-- the dialog ends its clock on the script, not on the log's settle window
	local op_running = start_log_op_running()
	local offline = { status = "success", online = false, op_running = op_running }
	if service_up ~= nil then offline.service_running = service_up end

	if not is_running() then
		HTTP.write_json(offline)
		return
	end

	local version_data = nil
	local version_raw = core_api_get("/version")
	if version_raw and version_raw:find("version") then
		version_data = json.parse(version_raw)
	end
	if not version_data then
		HTTP.write_json(offline)
		return
	end

	local result = {
		status = "success",
		online = true,
		version = version_data.version or "",
		nodes = { total = 0, types = {} },
		rules = { total = 0, types = {} },
		providers = { total = 0, items = {} }
	}
	if service_up ~= nil then result.service_running = service_up end
	result.op_running = op_running

	local proxies_raw = core_api_get("/proxies")
	local proxies = proxies_raw and json.parse(proxies_raw) or nil
	if proxies and type(proxies.proxies) == "table" then
		-- the core reports group types in CamelCase without dashes (Selector, URLTest, ...)
		local group_types = { select = true, urltest = true, fallback = true, loadbalance = true, smart = true, relay = true, selector = true }
		local builtin_types = { direct = true, reject = true, rejectdrop = true, pass = true, passrule = true, compatible = true }
		local group_names = {}
		for name, p in pairs(proxies.proxies) do
			local t = string.lower(p.type or "")
			if group_types[(t:gsub("%-", ""))] and name ~= "GLOBAL" then
				group_names[name] = true
			end
		end
		for name, p in pairs(proxies.proxies) do
			-- provider nodes are not listed in /proxies, the rest are groups and builtin entries
			local t = p.type or "unknown"
			local tk = string.lower(t):gsub("%-", "")
			if name ~= "GLOBAL" and not group_names[name] and not builtin_types[tk] then
				result.nodes.total = result.nodes.total + 1
				result.nodes.types[t] = (result.nodes.types[t] or 0) + 1
			end
		end
		local ref_counts = {}
		for name, p in pairs(proxies.proxies) do
			if group_names[name] and type(p.all) == "table" then
				local seen = {}
				for _, m in ipairs(p.all) do
					if type(m) == "string" and m ~= name and group_names[m] and not seen[m] then
						seen[m] = true
						ref_counts[m] = (ref_counts[m] or 0) + 1
					end
				end
			end
		end
		local groups_out = {}
		for name, p in pairs(proxies.proxies) do
			if group_names[name] and type(p.all) == "table" then
				local members, seen = {}, {}
				local node_count = 0
				for _, m in ipairs(p.all) do
					if type(m) == "string" and m ~= name and not seen[m] then
						seen[m] = true
						if m == "DIRECT" then
							members[#members + 1] = { k = "direct", v = "DIRECT" }
						elseif m:match("^REJECT") or m == "PASS" then
							members[#members + 1] = { k = "reject", v = m }
						elseif group_names[m] then
							members[#members + 1] = { k = "ref", v = m }
						else
							node_count = node_count + 1
						end
					end
				end
				if node_count > 0 then
					members[#members + 1] = { k = "nodes", v = node_count }
				end
				groups_out[#groups_out + 1] = { n = name, t = p.type, refs = ref_counts[name] or 0, members = members }
			end
		end
		table.sort(groups_out, function(a, b)
			if a.refs ~= b.refs then return a.refs > b.refs end
			return a.n < b.n
		end)
		result.structure = result.structure or {}
		result.structure.groups = groups_out
	end

	local rules_raw = core_api_get("/rules")
	local rules = rules_raw and json.parse(rules_raw) or nil
	if rules and type(rules.rules) == "table" then
		result.rules.total = #rules.rules
		-- map the core's CamelCase types (DomainSuffix / RuleSet) back to the config
		-- spelling so both stats sources feed the same charts
		local rule_type_names = {
			domain = "DOMAIN", domainsuffix = "DOMAIN-SUFFIX", domainkeyword = "DOMAIN-KEYWORD",
			domainregex = "DOMAIN-REGEX", domainwildcard = "DOMAIN-WILDCARD", geosite = "GEOSITE",
			geoip = "GEOIP", srcgeoip = "SRC-GEOIP", ipasn = "IP-ASN", srcipasn = "SRC-IP-ASN",
			ipcidr = "IP-CIDR", srcipcidr = "SRC-IP-CIDR", ipsuffix = "IP-SUFFIX", srcipsuffix = "SRC-IP-SUFFIX",
			srcport = "SRC-PORT", dstport = "DST-PORT", inport = "IN-PORT", dscp = "DSCP",
			inuser = "IN-USER", inname = "IN-NAME", intype = "IN-TYPE",
			processname = "PROCESS-NAME", processpath = "PROCESS-PATH",
			processnameregex = "PROCESS-NAME-REGEX", processpathregex = "PROCESS-PATH-REGEX",
			processnamewildcard = "PROCESS-NAME-WILDCARD", processpathwildcard = "PROCESS-PATH-WILDCARD",
			rematchname = "REMATCH-NAME", ruleset = "RULE-SET", match = "MATCH", network = "NETWORK",
			uid = "UID", ["and"] = "AND", ["or"] = "OR", ["not"] = "NOT",
		}
		local targets, order = {}, {}
		for _, r in ipairs(rules.rules) do
			local raw_type = type(r) == "table" and type(r.type) == "string" and r.type or ""
			local tkey = raw_type ~= "" and (string.lower(raw_type):gsub("[^%w]", "")) or ""
			local tname = rule_type_names[tkey]
			if tname then
				result.rules.types[tname] = (result.rules.types[tname] or 0) + 1
			elseif raw_type ~= "" then
				result.rules.types[raw_type] = (result.rules.types[raw_type] or 0) + 1
			end
			local target = type(r) == "table" and r.proxy or nil
			if type(target) == "string" and target ~= "" then
				local entry = targets[target]
				if not entry then
					entry = { t = target, c = 0, sets = {}, rules = {} }
					targets[target] = entry
					order[#order + 1] = target
				end
				entry.c = entry.c + 1
				local label = type(r.payload) == "string" and r.payload or ""
				if tkey == "ruleset" then
					if #entry.sets < 48 and label ~= "" then
						entry.sets[#entry.sets + 1] = label
					end
				elseif #entry.rules < 48 and label ~= "" then
					entry.rules[#entry.rules + 1] = label
				end
			end
		end
		local target_list = {}
		for _, name in ipairs(order) do
			target_list[#target_list + 1] = targets[name]
		end
		result.structure = result.structure or {}
		result.structure.rules = { targets = target_list }
	end

	local rprov_raw = core_api_get("/providers/rules")
	local rprov = rprov_raw and json.parse(rprov_raw) or nil
	if rprov and type(rprov.providers) == "table" then
		local prov_count = 0
		for _ in pairs(rprov.providers) do
			prov_count = prov_count + 1
		end
		result.rules.sets = prov_count
	end

	local prov_raw = core_api_get("/providers/proxies")
	local prov = prov_raw and json.parse(prov_raw) or nil
	if prov and type(prov.providers) == "table" then
		for name, info in pairs(prov.providers) do
			-- the smart core exposes every group as a compatible provider, only real ones count
			if info.vehicleType ~= "Compatible" then
				local items = type(info.proxies) == "table" and info.proxies or {}
				local ptypes = {}
				for _, px in ipairs(items) do
					local t = type(px) == "table" and px.type or nil
					if type(t) == "string" and t ~= "" then
						ptypes[t] = (ptypes[t] or 0) + 1
					end
				end
				table.insert(result.providers.items, { name = name, count = #items, types = ptypes })
				result.providers.total = result.providers.total + #items
				result.nodes.total = result.nodes.total + #items
			end
		end
	end

	HTTP.write_json(result)
end

local TPL_CACHE_DIR = "/tmp/openclash_tpl_cache"
local TPL_CACHE_TTL = 1800

local function tpl_cache_path(id)
	local safe = id:gsub("[^%w%.%-]", "_")
	if #safe > 96 then safe = safe:sub(1, 96) end
	return TPL_CACHE_DIR .. "/" .. safe
end

-- The github address mod is tried before the direct URL (same rewriting as yml_rules_change.sh).
local function tpl_source_urls(url)
	local mod = fs.uci_get_config("config", "github_address_mod") or "0"
	if mod == "" or mod == "0" then
		return { url }
	end
	if mod == "https://cdn.jsdelivr.net/" or mod == "https://fastly.jsdelivr.net/" or mod == "https://testingcf.jsdelivr.net/" then
		local owner, repo, file = url:match("^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/(.+)$")
		if not owner then
			return { url }
		end
		return { mod .. "gh/" .. owner .. "/" .. repo .. "@" .. file, url }
	end
	if url:match("^https://raw%.githubusercontent%.com/") or url:match("^https://gist%.githubusercontent%.com/") or url:match("^https://raw%.github%.com/") then
		return { mod .. url, url }
	end
	return { url }
end

-- Returns ok, fetched; a failed download keeps the expired cache for offline preview.
local function tpl_fetch(url, path, force)
	fs.mkdir(TPL_CACHE_DIR)
	local st = fs.stat(path)
	if st and st.size > 0 and not force and (os.time() - st.mtime) < TPL_CACHE_TTL then
		return true, false
	end
	for _, source in ipairs(tpl_source_urls(url)) do
		SYS.call(string.format("wget -q -T 15 -O %s -U %s %s 2>/dev/null",
			UTIL.shellquote(path), UTIL.shellquote(fs.user_agent), UTIL.shellquote(source)))
		local st2 = fs.stat(path)
		if st2 and st2.size > 0 then
			return true, true
		end
	end
	return false, false
end

local function tpl_add_group(acc, line)
	local parts = {}
	for tok in line:gmatch("[^`]+") do
		parts[#parts + 1] = tok
	end
	local name = parts[1]
	if not name or name == "" then return end
	local members = {}
	for i = 3, #parts do
		local arg = parts[i]
		local k, label
		local ref = arg:match("^%[%](.+)$")
		if arg == ".*" then
			k, label = "all", ".*"
		elseif ref then
			if ref == "DIRECT" then
				k, label = "direct", "DIRECT"
			elseif ref == "REJECT" or ref:match("^REJECT") or ref == "PASS" then
				k, label = "reject", ref
			else
				k, label = "ref", ref
			end
		elseif arg:match("^https?://") then
			k, label = "test", arg
		elseif arg:match("^%d+[%d,]*$") then
			k, label = "param", arg
		elseif arg:match("[%%%*%[%]%(%)|%^%$\\]") then
			k, label = "filter", arg
		else
			k, label = "node", arg
		end
		members[#members + 1] = { k = k, v = label }
	end
	acc.groups[#acc.groups + 1] = { name = name, type = parts[2] or "", members = members }
end

local function tpl_add_ruleset(acc, rest)
	local target, body = rest:match("^([^,]+),(.+)$")
	if not target then return end
	local kind, label
	if body:match("^%[%]") then
		kind, label = "rule", body:sub(3)
	else
		kind = "file"
		label = body:match("^[^,]+") or body
		label = label:match("([^/]+)$") or label
	end
	acc.rulesets[#acc.rulesets + 1] = { target = target, kind = kind, label = label }
end

local function tpl_parse(path, acc, depth, force)
	local file = io.open(path, "r")
	if not file then return end
	local content = file:read("*a")
	file:close()
	for line in content:gmatch("[^\r\n]+") do
		local t = line:gsub("^%s+", ""):gsub("%s+$", "")
		if t ~= "" and not t:match("^[;#]") and not t:match("^%[.*%]$") then
			-- imported lists carry bare lines (NAME`type`members / TARGET,url); the main file prefixes them
			local value, is_group
			if t:match("^custom_proxy_group=") then
				value, is_group = t:sub(20), true
			elseif t:match("^ruleset=") then
				value = t:sub(9)
			elseif not t:match("=") and t:match("`") then
				value, is_group = t, true
			elseif not t:match("=") and t:match("^[^,]+,.+$") then
				value = t
			end
			local iurl = value and value:match("^!!import:(.+)$") or nil
			if iurl then
				if depth < 3 then
					local ipath = tpl_cache_path(iurl)
					if tpl_fetch(iurl, ipath, force) then
						tpl_parse(ipath, acc, depth + 1, force)
					end
				end
			elseif value and is_group then
				tpl_add_group(acc, value)
			elseif value then
				tpl_add_ruleset(acc, value)
			else
				local key, val = t:match("^([^=]+)=(.*)$")
				if key then
					acc.extra[#acc.extra + 1] = { k = key, v = val }
				end
			end
		end
	end
end

function action_template_preview()
	HTTP.prepare_content("application/json")
	local name = HTTP.formvalue("name") or ""
	local custom = HTTP.formvalue("url") or ""
	local force = HTTP.formvalue("force") == "1"

	local url, cache_id, label
	if custom ~= "" then
		if not custom:match("^https?://") then
			HTTP.write_json({ status = "error", message = "Invalid template URL" })
			return
		end
		url = custom
		cache_id = "custom_" .. custom
		label = custom:match("([^/]+)$") or custom
	else
		local file = io.open("/usr/share/openclash/res/sub_ini.list", "r")
		local tpl_file
		if file then
			for line in file:lines() do
				local n, fl, u = line:match("^([^,]*),([^,]*),(.+)$")
				if n == name and u then
					url, tpl_file = u, fl
					break
				end
			end
			file:close()
		end
		if not url then
			HTTP.write_json({ status = "error", message = "Template not found" })
			return
		end
		cache_id = tpl_file or name
		label = name
	end

	local path = tpl_cache_path(cache_id)
	local ok, fetched = tpl_fetch(url, path, force)
	if not ok then
		HTTP.write_json({ status = "error", message = "Failed to fetch template" })
		return
	end

	local acc = { groups = {}, rulesets = {}, extra = {} }
	tpl_parse(path, acc, 0, force)
	if #acc.groups == 0 and #acc.rulesets == 0 then
		-- the newer YAML templates only fill their structure in at generation time
		local is_yaml = url:match("%.ya?ml") ~= nil
		if not is_yaml then
			local f = io.open(path, "r")
			if f then
				local head = f:read(512) or ""
				f:close()
				is_yaml = head:match("^%s*custom%s*:") ~= nil
			end
		end
		if is_yaml then
			HTTP.write_json({ status = "error", message = "YAML template" })
		else
			HTTP.write_json({ status = "error", message = "Unsupported template format" })
		end
		return
	end

	local refs = {}
	local tests, smart = 0, 0
	for _, g in ipairs(acc.groups) do
		if g.type == "url-test" or g.type == "fallback" or g.type == "load-balance" then
			tests = tests + 1
		elseif g.type == "smart" then
			smart = smart + 1
		end
		for _, m in ipairs(g.members) do
			if m.k == "ref" then
				refs[m.v] = (refs[m.v] or 0) + 1
			end
		end
	end
	for _, g in ipairs(acc.groups) do
		g.refs = refs[g.name] or 0
	end

	local st = fs.stat(path)
	HTTP.write_json({
		status = "success",
		source = { name = label, url = url, age = st and (os.time() - st.mtime) or 0, from_cache = not fetched },
		summary = { groups = #acc.groups, sets = #acc.rulesets, tests = tests, smart = smart },
		groups = acc.groups,
		rulesets = acc.rulesets,
		extra = acc.extra
	})
end

local function convert_uploaded_overwrite(stage)
	local converter = "/usr/share/openclash/openclash_sub_overwrite.rb"
	if not fs.access(converter) then return nil end
	local rc = SYS.call(string.format("ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 %s normalize %s >/dev/null 2>&1",
		UTIL.shellquote(converter), UTIL.shellquote(stage)))
	if rc == 0 then return nil end
	return "Invalid overwrite module content"
end

function action_upload_overwrite()
	local overwrite_dir = "/etc/openclash/overwrite/"
	local filename
	local file_size, failure, finish = receive_config(function(meta)
		filename = meta and meta.file
		if not is_safe_filename(filename) then return nil, "Invalid filename" end
		nixio.fs.mkdir(overwrite_dir)
		return overwrite_dir .. filename
	end, convert_uploaded_overwrite, nil, install_module)
	HTTP.prepare_content("application/json")
	if failure then HTTP.write_json({status = "error", message = failure}); return end

	local config_values = {}
	local raw_config = HTTP.formvalue("config") or ""
	if raw_config ~= "" then
		for line in raw_config:gmatch("[^\n]+") do
			local config_value = line:match("^%s*(.-)%s*$")
			if config_value and config_value ~= "" then
				table.insert(config_values, config_value)
			end
		end
	end
	local enable = HTTP.formvalue("enable")
	local order = HTTP.formvalue("order")
	local param = HTTP.formvalue("param")
	local desc = HTTP.formvalue("desc")

	local saved = fs.commit_config_change(uci, function()
		local section, max_order = nil, -1
		local _, read_error = uci:foreach("openclash", "config_overwrite", function(s)
			if s.name == filename then section = s end
			max_order = math.max(max_order, tonumber(s.order) or -1)
		end)
		if read_error then return false end
		local sid = section and section[".name"] or uci:add("openclash", "config_overwrite")
		if not sid then return false end
		local changes = {name = filename, type = "file", url = "", param = param, desc = desc}
		if enable ~= nil or not (section and section.enable) then changes.enable = enable or "0" end
		if order ~= nil or not section then changes.order = tostring(tonumber(order) or max_order + 1) end
		if not uci:tset("openclash", sid, changes) then return false end
		if #config_values > 0 then
			if not uci:set_list("openclash", sid, "config", config_values) then return false end
		elseif section and section.config and not uci:delete("openclash", sid, "config") then
			return false
		end
		return true
	end)
	finish(saved)
	if not saved then
		HTTP.write_json({status = "error", message = luci.i18n.translate("Failed to save")})
		return
	end

	HTTP.write_json({
		status = "success",
		message = "Overwrite file uploaded successfully",
		filename = filename,
		file_path = overwrite_dir .. filename,
		file_size = file_size,
		readable_size = fs.filesize(file_size)
	})
end

-- Shipped modules describe themselves in the #!DESC info line, UCI desc is only set by the add dialog
local function overwrite_module_desc(name, uci_desc)
	if uci_desc and uci_desc ~= "" then
		return uci_desc
	end
	if not name or name == "" or name:find("[/\\]") or name:find("%.%.") then
		return ""
	end
	local file = io.open("/etc/openclash/overwrite/" .. name, "r")
	if not file then
		return ""
	end
	local head = file:read(8192) or ""
	file:close()
	local desc = head:match("#![ \t]*[Dd][Ee][Ss][Cc][ \t]*[=:][ \t]*([^\r\n]*)")
	if not desc then
		return ""
	end
	return (desc:gsub("[ \t]+$", ""):sub(1, 200))
end

function action_overwrite_subscribe_info()
	local method = HTTP.getenv("REQUEST_METHOD")
	local filename = HTTP.formvalue("filename")
	local old_filename = HTTP.formvalue("old_filename")
	local typ = HTTP.formvalue("type") or "file"
	local section_name = nil
	local old_section_name = nil

	if (filename and not is_safe_filename(filename)) or (old_filename and old_filename ~= "" and not is_safe_filename(old_filename)) then
		HTTP.prepare_content("application/json")
		HTTP.write_json({status = "error", message = "Invalid filename"})
		return
	end

	if filename then
		section_name = filename:match("([^/]+)$")
	end
	if old_filename then
		old_section_name = old_filename:match("([^/]+)$")
	end

	if method == "GET" then
		local result = {}
		uci:foreach("openclash", "config_overwrite", function(s)
			if s.name then
				local config_value = ""
				if s.config then
					local config_items = type(s.config) == "table" and s.config or { s.config }
					local config_list = {}
					for _, item in ipairs(config_items) do
						if item and item ~= "" then
							table.insert(config_list, tostring(item))
						end
					end
					if #config_list > 0 then
						config_value = config_list
					end
				end

				result[s.name] = {
					url = s.url or "",
					config = config_value,
					update_days = s.update_days or "",
					update_hour = s.update_hour or "",
					order = tonumber(s.order) or 0,
					type = s.type or "file",
					param = s.param or "",
					desc = overwrite_module_desc(s.name, s.desc),
					official = tonumber(s.official) or 0,
					dedicated = tonumber(s.dedicated) or 0,
					extract = tonumber(s.extract) or 0,
					ua = s.ua or "",
					enable = tonumber(s.enable) or 0
				}
			end
		end)
		HTTP.prepare_content("application/json")
		HTTP.write_json({status="success", data=result})
		return
	elseif method == "POST" then
		if not section_name then
			HTTP.status(500, "Missing filename")
			return
		end
		local url = HTTP.formvalue("url") or ""
		local update_days = HTTP.formvalue("update_days") or ""
		local update_hour = HTTP.formvalue("update_hour") or ""
		local order = HTTP.formvalue("order")
		local param = HTTP.formvalue("param") or ""
		local desc = HTTP.formvalue("desc")
		local config_values = {}
		local raw_config = HTTP.formvalue("config") or ""
		if raw_config ~= "" then
			for line in raw_config:gmatch("[^\n]+") do
				local config_value = line:match("^%s*(.-)%s*$")
				if config_value and config_value ~= "" then
					table.insert(config_values, config_value)
				end
			end
		end
		typ = HTTP.formvalue("type") or typ or "file"
		local enable = HTTP.formvalue("enable")
		local stream_progress = HTTP.formvalue("stream") == "1"

		-- a streamed reply already carries progress lines, its result must travel the same channel
		local function respond_json(payload)
			if stream_progress then
				stream_line(json.stringify(payload))
				return
			end
			HTTP.prepare_content("application/json")
			HTTP.write_json(payload)
		end

		-- set it now: the validation errors below answer on this channel too, and a header
		-- added after the first progress line would be ignored
		if stream_progress then
			HTTP.prepare_content("text/plain; charset=utf-8")
		end

		local parsed_links = {}
		local normalized_links_text = ""
		if typ == "http" then
			if not url or url == "" then
				respond_json({
					status = "error",
					message = "Subscribe URL cannot be empty"
				})
				return
			end
			local raw_lines = {}
			for line in url:gmatch("[^\r\n]+") do
				local trimmed = line:match("^%s*(.-)%s*$")
				if trimmed ~= "" then
					raw_lines[#raw_lines + 1] = trimmed
				end
			end
			normalized_links_text = table.concat(raw_lines, "\n")
			local invalid_links
			parsed_links, invalid_links = fs.parse_sub_overwrite_links(normalized_links_text)
			if #parsed_links == 0 or invalid_links > 0 then
				respond_json({
					status = "error",
					message = "Invalid subscription URL format"
				})
				return
			end
		end

		-- locate the section to update (rename source or the section with the target name)
		local target_section = nil
		local rename_source = nil
		local max_order = -1
		local _, read_error = uci:foreach("openclash", "config_overwrite", function(s)
			max_order = math.max(max_order, tonumber(s.order) or -1)
			if s.name == section_name then
				target_section = s
			end
			if old_section_name and old_section_name ~= "" and old_section_name ~= section_name and s.name == old_section_name then
				rename_source = s
			end
		end)

		local directory = "/etc/openclash/overwrite"
		local file_path = directory .. "/" .. section_name
		local section = rename_source or target_section
		local existing_url = section and section.url or ""
		local existing_ua = section and section.ua or ""
		local existing_extract = section and tonumber(section.extract) == 1
		local is_dedicated = section and tonumber(section.dedicated) == 1 or false
		local stored_url = url
		local stored_extract = nil
		local stored_ua = nil
		local renaming = old_section_name and old_section_name ~= "" and old_section_name ~= section_name
		local old_file = renaming and directory .. "/" .. old_section_name
		if is_dedicated and renaming then
			respond_json({status="error", message="Rename File Failed"})
			return
		end
		if read_error then
			respond_json({status="error", message=luci.i18n.translate("Failed to save")})
			return
		end
		if renaming and ((not rename_source and not fs.isfile(old_file)) or target_section or fs.access(file_path)) then
			respond_json({status="error", message="Rename File Failed"})
			return
		end
		if not section and #config_values == 0 then
			respond_json({status="error", message="Config file match cannot be empty"})
			return
		end
		local need_download = false
		local etag_path = nil

		if typ == "http" then
			etag_path = file_path
			if HTTP.formvalue("refresh") == "1" or existing_url ~= normalized_links_text or not fs.access(file_path) then
				need_download = true
			end
		end

		local downloaded = false
		local finish
		local etag_url, etag
		nixio.fs.mkdir(directory)
		if need_download then
			local default_ua = existing_ua ~= "" and existing_ua or "auto"
			local on_progress = nil
			if stream_progress then
				on_progress = function(received, total)
					stream_line(json.stringify({type = "progress", received = received, total = total}))
				end
			end
			local rc, content, content_type
			if #parsed_links == 1 then
				rc, content, content_type, etag_url, etag = fs.fetch_sub_overwrite_content(normalized_links_text, default_ua, section_name, on_progress, etag_path)
			else
				rc, content, content_type = fs.fetch_sub_overwrite_content(normalized_links_text, default_ua, section_name, on_progress)
			end
			if rc == 6 then
				need_download = false
			elseif rc ~= 0 then
				local message = "Download failed"
				if rc == 2 then
					message = "Invalid subscription URL format"
				elseif rc == 4 or rc == 5 then
					message = "Invalid overwrite module content"
				end
				respond_json({status="error", message=message})
				return
			end
			if need_download then
				if content_type ~= "config" and content_type ~= "module" and content_type ~= "converted" then
					respond_json({status="error", message="Invalid overwrite module content"})
					return
				end
				local tmp_file = fs.upload_path(directory)
				if tmp_file and fs.writefile(tmp_file, content) and fs.chmod(tmp_file, "rw-r--r--") then
					finish = install_module(tmp_file, file_path)
				end
				if not finish then
					if tmp_file then fs.unlink(tmp_file) end
					respond_json({status="error", message="Failed to save downloaded file"})
					return
				end
				downloaded = true
				if content_type == "config" then
					stored_url = normalized_links_text
					stored_extract = "1"
					stored_ua = nil
				elseif is_dedicated then
					stored_url = normalized_links_text
					stored_extract = nil
					stored_ua = parsed_links[1] and parsed_links[1].ua or nil
					if (not stored_ua or stored_ua == "") and normalized_links_text == existing_url and existing_ua ~= "" then
						stored_ua = existing_ua
					end
					if stored_ua == "" then stored_ua = nil end
				else
					stored_url = parsed_links[1] and parsed_links[1].url or url
					stored_extract = content_type == "converted" and "1" or nil
					stored_ua = parsed_links[1] and parsed_links[1].ua or nil
					if (not stored_ua or stored_ua == "") and normalized_links_text == existing_url and existing_ua ~= "" then
						stored_ua = existing_ua
					end
					if stored_ua == "" then stored_ua = nil end
				end
			end
		end

		if downloaded then
			-- the new content is already staged; keep the old file until settings commit
		elseif old_file then
			if not fs.rename(old_file, file_path) then
				respond_json({status="error", message="Rename File Failed"})
				return
			end
			finish = function(saved) if not saved then fs.rename(file_path, old_file) end end
		else
			if typ == "http" then
				if is_dedicated then
					stored_url = normalized_links_text
					stored_extract = existing_extract and "1" or nil
					local line_ua = parsed_links[1] and parsed_links[1].ua or ""
					if line_ua ~= "" then
						stored_ua = line_ua
					elseif existing_ua ~= "" then
						stored_ua = existing_ua
					else
						stored_ua = nil
					end
				elseif existing_extract or #parsed_links > 1 then
					stored_url = normalized_links_text
					stored_extract = "1"
					stored_ua = existing_ua ~= "" and existing_ua or nil
				else
					stored_url = parsed_links[1] and parsed_links[1].url or url
					local line_ua = parsed_links[1] and parsed_links[1].ua or ""
					if line_ua ~= "" then
						stored_ua = line_ua
					elseif normalized_links_text == existing_url then
						stored_ua = existing_ua ~= "" and existing_ua or nil
					else
						stored_ua = nil
					end
					stored_extract = nil
				end
			else
				stored_url = ""
				stored_extract = nil
				stored_ua = nil
			end
			if not fs.access(file_path) then
				if not fs.writefile(file_path, "") then
					respond_json({status="error", message="Failed to write config file"})
					return
				end
				finish = function(saved) if not saved then fs.unlink(file_path) end end
			end
		end

		local saved = fs.commit_config_change(uci, function()
			local order_num = tonumber(order) or (section and tonumber(section.order)) or max_order + 1
			local enable_num = tonumber(enable) or (section and tonumber(section.enable)) or 0
			local sid = section and section[".name"]
			if not sid then
				sid = uci:add("openclash", "config_overwrite")
				if not sid then return false end
				uci:set("openclash", sid, "name", section_name)
				uci:delete("openclash", sid, "dedicated")
			end
			if not uci:tset("openclash", sid, {
				name = section_name, type = typ, update_days = update_days, update_hour = update_hour,
				param = param, order = tostring(order_num), enable = enable_num == 1 and "1" or "0"
			}) then return false end
			if desc ~= nil then uci:set("openclash", sid, "desc", desc) end
			if typ == "http" then
				uci:set("openclash", sid, "url", stored_url or "")
				if stored_extract then
					uci:set("openclash", sid, "extract", stored_extract)
				else
					uci:delete("openclash", sid, "extract")
				end
				if stored_ua and stored_ua ~= "" then
					uci:set("openclash", sid, "ua", stored_ua)
				else
					uci:delete("openclash", sid, "ua")
				end
			else
				uci:set("openclash", sid, "url", "")
				uci:delete("openclash", sid, "extract")
				uci:delete("openclash", sid, "ua")
			end
			if #config_values > 0 then
				uci:delete("openclash", sid, "config")
				if not uci:set_list("openclash", sid, "config", config_values) then return false end
			end
			return true
		end)
		if finish then finish(saved) end
		if not saved then
			respond_json({status="error", message=luci.i18n.translate("Failed to save")})
			return
		end
		if etag_url and etag and etag ~= "" then
			SYS.call(string.format(
				"sh /usr/share/openclash/openclash_sub_overwrite.sh save-etag %s %s %s >/dev/null 2>&1",
				UTIL.shellquote(etag_url), UTIL.shellquote(etag), UTIL.shellquote(file_path)
			))
		end
		if downloaded and old_file then fs.unlink(old_file) end
		SYS.call("/etc/init.d/openclash reload cron >/dev/null 2>&1")
		respond_json({status="success"})
		return
	else
		HTTP.status(500, "Method Not Allowed")
	end
end

-- Reads and classifies remote module content so the add dialog can prefill its fields.
function action_overwrite_module_preview()
	local url = HTTP.formvalue("url") or ""
	local parsed_links, invalid_links = fs.parse_sub_overwrite_links(url)

	HTTP.prepare_content("text/plain; charset=utf-8")
	if #parsed_links == 0 or invalid_links > 0 then
		stream_line(json.stringify({type = "result", status = "error", message = "Invalid subscription URL format"}))
		return
	end

	local on_progress = function(received, total)
		stream_line(json.stringify({type = "progress", received = received, total = total}))
	end
	local rc, content, content_type = fs.fetch_sub_overwrite_content(url, "auto", "", on_progress)
	if rc ~= 0 then
		local message = "Download failed"
		if rc == 2 then
			message = "Invalid subscription URL format"
		elseif rc == 4 or rc == 5 then
			message = "Invalid overwrite module content"
		end
		stream_line(json.stringify({type = "result", status = "error", message = message}))
		return
	end

	-- only the head is needed: the markers live at the top of the file
	local head = (content or ""):sub(1, 131072)
	-- raw control bytes would break the JSON response; whitespace stays intact
	head = head:gsub("[%z\1-\8\11\12\14-\31\127]", "")
	stream_line(json.stringify({type = "result", status = "success", content = head, content_type = content_type}))
end

function action_overwrite_file_list()
	local overwrite_files = {}
	local custom_file = "/etc/openclash/custom/openclash_custom_overwrite.sh"

	if fs.access(custom_file) then
		local stat = fs.stat(custom_file)
		if stat and stat.type == "regular" then
			table.insert(overwrite_files, {
				name = "openclash_custom_overwrite.sh",
				path = custom_file,
				size = stat.size,
				mtime = stat.mtime
			})
		end
	end

	local overwrite_dir = "/etc/openclash/overwrite/"
	if fs.access(overwrite_dir) then
		local files = fs.dir(overwrite_dir)
		if files then
			for _, file in ipairs(files) do
				local full_path = overwrite_dir .. file
				local stat = fs.stat(full_path)
				if stat and stat.type == "regular" and file:sub(1, 1) ~= "." and not file:match("%.backup%.") and not file:match("%.tmp$") then
					table.insert(overwrite_files, {
						name = file,
						path = full_path,
						size = stat.size,
						mtime = stat.mtime
					})
				end
			end
		end
	end

	table.sort(overwrite_files, function(a, b)
		return (a.mtime or 0) > (b.mtime or 0)
	end)

	HTTP.prepare_content("application/json")
	HTTP.write_json({
		overwrite_files = overwrite_files,
		total_count = #overwrite_files
	})
end

function delete_overwrite_file()
	local filename = HTTP.formvalue("filename")
	if not filename or filename == "" then
		HTTP.prepare_content("application/json")
		HTTP.write_json({status="error", message="Missing filename"})
		return
	end
	if not is_safe_filename(filename) then
		HTTP.prepare_content("application/json")
		HTTP.write_json({status="error", message="Invalid filename"})
		return
	end
	local overwrite_dir = "/etc/openclash/overwrite/"
	local file_path = overwrite_dir .. filename

	if fs.access(file_path) then
		fs.unlink(file_path)
	end

	uci:foreach("openclash", "config_overwrite", function(s)
		if s.name == filename then
			uci:delete("openclash", s[".name"])
			return false
		end
	end)
	uci:commit("openclash")

	local order_list = {}
	uci:foreach("openclash", "config_overwrite", function(s)
		table.insert(order_list, { section = s[".name"], order = tonumber(s.order) or 0 })
	end)
	table.sort(order_list, function(a, b) return a.order < b.order end)
	for idx, item in ipairs(order_list) do
		uci:set("openclash", item.section, "order", tostring(idx))
	end
	uci:commit("openclash")

	HTTP.prepare_content("application/json")
	HTTP.write_json({status="success"})
end

-- Copies a module file and the UCI info that makes it run; the copy starts disabled
-- with the next order so the original keeps its place in the pipeline.
function duplicate_overwrite_module()
	local overwrite_dir = "/etc/openclash/overwrite/"
	local filename = HTTP.formvalue("filename")
	local new_name = HTTP.formvalue("new_name")
	local next_order = 0
	local source_section = nil
	local target_exists = false

	local function fail(message)
		HTTP.prepare_content("application/json")
		HTTP.write_json({status="error", message=message})
	end

	if not filename or filename == "" or not new_name or new_name == "" then
		fail("Missing filename")
		return
	end
	if not is_safe_filename(filename) or not is_safe_filename(new_name) then
		fail("Invalid filename")
		return
	end

	local src_path = overwrite_dir .. filename
	local dst_path = overwrite_dir .. new_name
	if not fs.access(src_path) then
		fail("Module file not found")
		return
	end

	uci:foreach("openclash", "config_overwrite", function(s)
		local order = tonumber(s.order)
		if order and order > next_order then
			next_order = order
		end
		if s.name == filename then
			source_section = s
		elseif s.name == new_name then
			target_exists = true
		end
	end)

	if target_exists or fs.access(dst_path) then
		fail("Target module already exists")
		return
	end
	if not fs.copy(src_path, dst_path) then
		fail("Failed to copy module file")
		return
	end

	local config_values = {}
	local source_config = source_section and source_section.config or nil
	if type(source_config) == "table" then
		for _, item in ipairs(source_config) do
			if item and item ~= "" then
				table.insert(config_values, tostring(item))
			end
		end
	elseif type(source_config) == "string" and source_config ~= "" then
		table.insert(config_values, source_config)
	end
	if #config_values == 0 then
		config_values = {"all"}
	end

	local sid = uci:add("openclash", "config_overwrite")
	uci:set("openclash", sid, "name", new_name)
	uci:set("openclash", sid, "type", "file")
	uci:set("openclash", sid, "url", "")
	uci:set("openclash", sid, "enable", "0")
	uci:set("openclash", sid, "order", tostring(next_order + 1))
	uci:delete("openclash", sid, "dedicated")
	uci:set_list("openclash", sid, "config", config_values)
	if source_section then
		if source_section.param and source_section.param ~= "" then
			uci:set("openclash", sid, "param", source_section.param)
		end
		if source_section.desc and source_section.desc ~= "" then
			uci:set("openclash", sid, "desc", source_section.desc)
		end
	end
	uci:commit("openclash")

	HTTP.prepare_content("application/json")
	HTTP.write_json({status="success", filename=new_name, file_path=dst_path})
end

function action_get_subscribe_data()
	local filename = HTTP.formvalue("filename")
	if not filename then
		HTTP.status(500, "Bad Request")
		return
	end

	local data = {}
	local config_file = HTTP.formvalue("config_file")
	uci:foreach("openclash", "config_subscribe", function(s)
		if s.name == filename and (not config_file or fs.age_config_name(config_file) == filename) then
			data = s
			-- UCI list fields: convert to newline-separated strings for frontend
			local sid = s['.name']
			for _, field in ipairs({"sub_headers", "keyword", "ex_keyword", "custom_params"}) do
				local raw = uci:get_list("openclash", sid, field)
				if raw then
					data[field] = table.concat(raw, "\n")
				end
			end
			local schedule = fs.config_subscribe_schedule(sid)
			for option, value in pairs({
				auto_update = schedule.auto_update,
				config_auto_update_mode = schedule.mode,
				config_update_week_time = schedule.week,
				auto_update_time = schedule.hour,
				config_update_interval = schedule.interval,
			}) do
				if data[option] == nil or data[option] == "" then
					data[option] = value
				end
			end
			return false
		end
	end)

	local keys, err = fs.get_age_keys(filename, uci, config_file)
	if err then
		HTTP.status(500, "Failed to read config")
		return
	end
	data.config_file = config_file
	data.config_age_hidden = keys.hidden
	data.config_age_secret = keys.secret
	data.config_age_public = keys.public
	data.config_age_algo = keys.algo

	HTTP.prepare_content("application/json")
	HTTP.write_json(data)
end

function action_get_subscribe_info_data()
	local filename = HTTP.formvalue("filename")
	if not filename then
		HTTP.status(500, "Bad Request")
		return
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json(get_sub_url(filename, HTTP.formvalue("config_file")))
end

function action_subconverter_version()
	local raw_url = HTTP.formvalue("url") or ""
	local version_url, err = parse_subconverter_version_url(raw_url)
	HTTP.prepare_content("application/json")

	if not version_url then
		HTTP.write_json({status = "error", message = err or "invalid"})
		return
	end

	local cmd = table.concat({
		"curl -fsS --connect-timeout 3 -m 6 --retry 0",
		"-H " .. UTIL.shellquote("Accept: text/plain, */*"),
		"-H " .. UTIL.shellquote("Origin: https://openclash.local"),
		"-H " .. UTIL.shellquote("Sec-Fetch-Mode: cors"),
		"-H " .. UTIL.shellquote("Sec-Fetch-Dest: empty"),
		"-H " .. UTIL.shellquote("User-Agent: OpenClash Subconverter Version Check"),
		UTIL.shellquote(version_url),
		"2>/dev/null | head -c 4096"
	}, " ")
	local version = sanitize_subconverter_version_text(SYS.exec(cmd))

	if version == "" then
		HTTP.write_json({status = "unrecognized"})
	else
		HTTP.write_json({status = "success", version = version})
	end
end

function action_generate_age_key()
	local algo = HTTP.formvalue("algo") or "keygen"
	local cmd = string.format("%s age %s", meta_core_path, (algo == "pq" and "keygen-pq" or "keygen"))
	local out = SYS.exec(cmd .. " 2>/dev/null")
	local secret = out:match("(AGE%-SECRET%-KEY%-%S+)")
	local public = out:match("# public key: ([^\n\r]+)")
	HTTP.prepare_content("application/json")
	if not secret then
		HTTP.write_json({status = "error", message = "Failed to generate age key", output = out})
		return
	end
	HTTP.write_json({status = "success", secret = secret, public = public})
end

function action_cal_age_public_key()
	local secret = HTTP.formvalue("secret") or ""
	if secret == "" then
		HTTP.prepare_content("application/json")
		HTTP.write_json({status = "error", message = "Secret key is required"})
		return
	end
	local cmd = string.format("%s age convert %s", meta_core_path, UTIL.shellquote(secret))
	local out = SYS.exec(cmd .. " 2>/dev/null")
	HTTP.prepare_content("application/json")
	if out and out:match("^age") then
		HTTP.write_json({status = "success", public = out})
	else
		HTTP.write_json({status = "error", message = "Failed to calculate public key, invalid secret key", output = out})
	end
end

function action_add_age_config()
	local name = HTTP.formvalue("name")
	local sub_overwrite_url = HTTP.formvalue("sub_overwrite_url") or ""
	HTTP.prepare_content("application/json")
	if not is_safe_filename(name) then
		HTTP.write_json({status = "error", message = "Invalid filename"})
		return
	end
	local proposed, err = requested_age_keys()
	local create = HTTP.formvalue("create") == "1"
	local function save()
		if not create then
			local path = HTTP.formvalue("config_file")
			if path and fs.age_config_name(path) ~= name then return false end
			local current, read_error = fs.get_age_keys(name, uci, path)
			if read_error or current.hidden then return false end
			return fs.change_age_keys(uci, name, proposed, current)
		end
		if not proposed then return false end
		local target = "/etc/openclash/config/" .. name
		local alias = fs.age_config_name(name)
		local current, read_error = fs.get_age_keys(alias, uci, name)
		if read_error or current.hidden or current.section or not create_new_file(target) then return false end
		local ok, saved = pcall(fs.change_age_keys, uci, alias, proposed, current, target)
		if ok and saved then return true end
		fs.unlink(target)
		return false
	end
	if err or not fs.with_config_lock(save) then
		HTTP.write_json({status = "error", message = "Failed to save"})
		return
	end
	if sub_overwrite_url ~= "" then
		fs.apply_sub_overwrite_links(sub_overwrite_url, (name:gsub("%.ya?ml$", "")), fs.config_file_path(name), "auto")
	end
	HTTP.write_json({status = "success"})
end

function oix_login_info_save()
	local ok = true
	local checkin = HTTP.formvalue("checkin")
	local show_info_page = HTTP.formvalue("show_info_page")
	local interval = HTTP.formvalue("interval")
	local multiple = HTTP.formvalue("multiple")

	if checkin ~= nil and checkin ~= "0" and checkin ~= "1" then ok = false end
	if show_info_page ~= nil and show_info_page ~= "0" and show_info_page ~= "1" then ok = false end
	if interval ~= nil then
		local n = tonumber(interval)
		if not n or n % 1 ~= 0 or n < 1 or n > 720 then ok = false end
	end
	if multiple ~= nil then
		local n = tonumber(multiple)
		if not n or n % 1 ~= 0 or n < 1 or n > 100 then ok = false end
	end

	if ok then
		if checkin then uci:set("openclash", "config", "oix_checkin", checkin) end
		if show_info_page then uci:set("openclash", "config", "oix_show_info_page", show_info_page) end
		if interval then uci:set("openclash", "config", "oix_checkin_interval", tostring(tonumber(interval))) end
		if multiple then uci:set("openclash", "config", "oix_checkin_multiple", tostring(tonumber(multiple))) end
		ok = uci:commit("openclash")
	end

	HTTP.prepare_content("application/json")
	HTTP.header("Cache-Control", "no-store")
	HTTP.write_json({status = ok and "success" or "error"})
end

function action_theme_get()
	local result = {
		mode = uci:get("openclash", "config", "theme_mode") or "",
		name = uci:get("openclash", "config", "theme_name") or "",
		custom = uci:get("openclash", "config", "theme_custom") or ""
	}
	HTTP.prepare_content("application/json")
	HTTP.write_json(result)
end

function action_theme_save()
	local mode = HTTP.formvalue("mode") or ""
	local name = HTTP.formvalue("name") or ""
	local custom = HTTP.formvalue("custom")
	if mode ~= "" then
		if mode ~= "light" and mode ~= "dark" and mode ~= "auto" then
			HTTP.status(400, "Invalid mode")
			HTTP.write_json({status = "error", msg = "invalid mode"})
			return
		end
		uci:set("openclash", "config", "theme_mode", mode)
	end
	if name ~= "" then
		local valid = {classic = true, cyan = true, indigo = true, graphite = true, amber = true, imperial = true, rose = true, smoky = true, custom = true}
		if not valid[name] then
			HTTP.status(400, "Invalid theme")
			HTTP.write_json({status = "error", msg = "invalid theme"})
			return
		end
		uci:set("openclash", "config", "theme_name", name)
	end
	if custom ~= nil then
		custom = custom:lower()
		if custom == "" then
			uci:delete("openclash", "config", "theme_custom")
		elseif custom:match("^#%x%x%x%x%x%x$") then
			uci:set("openclash", "config", "theme_custom", custom)
		else
			HTTP.status(400, "Invalid color")
			HTTP.write_json({status = "error", msg = "invalid color"})
			return
		end
	end
	uci:commit("openclash")
	HTTP.prepare_content("application/json")
	HTTP.write_json({status = "success"})
end

local function oix_valid_token(token)
	return type(token) == "string" and #token >= 32 and #token <= 128 and token:match("^[0-9a-f]+$") ~= nil
end

local oix_quote = UTIL.shellquote

local function oix_progress(stage, text)
	stream_line(json.stringify({stage = stage, text = luci.i18n.translate(text)}))
end

local OIX_CORE_MISSING = "The oixCloud core is not installed or too old; install it from the Core settings and try again"

-- subscription entries of the account carry this in place of an address
local OIX_MANAGED_ADDRESS = "oixcloud://managed"

local function oix_core_ready()
	local version = coremetacv()
	return version ~= "0" and string.match(version, "oix") ~= nil
		and SYS.call(oix_quote(meta_core_path) .. " oix managed-config --check >/dev/null 2>&1") == 0
end

-- The overview card polls oix_info every minute, so the capability is answered
-- by one core run and kept until the core file is replaced.
local function oix_team_supported()
	local st = nixio.fs.stat(meta_core_path)
	local key = st and (tostring(st.mtime) .. "-" .. tostring(st.size)) or ""
	local supported = fs.cached_value("oix_team_cache", key, function()
		local version = coremetacv()
		if version == "0" or not string.match(version, "oix") then return "0" end
		return SYS.call(oix_quote(meta_core_path) .. " oix team --check >/dev/null 2>&1") == 0 and "1" or "0"
	end)
	return supported == "1"
end

local OIX_INSTALL_COMMAND = "OIX_INSTALL_ONLY=1 /usr/share/openclash/openclash_core.sh Oix >/dev/null 2>&1"
local OIX_INSTALL_STAMP = "/tmp/oix_core_install_tried"

-- Everything that talks to the panel runs through the core, so it comes first.
-- A background read never waits for it, and starts one install per ten minutes.
local function oix_ensure_core(report, background)
	if oix_core_ready() then return true end
	if background then
		if os.time() - (fs.mtime(OIX_INSTALL_STAMP) or 0) >= 600 then
			fs.writefile(OIX_INSTALL_STAMP, "")
			SYS.call(OIX_INSTALL_COMMAND .. " &")
		end
		return nil, OIX_CORE_MISSING
	end
	if report then oix_progress("downloading_core", "Installing oixCloud core and restarting...") end
	SYS.call(OIX_INSTALL_COMMAND)
	if oix_core_ready() then return true end
	return nil, OIX_CORE_MISSING
end

local function oix_cli_error(reply, fallback)
	if not reply then return OIX_CORE_MISSING end
	return reply.error or fallback
end

local function oix_account_token(token)
	if not oix_valid_token(token) then return nil, "invalid token" end
	local reply = fs.oix_cli("account", {token = token, token_login = true})
	if not reply or reply.error or not oix_valid_token(reply.token) then
		return nil, oix_cli_error(reply, "login failed")
	end
	return reply.token
end

local OIX_GOOGLE_FLOW = "/tmp/oix_google_login"

local oix_with_google_flow = fs.oix_with_session_lock

local function oix_write_private(path, value)
	local data = json.stringify(value)
	if fs.access(path) and not fs.unlink(path) then return false end
	local file = nixio.open(path, nixio.open_flags("wronly", "creat", "excl"), "600")
	if not file then return false end
	local written = file:write(data)
	if file:close() and written == #data then return true end
	fs.unlink(path)
	return false
end

local function oix_begin_login(code, state)
	return oix_with_google_flow(function()
		local verifier
		if code and code ~= "" then
			local flow = json.parse(fs.readfile(OIX_GOOGLE_FLOW) or "")
			if type(flow) ~= "table" or type(state) ~= "string" or flow.state ~= state then
				return {error = "Google sign-in expired or could not be verified, please try again"}
			end
			if type(flow.verifier) ~= "string" or (tonumber(flow.expires) or 0) <= os.time()
				or type(code) ~= "string" or #code ~= 64 or code:find("[^0-9a-f]") then
				fs.unlink(OIX_GOOGLE_FLOW)
				return {error = "Google sign-in expired or could not be verified, please try again"}
			end
			verifier = flow.verifier
		end
		local id = SYS.uniqueid(16)
		if not id or id == "" or not oix_write_private(OIX_GOOGLE_FLOW, {attempt = id}) then return nil end
		uci:load("openclash")
		return {id = id, previous = uci:get("openclash", "config", "oix_token"), verifier = verifier}
	end)
end

local function oix_b64url(bytes)
	return (nixio.bin.b64encode(bytes):gsub("=+$", ""):gsub("%+", "-"):gsub("/", "_"))
end

-- The panel only wants a PKCE pair and a state in the URL, and the browser brings the code back
-- on its own, so the sign-in can start without a core. The verifier stays on the router; the
-- challenge is its SHA-256, which reaches the panel as the base64url of the raw digest.
local function oix_google_pkce()
	local handle = io.open("/dev/urandom", "rb")
	if not handle then return nil end
	local random = handle:read(64)
	handle:close()
	if type(random) ~= "string" or #random ~= 64 then return nil end
	local verifier = oix_b64url(random:sub(1, 32))
	local digest = (SYS.exec("printf '%s' " .. UTIL.shellquote(verifier) .. " | sha256sum 2>/dev/null") or ""):match("^(%x+)")
	if not digest or #digest ~= 64 then return nil end
	local raw = digest:gsub("%x%x", function(byte) return string.char(tonumber(byte, 16)) end)
	return oix_b64url(random:sub(33, 64)), verifier, oix_b64url(raw)
end

local function oix_owns_login(attempt)
	local flow = json.parse(fs.readfile(OIX_GOOGLE_FLOW) or "")
	uci:load("openclash")
	return type(flow) == "table" and flow.attempt == attempt.id
		and uci:get("openclash", "config", "oix_token") == attempt.previous
end

local function oix_commit_account(change_session)
	if not change_session then return uci:commit("openclash") end
	local list = "/etc/openclash/.oix_dns"
	local previous = list .. ".previous"
	local saved = fs.access(list)
	if saved and not fs.rename(list, previous) then return false end
	if not uci:commit("openclash") then
		if saved then fs.rename(previous, list) end
		return false
	end
	fs.unlink(previous)
	return true
end

local function oix_clear_account(token, cancel_login)
	local outcome = oix_with_google_flow(function()
		uci:load("openclash")
		if uci:get("openclash", "config", "oix_token") ~= token then return "session_changed" end
		local removed, failed = {}, false
		local function remove(section, option, value)
			if value == nil or failed then return end
			if not uci:delete("openclash", section, option) then failed = true; return end
			removed[#removed + 1] = {section, option, value}
		end
		local account = uci:get_all("openclash", "config")
		if not account then return "storage" end
		for _, option in ipairs({"oix_token", "oix_team_member_id", "oix_email", "oix_passwd", "oix_checkin", "oix_checkin_interval",
			"oix_checkin_multiple", "oix_params", "oix_default_params", "oix_show_info_page"}) do
			remove("config", option, account[option])
		end
		uci:foreach("openclash", "config_subscribe", function(s)
			if s.address == OIX_MANAGED_ADDRESS then remove(s[".name"], "address", s.address) end
		end)
		if failed or not oix_commit_account(true) then
			for _, entry in ipairs(removed) do uci:set("openclash", entry[1], entry[2], entry[3]) end
			return "storage"
		end
		if account.oix_team_member_id then fs.oix_stop_managed() end
		if cancel_login and fs.access(OIX_GOOGLE_FLOW) and not fs.unlink(OIX_GOOGLE_FLOW) then return "storage" end
		fs.unlink("/tmp/oix_checkin")
		fs.unlink("/tmp/oix_info")
		return true
	end)
	if outcome == true then return true end
	return false, outcome or "storage"
end

-- mirrors the panel, which only returns codes to local addresses; checking here gives a readable error
local function oix_local_origin(origin)
	local host, port = tostring(origin or ""):match("^https?://(%[[%x:]+%])(.*)$")
	if not host then host, port = tostring(origin or ""):match("^https?://([%l%d%.%-]+)(.*)$") end
	if not host or (port ~= "" and not port:match("^:%d+$")) then return false end
	if host:sub(1, 1) == "[" then
		return host == "[::1]" or host:match("^%[f[cd]%x%x:") ~= nil or host:match("^%[fe[89ab]%x:") ~= nil
	end
	local a, b = host:match("^(%d+)%.(%d+)%.%d+%.%d+$")
	if a then
		a, b = tonumber(a), tonumber(b)
		return a == 10 or a == 127 or (a == 100 and b >= 64 and b <= 127)
			or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168)
	end
	if not host:match("^%l[%l%d%-]*$") and not host:match("^[%l%d%-%.]+%.%l[%l%d%-]*$") or host:find("..", 1, true) then
		return false
	end
	if not host:find(".", 1, true) then return true end
	for _, suffix in ipairs({".lan", ".local", ".localhost", ".internal", ".home.arpa"}) do
		if host:sub(-#suffix) == suffix then return true end
	end
	return false
end

local function oix_google_token(code, verifier)
	local reply = fs.oix_cli("google", {code = code, code_verifier = verifier})
	if not reply then
		return nil, OIX_CORE_MISSING
	end
	if reply.error then
		return nil, oix_cli_error(reply, "Google sign-in expired or could not be verified, please try again")
	end
	if not oix_valid_token(reply.token) then
		return nil, "Google sign-in expired or could not be verified, please try again"
	end
	return reply.token, nil, type(reply.account) == "table" and reply.account.suggest_node_filter == true
end

local function oix_core_get(path, timeout)
	local cmd = string.format("curl -s -m %d --noproxy '*' -w '\\n%%{http_code}'", timeout or 5)
	local secret = dase()
	if secret and secret ~= "" then
		cmd = cmd .. " -H " .. oix_quote("Authorization: Bearer " .. secret)
	end
	cmd = cmd .. " " .. oix_quote("http://127.0.0.1:" .. cn_port() .. path)
	local out = SYS.exec(cmd)
	if not out then return nil end
	local response, status = out:match("^(.*)\n(%d%d%d)%s*$")
	return response, tonumber(status)
end

-- A slow start is not a failure: geodata and big rule sets keep the core loading well past the
-- fifteen seconds the old loop allowed. Wait while the unit or a start job is still alive, tick
-- the elapsed time into the stream (the caller shows it on the button), and answer "did not
-- start" only once nothing runs any more or the deadline passes.
local OIX_WAIT_LOADED = 120

local function oix_core_starting()
	return is_running() or start_log_op_running()
end

local function oix_wait_core_start()
	local started = os.time()
	local reported = -1
	while os.time() - started < OIX_WAIT_LOADED do
		local _, status = oix_core_get("/version", 2)
		if status == 200 then return true end
		if not oix_core_starting() then return false end
		local elapsed = os.time() - started
		if elapsed - reported >= 2 then
			reported = elapsed
			oix_progress("loading", string.format(luci.i18n.translate("Starting the oixCloud core (%d s)"), elapsed))
		end
		nixio.nanosleep(1, 0)
	end
	return false
end

-- A sign-in that already succeeded must not turn into "login failed" because the core is
-- still loading: the caller passes nil, nil, "wait" for both the start timeout and the
-- node-load timeout so the page can show the signed-in view with a please-wait hint.
local function oix_wait_loaded()
	oix_progress("loading", string.format(luci.i18n.translate("Starting the oixCloud core (%d s)"), 0))
	if not oix_wait_core_start() then return nil, nil, "wait" end
	oix_progress("loading", "Loading managed nodes...")
	local body, status
	local deadline = os.time() + OIX_WAIT_LOADED
	repeat
		body, status = oix_core_get("/providers/proxies/oixCloud", 5)
		if status == 200 then break end
		if not oix_core_starting() then break end
		nixio.nanosleep(2, 0)
	until os.time() >= deadline
	if status ~= 200 then return nil, nil, "wait" end
	local ok, provider = pcall(json.parse, body or "")
	if not ok or type(provider) ~= "table" or type(provider.proxies) ~= "table" or #provider.proxies == 0 then
		return nil, "No managed nodes were loaded"
	end
	local names, candidates, selected_node = {}, {}, nil
	for _, proxy in ipairs(provider.proxies) do
		if type(proxy) == "table" and type(proxy.name) == "string" then names[proxy.name] = true end
	end
	local groups_body, groups_status = oix_core_get("/proxies", 5)
	local referenced = false
	if groups_status == 200 then
		local parsed, groups = pcall(json.parse, groups_body or "")
		if parsed and type(groups) == "table" and type(groups.proxies) == "table" then
			for name, group in pairs(groups.proxies) do
				if name ~= "GLOBAL" and type(group) == "table" and type(group.all) == "table" then
					for _, member in ipairs(group.all) do
						if names[member] then referenced = true; break end
					end
					if referenced then break end
				end
			end
			-- Check the selected main route's node first when it resolves to this provider.
			local selected, seen = "Proxy", {}
			while type(selected) == "string" and not seen[selected] do
				seen[selected] = true
				if names[selected] then selected_node = selected; candidates[#candidates + 1] = selected; break end
				local group = groups.proxies[selected]
				selected = type(group) == "table" and group.now or nil
			end
		end
	end
	if not referenced then return nil, "Managed nodes are not referenced by any proxy group" end
	if selected_node then names[selected_node] = nil end
	for _, proxy in ipairs(provider.proxies) do
		if type(proxy) == "table" and names[proxy.name] then
			candidates[#candidates + 1] = proxy.name
			names[proxy.name] = nil
			if #candidates == 3 then break end
		end
	end
	oix_progress("checking_connection", "Checking node connectivity...")
	for _, name in ipairs(candidates) do
		local path = "/providers/proxies/oixCloud/" .. HTTP.urlencode(name)
			.. "/healthcheck?timeout=3000&url=" .. HTTP.urlencode("http://cp.cloudflare.com/generate_204") .. "&expected=204"
		local result, code = oix_core_get(path, 4)
		local parsed, delay = pcall(json.parse, result or "")
		if code == 200 and parsed and type(delay) == "table" and type(delay.delay) == "number" and delay.delay > 0 then
			if selected_node and name ~= selected_node then
				return true, "Configuration is active and another node is reachable; the selected node did not pass the connectivity check"
			end
			return true
		end
	end
	return true, "Configuration is active, but node connectivity checks did not pass; check network diagnostics or select another node"
end

local function oix_same_plan(token, seat)
	uci:load("openclash")
	return uci:get("openclash", "config", "oix_token") == token
		and (uci:get("openclash", "config", "oix_team_member_id") or "") == seat
end

-- Some firmwares lack timeout and LuCI workers may mask SIGTERM. Wait for
-- the core directly so an early signal cannot be mistaken for our deadline.
local function oix_test_config(path, token, seat, age_secret)
	local pid = nixio.fork()
	if not pid or pid < 0 then return false end
	if pid == 0 then
		local null = nixio.open("/dev/null", "w")
		if not null or not nixio.dup(null, nixio.stdout) or not nixio.dup(null, nixio.stderr) then
			os.exit(1)
		end
		null:close()
		if nixio.setenv("OIX_TOKEN", token) and nixio.setenv("OIX_TEAM_MEMBER_ID", seat)
			and nixio.setenv("OIX_CLIENT", "openclash") then
			nixio.exec(meta_core_path, "-t", "-d", "/etc/openclash", "-f", path, "-age-secret-key", age_secret)
		end
		os.exit(1)
	end

	-- waitpid returns false while running, nil on error. Check again before
	-- sending SIGKILL, and reap even if the core exited at the deadline.
	local child, reason, status = nixio.waitpid(pid, "nohang")
	local remaining_ms, interval_ms = 30000, 100
	while child == false and remaining_ms > 0 do
		local slept, sec, nsec = nixio.nanosleep(0, interval_ms * 1000000)
		while slept == false do
			slept, sec, nsec = nixio.nanosleep(sec, nsec)
		end
		if not slept then break end
		remaining_ms = remaining_ms - interval_ms
		child, reason, status = nixio.waitpid(pid, "nohang")
	end
	local timed_out = false
	if child == false then
		local killed = nixio.kill(pid, 9)
		child, reason, status = nixio.waitpid(pid)
		timed_out = remaining_ms == 0 and killed and child == pid and reason == "signaled" and status == 9
	end
	return child == pid and reason == "exited" and status == 0, timed_out
end

local function prepare_oix_sub(token, select_profile, seat, previous)
	local switching = seat ~= previous
	if not oix_same_plan(token, previous) then
		return {error = "Sign-in changed; please retry the subscription update", code = "session_changed"}
	end
	oix_progress("downloading_config", "Downloading config...")
	local temporary = SYS.exec("mktemp /etc/openclash/config/.oixCloud.XXXXXX 2>/dev/null")
	temporary = temporary and temporary:match("^(/etc/openclash/config/%.oixCloud%.[%w]+)%s*$")
	if not temporary then return nil end
	local function fail(message, code)
		fs.unlink(temporary)
		return {error = message, code = code}
	end
	local reply = fs.oix_cli("managed-config", {token = token, output = temporary, team_member_id = seat})
	if not reply then
		return fail(OIX_CORE_MISSING)
	elseif reply.code == "timeout" then
		return fail("Subscription download timed out; existing configuration was kept")
	elseif reply.code == "invalid_config" then
		return fail("Subscription is not a valid Clash configuration; existing configuration was kept")
	elseif reply.error then
		return fail(oix_cli_error(reply, "Subscription update failed; existing configuration was kept"), reply.code)
	end
	local validation_result = SYS.exec("ruby -ryaml -rYAML -I /usr/share/openclash -E UTF-8 -e 'puts YAML.subscription_status(ARGV[0], ARGV.drop(1))' " .. oix_quote(temporary) .. " oixCloud 'oixCloud - smart' 2>/dev/null; printf ':%s' \"$?\"")
	local validation, validation_code = (validation_result or ""):match("^%s*([%u_]+)%s*:(%d+)$")
	if validation_code ~= "0" then validation = nil end
	if validation == "EMPTY" then
		return fail("Subscription response is empty; existing configuration was kept")
	elseif validation == "INVALID" then
		return fail("Subscription is not a valid Clash configuration; existing configuration was kept")
	elseif validation == "NO_PROXIES" then
		return fail("Subscription has no proxies or proxy providers; existing configuration was kept")
	elseif validation ~= "OK" then
		return fail("Subscription validation could not run; check Ruby dependencies. Existing configuration was kept")
	end
	-- A missing geodata file makes the test download it first and fail on cold boot.
	if fs.access("/etc/openclash/Country.mmdb") then
		local age_secret = SYS.exec("(. /usr/share/openclash/uci.sh; uci_get_age_secret_keys oixCloud; uci_get_age_secret_keys 'oixCloud - smart') 2>/dev/null") or ""
		local passed, timed_out = oix_test_config(temporary, token, seat, age_secret)
		if timed_out then
			fs.append_log(string.format("%s [Warning] oixCloud config test timed out, activating the downloaded configuration", os.date("%Y-%m-%d %H:%M:%S")))
		elseif not passed then
			return fail("Subscription failed core validation; existing configuration was kept")
		end
	end
	if not oix_same_plan(token, previous) then
		return fail("Sign-in changed; please retry the subscription update", "session_changed")
	end
	local config_file = "/etc/openclash/config/oixCloud.yaml"
	local legacy_file = "/etc/openclash/config/oixCloud - smart.yaml"
	if not fs.rename(temporary, config_file) then
		return fail("Unable to save subscription; existing configuration was kept")
	end
	fs.chmod(config_file, "rw-r--r--")
	local storage_warning = "Configuration was saved, but settings could not be saved; check router storage and try again"
	if not fs.migrate_config(uci, legacy_file, config_file, select_profile)
		or (select_profile and not uci:set("openclash", "config", "enable", "1")) then
		return {warning = storage_warning}
	end
	local sid, duplicates = nil, {}
	local _, read_error = uci:foreach("openclash", "config_subscribe", function(s)
		if s.name == "oixCloud" then
			if not sid then sid = s['.name'] else duplicates[#duplicates + 1] = s['.name'] end
		end
	end)
	if read_error then return {warning = storage_warning} end
	sid = sid or uci:add("openclash", "config_subscribe")
	if not sid or not uci:set("openclash", sid, "name", "oixCloud")
		or not uci:set("openclash", sid, "address", OIX_MANAGED_ADDRESS) then
		return {warning = storage_warning}
	end
	for _, duplicate in ipairs(duplicates) do
		if not uci:delete("openclash", duplicate) then return {warning = storage_warning} end
	end
	if switching then
		if seat == "" then
			if not uci:delete("openclash", "config", "oix_team_member_id") then return {warning = storage_warning} end
		elseif not uci:set("openclash", "config", "oix_team_member_id", seat) then
			return {warning = storage_warning}
		end
	end
	if not oix_commit_account(switching) then
		if switching then uci:revert("openclash", "config", "oix_team_member_id") end
		return {warning = storage_warning}
	end
	if switching then fs.unlink("/tmp/oix_info") end
	fs.unlink(legacy_file)
	fs.rename_config_history(legacy_file, config_file)
	if not select_profile then
		if uci:get("openclash", "config", "config_path") ~= config_file
			or uci:get("openclash", "config", "enable") ~= "1" or not is_running() then
			return {warning = "Subscription was saved; the active configuration was kept"}
		end
	end
	return {activate = true}
end

local function fetch_oix_sub(token, select_profile, requested)
	if not oix_valid_token(token) then return nil, "invalid token" end
	local previous = fs.uci_get_config("config", "oix_team_member_id") or ""
	local seat = requested or previous
	-- The signed request itself changes this device's DNS grant. Serialize it
	-- with login, subscription updates and plan selection, not just the rename.
	local saved = oix_with_google_flow(function()
		local result = prepare_oix_sub(token, select_profile, seat, previous)
		if result and result.code ~= "session_changed" then
			if result.code == "team_unavailable" then
				fs.unlink("/tmp/oix_info")
				if seat == previous then fs.oix_stop_managed() end
			elseif seat ~= previous and not result.activate and seat ~= "" then
				-- A verified answer may already have changed the DNS grant.
				fs.oix_stop_managed()
			end
		end
		return result
	end)
	if not saved then return nil, "Unable to save subscription; existing configuration was kept" end
	if saved.error then return nil, saved.error, saved.code end
	if not saved.activate then return true, saved.warning end
	-- The commit above writes the cursor's whole view of the config, so an enable=0 read before
	-- another page toggled it lands in the file and the restart below answers "now disabled".
	uci:load("openclash")
	if uci:get("openclash", "config", "enable") ~= "1" then
		uci:set("openclash", "config", "enable", "1")
		if not uci:commit("openclash") then return true, "Configuration was saved, but OpenClash could not start" end
	end
	oix_progress("restarting", "Restarting...")
	if SYS.call("/etc/init.d/openclash restart >/dev/null 2>&1") ~= 0 then
		return true, "Configuration was saved, but OpenClash could not start"
	end
	local loaded, warning, waiting = oix_wait_loaded()
	if not loaded then
		if waiting then
			return true, "Signed in; the oixCloud core is still starting, please wait", "waiting"
		end
		return true, string.format(luci.i18n.translate("Configuration was saved, but activation failed: %s"), luci.i18n.translate(warning))
	end
	return true, warning
end

function oix_login()
	HTTP.prepare_content("text/plain; charset=utf-8")
	HTTP.header("Cache-Control", "no-store")
	local token, err
	local suggest_node_filter = false
	local google_code = HTTP.formvalue("google_code")
	local input_token = HTTP.formvalue("token")
	local email = HTTP.formvalue("email")
	local passwd = HTTP.formvalue("passwd")
	local refresh = HTTP.formvalue("refresh") == "1"
	local attempt
	if not refresh then
		if (not google_code or google_code == "") and (not input_token or input_token == "")
			and (not email or email == "" or not passwd or passwd == "") then
			stream_line('{"stage":"error","result":' .. json.stringify(luci.i18n.translate("email or passwd is wrong")) .. '}')
			return
		end
		attempt = oix_begin_login(google_code, HTTP.formvalue("google_state"))
		if not attempt or attempt.error then
			local message = attempt and attempt.error or "Unable to save sign-in; check router storage and try again"
			stream_line(json.stringify({stage = "error", result = luci.i18n.translate(message)}))
			return
		end
	end
	local ready, core_err = oix_ensure_core(true)
	if not ready then
		stream_line('{"stage":"error","result":' .. json.stringify(luci.i18n.translate(core_err)) .. '}')
		return
	end
	if refresh then
		token = fs.uci_get_config("config", "oix_token")
		if not oix_valid_token(token) then
			stream_line(json.stringify({stage = "error", code = "auth", result = luci.i18n.translate("Sign-in token is invalid or expired, please sign in again")}))
			return
		end
	elseif google_code and google_code ~= "" then
		stream_line('{"stage":"logging_in","text":"' .. luci.i18n.translate("Logging in...") .. '"}')
		token, err, suggest_node_filter = oix_google_token(google_code, attempt.verifier)
		if not token then
			stream_line('{"stage":"error","result":' .. json.stringify(luci.i18n.translate(err)) .. '}')
			return
		end
	elseif input_token and input_token ~= "" then
		stream_line('{"stage":"logging_in","text":"' .. luci.i18n.translate("Logging in...") .. '"}')
		token, err = oix_account_token(input_token)
		if not token then
			stream_line('{"stage":"error","result":' .. json.stringify(luci.i18n.translate(err)) .. '}')
			return
		end
	else
		stream_line('{"stage":"logging_in","text":"' .. luci.i18n.translate("Logging in...") .. '"}')
		local reply = fs.oix_cli("login", {email = email, password = passwd})
		if not reply or reply.error or not oix_valid_token(reply.token) then
			local message = oix_cli_error(reply, "login failed")
			stream_line('{"stage":"error","result":' .. json.stringify(luci.i18n.translate(message)) .. '}')
			return
		end
		token = reply.token
		suggest_node_filter = type(reply.account) == "table" and reply.account.suggest_node_filter == true
	end
	-- Authentication succeeds independently of downloading or activating a profile.
	if not refresh then
		local saved = oix_with_google_flow(function()
			if not oix_owns_login(attempt) then return "session_changed" end
			if not uci:set("openclash", "config", "oix_token", token) then return "storage" end
			local seat = uci:get("openclash", "config", "oix_team_member_id")
			local changed = attempt.previous ~= token
			if (changed and seat and not uci:delete("openclash", "config", "oix_team_member_id"))
				or not oix_commit_account(changed) then
				if changed and seat then uci:set("openclash", "config", "oix_team_member_id", seat) end
				if attempt.previous then
					uci:set("openclash", "config", "oix_token", attempt.previous)
				else
					uci:delete("openclash", "config", "oix_token")
				end
				return "storage"
			end
			if changed and seat then fs.oix_stop_managed() end
			fs.unlink(OIX_GOOGLE_FLOW)
			fs.unlink("/tmp/oix_info")
			fs.unlink("/tmp/oix_checkin")
			return true
		end)
		if saved ~= true then
			local message = saved == "session_changed" and "Sign-in changed; please retry the subscription update"
				or "Unable to save sign-in; check router storage and try again"
			stream_line(json.stringify({stage = "error", code = saved or "storage", result = luci.i18n.translate(message)}))
			return
		end
	end
	local requested = refresh and HTTP.formvalue("connection_plan") or nil
	if requested == "personal" then
		requested = ""
	elseif requested and (type(requested) ~= "string" or not requested:match("^[1-9]%d*$") or tonumber(requested) > 2147483647) then
		stream_line(json.stringify({stage = "error", result = luci.i18n.translate("Invalid connection plan")}))
		return
	end
	local ok, warning, code = fetch_oix_sub(token, not refresh or requested ~= nil, requested)
	uci:load("openclash")
	if uci:get("openclash", "config", "oix_token") ~= token then
		code = "session_changed"
	end
	if code == "auth" then
		local cleared, why = oix_clear_account(token)
		if not cleared then code = why end
	end
	if code == "session_changed" then warning = "Sign-in changed; please retry the subscription update" end
	if code == "storage" then warning = "Save failed" end
	if code == "auth" or code == "session_changed" or code == "storage" then
		stream_line(json.stringify({stage = "error", code = code, result = luci.i18n.translate(warning)}))
		return
	end
	if not ok then
		warning = string.format(luci.i18n.translate("Signed in, but subscription update failed: %s"), luci.i18n.translate(warning))
	elseif warning then
		warning = luci.i18n.translate(warning)
	end
	stream_line(json.stringify({stage = "done", result = 200, suggest_node_filter = suggest_node_filter, waiting = code == "waiting" or nil, warning = warning}))
end

function oix_google_begin()
	HTTP.prepare_content("application/json")
	HTTP.header("Cache-Control", "no-store")
	local origin = HTTP.formvalue("origin")
	if not oix_local_origin(origin) then
		HTTP.write_json({error = luci.i18n.translate("Google sign-in is only available when OpenClash is opened from a local network address")})
		return
	end
	local state, verifier, challenge = oix_google_pkce()
	local attempt = state and oix_begin_login()
	if not attempt or not oix_with_google_flow(function()
		return oix_owns_login(attempt) and oix_write_private(OIX_GOOGLE_FLOW, {state = state, verifier = verifier, expires = os.time() + 600})
	end) then
		HTTP.write_json({error = luci.i18n.translate("Unable to start Google sign-in")})
		return
	end
	HTTP.write_json({state = state, url = string.format(
		"https://oixcloud.com/auth/client/google?client_id=openclash&code_challenge=%s&code_challenge_method=S256&redirect_uri=%s&state=%s",
		challenge, HTTP.urlencode(origin .. "/luci-static/resources/openclash/oix_google_callback.html"), state)})
end

-- website pages the plugin links to; the core knows their addresses
function oix_web_link()
	HTTP.prepare_content("application/json")
	HTTP.header("Cache-Control", "no-store")
	local ready, core_err = oix_ensure_core()
	if not ready then
		HTTP.write_json({error = luci.i18n.translate(core_err)})
		return
	end
	local reply = fs.oix_cli("web-link", {page = HTTP.formvalue("page")})
	if reply and type(reply.url) == "string" and reply.url:match("^https://") then
		HTTP.write_json({url = reply.url})
	else
		HTTP.write_json({error = luci.i18n.translate(oix_cli_error(reply, "Unable to open the page"))})
	end
end

function oix_logout()
	local warning
	local token = fs.uci_get_config("config", "oix_token")
	if oix_valid_token(token) then
		local ready, core_err = oix_ensure_core()
		if ready then
			fs.oix_cli("logout", {token = token})
		else
			warning = luci.i18n.translate(core_err)
		end
	end
	local cleared, why = oix_clear_account(token, true)
	HTTP.prepare_content("application/json")
	if not cleared then
		HTTP.write_json({code = why, result = luci.i18n.translate("oixCloud Logout Failed")})
		return
	end
	HTTP.write_json({result = 200, warning = warning})
end

local function oix_team_label(team)
	local function name(value)
		if type(value) ~= "string" then return "" end
		return (value:gsub("%c", ""):gsub("^%s+", ""):gsub("%s+$", ""))
	end
	local title, note = name(team.team_name), name(team.name)
	local parts = {}
	if title ~= "" then parts[#parts + 1] = title end
	if note ~= "" and note ~= title then parts[#parts + 1] = note end
	parts[#parts + 1] = "#" .. tostring(team.team_member_id)
	local reason = team.status_reason
	local tr = luci.i18n.translate
	if team.status == "active" then
		if reason == "depleted" then parts[#parts + 1] = tr("Shared data exhausted") end
	elseif reason == "outside" then
		parts[#parts + 1] = tr("Seat limit exceeded")
	elseif reason == "expired" then
		parts[#parts + 1] = tr("Team plan ended")
	elseif reason == "no_lines" then
		parts[#parts + 1] = tr("No available routes")
	else
		parts[#parts + 1] = team.status == "paused" and tr("Paused") or tr("Unavailable")
	end
	return table.concat(parts, " · ")
end

-- Both the overview and the account page consume this view. The disk cache
-- stays in the original account format, never the selected team's view.
local function oix_plan_view(data, seat)
	data.selected_team_member_id = seat
	local selected
	if type(data.teams) == "table" then
		for _, team in ipairs(data.teams) do
			if type(team) == "table" then
				team.display_label = oix_team_label(team)
				if seat ~= "" and tostring(team.team_member_id) == seat and not selected then
					data.selected_team_label = team.display_label
					if team.status == "active" then selected = team end
				end
			end
		end
	end
	if data.team_token == true then
		data.today_used = type(data.member_usage) == "table" and data.member_usage.today_used or nil
		return
	end
	if seat == "" then return end
	local pool = selected and selected.pool or {}
	local usage = selected and selected.member_usage or {}
	data.plan = selected and selected.plan or luci.i18n.translate("Unavailable")
	data.plan_time = selected and selected.plan_time or nil
	data.plan_rank = 0
	data.traffic, data.used, data.unused = pool.traffic, pool.used, pool.unused
	data.today_used = usage.today_used
	return selected ~= nil
end

local function oix_usage_day(seconds)
	return math.floor((seconds + 28800) / 86400)
end

function oix_info()
	local result, code, message = "error", nil, nil
	local path = "/tmp/oix_info"
	local token, seat, info, cached_at
	local fresh = false
	local loaded = oix_with_google_flow(function()
		uci:load("openclash")
		token = uci:get("openclash", "config", "oix_token")
		seat = uci:get("openclash", "config", "oix_team_member_id") or ""
		if oix_valid_token(token) then
			local cached = fs.readfile(path)
			info = cached and json.parse(cached)
			cached_at = info and tonumber(info.usage_updated) or 0
		end
		return true
	end)
	if not loaded then
		code = "storage"
	elseif oix_valid_token(token) then
		local requested = os.time()
		local day = oix_usage_day(requested)
		if not info or info.usage_day ~= day or requested < cached_at or cached_at <= 0 or requested - cached_at >= 900 then
			local reply = oix_ensure_core(false, true) and fs.oix_cli("info", {token = token})
			if reply and reply.code == "auth" then
				if oix_clear_account(token) then code, message = "auth", reply.error end
				info = nil
			elseif not oix_with_google_flow(function()
				if not oix_same_plan(token, seat) then return false end
				if reply and reply.code == "team_unavailable" then
					fs.unlink(path)
					info, code, message = nil, reply.code, reply.error
					return true
				end
				if reply and reply.information then
					fresh = true
					info = {ret = 200, data = reply.information, usage_day = day, usage_updated = requested}
				elseif reply and reply.code == "rejected" then
					info = {msg = reply.error, usage_day = day, usage_updated = requested}
				else
					return true
				end
				oix_write_private(path, info)
				return true
			end) then
				info = nil
			end
		end
		if info and info.ret == 200 and info.data then
			result = info.data
			local active = oix_plan_view(result, seat)
			result.usage_day = info.usage_day
			local now = os.time()
			local updated = tonumber(info.usage_updated) or 0
			result.usage_updated = updated
			result.usage_now = now
			if info.usage_day ~= oix_usage_day(now) or updated <= 0 or now < updated or now - updated >= 900 then
				local function clear_usage(t)
					if type(t) ~= "table" then return end
					t.today_used, t.used, t.unused, t.member_used, t.month_used = nil, nil, nil, nil, nil
					t.member_usage = nil
					if type(t.pool) == "table" then t.pool.used, t.pool.unused = nil, nil end
				end
				clear_usage(result)
				if type(result.teams) == "table" then
					for _, team in ipairs(result.teams) do clear_usage(team) end
				end
			end
			if fresh and active == false and type(result.teams) == "table" and is_running() then
				oix_with_google_flow(function()
					if oix_same_plan(token, seat) then
						fs.oix_stop_managed()
					end
				end)
			end
			if seat ~= "" or (type(result.teams) == "table" and #result.teams > 0) then
				result.team_supported = oix_team_supported()
			end
		end
	else
		code = "auth"
		message = "Sign-in token is invalid or expired, please sign in again"
	end
	HTTP.prepare_content("application/json")
	HTTP.header("Cache-Control", "no-store")
	HTTP.write_json({result = result, code = code, error = message and luci.i18n.translate(message) or nil})
end

function oix_checkin()
	local info, result, code
	local path = "/tmp/oix_checkin"
	local token = fs.uci_get_config("config", "oix_token")
	local multiple = fs.uci_get_config("config", "oix_checkin_multiple") or 1
	if oix_valid_token(token) then
		local ready, core_err = oix_ensure_core(false, true)
		local reply = ready and fs.oix_cli("checkin", {token = token, multiple = math.floor(tonumber(multiple) or 1)})
		uci:load("openclash")
		if uci:get("openclash", "config", "oix_token") ~= token then
			info = "error"
		elseif reply and reply.code == "auth" then
			if oix_clear_account(token) then code = "auth" end
			info = {msg = reply.error}
		elseif not ready then
			info = {msg = luci.i18n.translate(core_err)}
			fs.append_log(os.date("%Y-%m-%d %H:%M:%S") .. " [Info] oixCloud Checkin Failed")
		elseif reply and not reply.error and reply.checkin then
			info = {ret = 200, data = {checkin = reply.checkin}}
			fs.unlink("/tmp/oix_info")
			fs.writefile(path, "1")
			fs.append_log(os.date("%Y-%m-%d %H:%M:%S") .. " [Info] oixCloud Checkin Successful")
		elseif reply then
			info = {msg = oix_cli_error(reply, "oixCloud check-in failed, please try again later")}
			fs.append_log(os.date("%Y-%m-%d %H:%M:%S") .. " [Info] oixCloud Checkin Failed")
		else
			fs.append_log(os.date("%Y-%m-%d %H:%M:%S") .. " [Info] oixCloud Checkin Failed! Please Check And Try Again...")
		end
		result = info
	else
		result = "error"
	end
	HTTP.prepare_content("application/json")
	HTTP.write_json({result = result, code = code})
end

-- client access control: device list, per-client stats, access list hot updates, DNS hijack switch

local CLIENTS_META_PATH = "/etc/openclash/history/clients.json"
local CLIENTS_CACHE_PATH = "/tmp/openclash_clients.json"
local CLIENTS_PROBE_TTL = 45
local CLIENTS_PROBE_MAX = 16
local CLIENTS_ICONS = {
	phone = true, tablet = true, laptop = true, desktop = true, tv = true,
	game = true, speaker = true, nas = true, camera = true, iot = true,
	printer = true, router = true, unknown = true
}

local function clients_icon_ok(icon)
	return CLIENTS_ICONS[icon] == true or icon:match("^brand_[a-z0-9_]+$") ~= nil
end

-- cut on a UTF-8 character boundary, #value alone would split a multibyte name
local function clients_utf8_cut(value, limit)
	local count, pos = 0, 1
	while pos <= #value do
		local byte = value:byte(pos)
		local size = byte < 0x80 and 1 or (byte < 0xE0 and 2 or (byte < 0xF0 and 3 or 4))
		count = count + 1
		if count > limit then
			return value:sub(1, pos - 1)
		end
		pos = pos + size
	end
	return value
end

local function clients_json(t)
	HTTP.prepare_content("application/json")
	HTTP.write_json(t)
end

-- one runtime cache for the whole feature: local nets, neighbour probes and ip to MAC history
local function clients_cache_read()
	local data = fs.readfile(CLIENTS_CACHE_PATH)
	if data then
		local ok, parsed = pcall(json.parse, data)
		if ok and type(parsed) == "table" then return parsed end
	end
	return {}
end

local function clients_cache_write(cache)
	fs.writefile(CLIENTS_CACHE_PATH, json.stringify(cache))
end

local function ip4_to_int(ip)
	local a, b, c, d = (ip or ""):match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
	if not a then return nil end
	a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
	if a > 255 or b > 255 or c > 255 or d > 255 then return nil end
	return a * 16777216 + b * 65536 + c * 256 + d
end

-- own addresses, subnets and interface MACs; cached since they only change on reconfiguration
local function clients_local_nets(cache)
	cache = cache or clients_cache_read()
	local lan = cache.lan
	local now = os.time()
	if type(lan) == "table" and type(lan.nets) == "table" and type(lan.own) == "table"
		and type(lan.own_macs) == "table" and (now - (tonumber(lan.ts) or 0)) < 60 then
		return lan.nets, lan.own, lan.own_macs
	end
	local nets, own, own_macs = {}, {}, {}
	-- family filtering drops the link/ether lines, so ask for every family here
	local out = SYS.exec("ip addr show 2>/dev/null")
	local iface_mac
	for line in (out or ""):gmatch("[^\n]+") do
		local mac = line:match("^%s*link/ether%s+(%x%x:%x%x:%x%x:%x%x:%x%x:%x%x)")
		if mac then iface_mac = mac:lower() end
		local ip, len = line:match("^%s*inet%s+([%d%.]+)/(%d+)")
		if ip then
			own[ip] = true
			if iface_mac then own_macs[iface_mac] = true end
			local n = ip4_to_int(ip)
			len = tonumber(len)
			if n and len and len >= 8 and len <= 32 then
				local space = 2 ^ (32 - len)
				nets[#nets + 1] = { space = space, net = n - (n % space), octets = math.floor(len / 8) }
			end
		end
	end
	cache.lan = { ts = now, nets = nets, own = own, own_macs = own_macs }
	clients_cache_write(cache)
	return nets, own, own_macs
end

local function clients_is_lan_ip(ip, nets, own)
	if own[ip] then return false end
	local n = ip4_to_int(ip)
	if not n then return false end
	for _, net in ipairs(nets) do
		if n - (n % net.space) == net.net then
			return true
		end
	end
	return false
end

-- one IPv6 per MAC: global beats unique-local; link-local entries carry no extra info
local function clients_v6_rank(addr)
	if addr:find("^f[cd]") then return 2 end
	return 3
end

-- conntrack prints IPv6 fully expanded (240e:03b6:...), the kernel neigh table compresses it,
-- so both sides are folded into one canonical form before matching
local function clients_v6_canon(addr)
	addr = addr:gsub("%%[%w%.]+$", "")
	local hex = {}
	local left, right = addr:match("^(.-)::(.*)$")
	if left then
		for g in (left .. (left ~= "" and ":" or "")):gmatch("[^:]+") do hex[#hex + 1] = g end
		local right_hex = {}
		for g in right:gmatch("[^:]+") do right_hex[#right_hex + 1] = g end
		for _ = 1, 8 - #hex - #right_hex do hex[#hex + 1] = "0" end
		for i = 1, #right_hex do hex[#hex + 1] = right_hex[i] end
	else
		for g in addr:gmatch("[^:]+") do hex[#hex + 1] = g end
	end
	local out = {}
	for i = 1, 8 do
		out[i] = string.format("%04x", tonumber(hex[i] or "0", 16) or 0)
	end
	return table.concat(out, ":")
end

-- one neigh dump drives both families: one IPv6 address per MAC (global beats ULA) + IPv4 states/MACs
local function clients_neighbors(own_macs)
	local map, v4_state, v4_mac, v4_dev = {}, {}, {}, {}
	local out = SYS.exec("ip neigh show 2>/dev/null")
	for line in (out or ""):gmatch("[^\n]+") do
		local addr, dev = line:match("^([%x:%.]+)%s+dev%s+(%S+)")
		if addr then
			local mac = line:match("lladdr%s+(%x%x:%x%x:%x%x:%x%x:%x%x:%x%x)")
			if addr:find(":", 1, true) then
				if mac and not addr:find("^fe80:") then
					mac = mac:lower()
					if not own_macs[mac] then
						local prev = map[mac]
						if not prev or clients_v6_rank(addr) > clients_v6_rank(prev) then
							map[mac] = addr
						end
					end
				end
			else
				v4_state[addr] = line:match("([A-Z]+)%s*$") or ""
				v4_dev[addr] = dev
				if mac then v4_mac[addr] = mac:lower() end
			end
		end
	end
	return map, v4_state, v4_mac, v4_dev
end

-- clients_wireless_online returns associated wireless client MACs as an online lookup.
local function clients_wireless_online()
	local online = {}
	local out = SYS.exec("sh /usr/share/openclash/openclash_client_ac.sh wireless 2>/dev/null")
	for mac in (out or ""):gmatch("[^\n]+") do
		mac = mac:lower()
		if mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then
			online[mac] = true
		end
	end
	return online
end

-- stale neighbours are revalidated by triggering kernel neighbour probes in a small
-- rotating batch; the kernel writes the resulting state back for the next poll
local function clients_probe_trigger(cache, candidates)
	local now = os.time()
	local triggered = type(cache.probe_triggered) == "table" and cache.probe_triggered or {}
	cache.probe_triggered = triggered
	local todo = {}
	for _, item in ipairs(candidates) do
		if item.dev and now - (tonumber(triggered[item.mac]) or 0) >= CLIENTS_PROBE_TTL then
			todo[#todo + 1] = item
		end
	end
	for mac, t in pairs(triggered) do
		if now - (tonumber(t) or 0) > 600 then triggered[mac] = nil end
	end
	if #todo == 0 then return false end
	local cursor = (tonumber(cache.probe_cursor) or 0) % #todo
	local args = {}
	for i = 1, math.min(#todo, CLIENTS_PROBE_MAX) do
		local item = todo[(cursor + i - 1) % #todo + 1]
		triggered[item.mac] = now
		args[#args + 1] = UTIL.shellquote(item.dev) .. " " .. UTIL.shellquote(item.ip) .. " " .. UTIL.shellquote(item.mac)
	end
	cache.probe_cursor = (cursor + #args) % #todo
	SYS.call("sh /usr/share/openclash/openclash_client_ac.sh probe " .. table.concat(args, " ") .. " >/dev/null 2>&1 &")
	return true
end

local function clients_meta_read()
	local data = fs.readfile(CLIENTS_META_PATH)
	if not data then return {} end
	local ok, parsed = pcall(json.parse, data)
	if ok and type(parsed) == "table" then return parsed end
	return {}
end

local function clients_meta_write(meta)
	SYS.call("mkdir -p /etc/openclash/history")
	local tmp = CLIENTS_META_PATH .. ".tmp"
	if fs.writefile(tmp, json.stringify(meta)) then
		os.rename(tmp, CLIENTS_META_PATH)
	end
end

-- device names and addresses come from the LAN's DHCP server: dnsmasq leases, then
-- static host entries, then the addn-hosts files it publishes for the same records
local function clients_device_names()
	local by_mac, by_ip, ip_by_mac = {}, {}, {}
	local data = fs.readfile("/tmp/dhcp.leases")
	if data then
		for line in data:gmatch("[^\n]+") do
			local mac, ip, name = line:match("^%d+ (%S+) (%S+) (%S+)")
			if mac and mac ~= "*" and ip and ip ~= "*" then
				ip_by_mac[mac:lower()] = ip
				if name and name ~= "*" then
					by_mac[mac:lower()] = name
					by_ip[ip] = name
				end
			end
		end
	end
	uci:foreach("dhcp", "host", function(s)
		local name = s.name
		if name == "" then name = nil end
		local ip = s.ip and s.ip:match("^%d+%.%d+%.%d+%.%d+$") and s.ip or nil
		local macs = type(s.mac) == "table" and s.mac or { s.mac }
		for _, mac in ipairs(macs) do
			if mac and mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then
				mac = mac:lower()
				if name then by_mac[mac] = name end
				if ip then ip_by_mac[mac] = ip end
			end
		end
		if name and ip then by_ip[ip] = name end
	end)
	local hosts = SYS.exec("cat /tmp/hosts/* 2>/dev/null")
	for ip, name in (hosts or ""):gmatch("(%d+%.%d+%.%d+%.%d+)%s+([%w%-%._]+)") do
		if not by_ip[ip] then by_ip[ip] = name end
	end
	return by_mac, by_ip, ip_by_mac
end

local function clients_list_values(key)
	local values = uci:get_list("openclash", "config", key) or {}
	local out = {}
	for _, v in ipairs(values) do
		v = UTIL.trim(v)
		if v ~= "" then out[#out + 1] = v end
	end
	return out
end

local function clients_apply_list(key, values)
	if #values == 0 then
		uci:delete("openclash", "config", key)
	else
		uci:set_list("openclash", "config", key, values)
	end
end

local function clients_is_mac_like(v)
	return v:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") ~= nil
end

local function clients_range_cover(values, ip)
	local m = ip4_to_int(ip or "")
	if not m then return false end
	for _, v in ipairs(values) do
		local net, len = v:match("^([%d%.]+)/(%d+)$")
		local n = net and ip4_to_int(net)
		len = tonumber(len)
		if n and len and len >= 8 and len <= 32 then
			local space = 2 ^ (32 - len)
			if m - (m % space) == n - (n % space) then return true end
		end
	end
	return false
end

-- a list entry may be an IPv4 address, an IPv4 range, an IPv6 address or a MAC;
-- IPv6 forms are folded through clients_v6_canon before comparing
local function clients_list_matcher(values)
	local exact, ranges = {}, {}
	for _, v in ipairs(values) do
		local net, len = v:match("^([%d%.]+)/(%d+)$")
		local n = net and ip4_to_int(net)
		len = tonumber(len)
		if n and len and len >= 8 and len <= 32 then
			local space = 2 ^ (32 - len)
			ranges[#ranges + 1] = { space = space, net = n - (n % space) }
		elseif v:find(":", 1, true) and not clients_is_mac_like(v) then
			exact[clients_v6_canon(v)] = true
		else
			exact[v:lower()] = true
		end
	end
	return function(value)
		if not value or value == "" then return false end
		if value:find(":", 1, true) and not clients_is_mac_like(value) then
			return exact[clients_v6_canon(value)] or false
		end
		if exact[value:lower()] then return true end
		local n = ip4_to_int(value)
		if n then
			for _, r in ipairs(ranges) do
				if n - (n % r.space) == r.net then return true end
			end
		end
		return false
	end
end

local function clients_ac_mode()
	return tonumber(fs.uci_get_config("config", "lan_ac_mode") or "0") or 0
end

local function clients_need_fix()
	local en_mode = fs.uci_get_config("config", "en_mode") or ""
	local redirect_dns = tonumber(fs.uci_get_config("config", "enable_redirect_dns") or "0") or 0
	return (en_mode:find("fake%-ip") ~= nil) and redirect_dns == 1
end

function action_clients_ac()
	local cache = clients_cache_read()
	local nets, own, own_macs = clients_local_nets(cache)
	local ip6_by_mac, v4_state, v4_mac, v4_dev = clients_neighbors(own_macs)
	local wireless = clients_wireless_online()
	local ac_mode = clients_ac_mode()
	local meta = clients_meta_read()
	local lease_by_mac, lease_by_ip, lease_ip_by_mac = clients_device_names()

	local black_ips = clients_list_values("lan_ac_black_ips")
	local white_ips = clients_list_values("lan_ac_white_ips")
	local black_mac_list = clients_list_values("lan_ac_black_macs")
	local white_mac_list = clients_list_values("lan_ac_white_macs")
	local black_macs, white_macs = {}, {}
	local match_black = clients_list_matcher(black_ips)
	local match_white = clients_list_matcher(white_ips)
	for _, mac in ipairs(black_mac_list) do black_macs[mac:lower()] = true end
	for _, mac in ipairs(white_mac_list) do white_macs[mac:lower()] = true end

	local devices, by_mac, by_ip = {}, {}, {}
	local function ensure(mac, ip)
		local d
		if mac and by_mac[mac] then d = by_mac[mac]
		elseif ip and by_ip[ip] then d = by_ip[ip]
		else d = { ips = {} }; devices[#devices + 1] = d end
		if mac and not d.mac then d.mac = mac end
		if mac then by_mac[mac] = d end
		if ip and not by_ip[ip] then
			by_ip[ip] = d
			d.ip = d.ip or ip
			local exists = false
			for _, v in ipairs(d.ips) do if v == ip then exists = true end end
			if not exists then d.ips[#d.ips + 1] = ip end
		end
		return d
	end

	local probe = type(cache.probe) == "table" and cache.probe or {}
	cache.probe = probe
	local ip_mac = type(cache.ip_mac) == "table" and cache.ip_mac or {}
	cache.ip_mac = ip_mac
	local now = os.time()
	local candidates = {}
	local probe_pending = false
	for ip, mac in pairs(ip_mac) do
		if now - (tonumber(mac.t) or 0) > 600 then ip_mac[ip] = nil end
	end
	for ip, state in pairs(v4_state) do
		local mac = v4_mac[ip]
		-- a failed address keeps no lladdr, the last seen MAC names the device
		local last = ip_mac[ip]
		if not mac and type(last) == "table" then mac = last.mac end
		if mac and clients_is_lan_ip(ip, nets, own) then
			ip_mac[ip] = { mac = mac, t = now }
			local d = ensure(mac, ip)
			if wireless[mac] then
				d.online = true
				probe[mac] = { t = now, ok = 1 }
			-- DELAY/PROBE are transitional states, resolved by kernel neighbour probes below
			elseif state == "STALE" or state == "DELAY" or state == "PROBE" then
				if state == "PROBE" then probe_pending = true end
				local p = probe[mac]
				-- a known-offline device stays offline until a reply is observed
				if type(p) == "table" and (now - (tonumber(p.t) or 0) < CLIENTS_PROBE_TTL or p.ok == 0) then
					d.online = p.ok == 1
				else
					d.online = true
				end
				candidates[#candidates + 1] = { mac = mac, ip = ip, dev = v4_dev[ip] }
			elseif state == "FAILED" or state == "INCOMPLETE" then
				if state == "INCOMPLETE" then probe_pending = true end
				d.online = false
				probe[mac] = { t = now, ok = 0 }
				candidates[#candidates + 1] = { mac = mac, ip = ip, dev = v4_dev[ip] }
			else
				d.online = true
				probe[mac] = { t = now, ok = 1 }
			end
		end
	end

	for mac in pairs(wireless) do
		if not own_macs[mac] then
			local ip = lease_ip_by_mac[mac]
			if ip and not clients_is_lan_ip(ip, nets, own) then ip = nil end
			local d = ensure(mac, ip)
			d.online = true
			probe[mac] = { t = now, ok = 1 }
		end
	end

	local probing = clients_probe_trigger(cache, candidates) or probe_pending

	-- list entries without a current neighbour stay manageable while offline; a MAC is
	-- paired with its leased or last-seen address so one device keeps one row
	local ip_by_mac = {}
	for mac, ip in pairs(lease_ip_by_mac) do ip_by_mac[mac] = ip end
	for ip, m in pairs(ip_mac) do
		if not ip_by_mac[m.mac] then ip_by_mac[m.mac] = ip end
	end
	local function ensure_list_mac(mac)
		mac = mac:lower()
		if by_mac[mac] then return end
		local ip = ip_by_mac[mac]
		if ip and (by_ip[ip] or not clients_is_lan_ip(ip, nets, own)) then ip = nil end
		ensure(mac, ip)
	end
	for _, mac in ipairs(black_mac_list) do ensure_list_mac(mac) end
	for _, mac in ipairs(white_mac_list) do ensure_list_mac(mac) end
	for _, ip in ipairs(black_ips) do
		if not by_ip[ip] and clients_is_lan_ip(ip, nets, own) then ensure(nil, ip) end
	end
	for _, ip in ipairs(white_ips) do
		if not by_ip[ip] and clients_is_lan_ip(ip, nets, own) then ensure(nil, ip) end
	end

	-- IPv6-only devices still belong to the list
	for mac in pairs(ip6_by_mac) do
		if not by_mac[mac] then
			local d = ensure(mac, nil)
			d.online = true
		end
	end

	local out = {}
	for _, d in ipairs(devices) do
		local mac = d.mac
		local m = mac and meta[mac] or nil
		local ip6 = mac and ip6_by_mac[mac] or nil
		-- set_firewall only loads the list of the active mode, so the direction of
		-- a device is decided by the current mode's list alone
		local in_black = (mac and black_macs[mac]) or match_black(d.ip) or match_black(ip6) or false
		local in_white = (mac and white_macs[mac]) or match_white(d.ip) or match_white(ip6) or false
		local dir
		if ac_mode == 1 then
			dir = in_white and "proxy" or "direct"
		else
			dir = in_black and "direct" or "proxy"
		end
		out[#out + 1] = {
			mac = mac,
			ip = d.ip,
			ip6 = ip6,
			hostname = d.hostname or (mac and lease_by_mac[mac]) or (d.ip and lease_by_ip[d.ip]) or nil,
			name = m and m.name or nil,
			icon = m and m.icon or nil,
			pin = m and m.pin or nil,
			online = d.online or false,
			dir = dir,
			listed = in_black or in_white
		}
	end
	clients_cache_write(cache)

	clients_json({
		ok = true,
		core_running = is_running(),
		en_mode = fs.uci_get_config("config", "en_mode"),
		redirect_dns = tonumber(fs.uci_get_config("config", "enable_redirect_dns") or "0") or 0,
		ac_mode = ac_mode,
		default_dir = ac_mode == 1 and "direct" or "proxy",
		need_fix = clients_need_fix(),
		probing = probing,
		devices = out
	})
end

-- raw conntrack dump for the browser to parse and aggregate
function action_clients_stats()
	local acct = fs.readfile("/proc/sys/net/netfilter/nf_conntrack_acct")
	acct = acct and acct:gsub("%s", "") == "1" or false
	HTTP.prepare_content("text/plain")
	HTTP.header("Cache-Control", "no-store")
	HTTP.header("X-Accel-Buffering", "no")
	if not acct then
		HTTP.write("#acct=0\n")
		return
	end
	HTTP.write("#acct=1\n")

	local t0 = os.clock()
	local file = io.open("/proc/net/nf_conntrack", "r")
	if not file then return end

	-- flows opened by the router itself map to no device; only the original tuple counts,
	-- a proxied flow carries a router address in its reply tuple as well
	local _, own = clients_local_nets()
	local skip = own or {}

	-- written in batches: the table never sits in one Lua string and the browser starts parsing
	-- while the rest is still streaming
	local chunk = {}
	for line in file:lines() do
		local src = line:match("src=(%S+)")
		if not (src and skip[src]) then
			chunk[#chunk + 1] = line
			if #chunk >= 256 then
				HTTP.write(table.concat(chunk, "\n") .. "\n")
				chunk = {}
			end
		end
	end
	file:close()
	if #chunk > 0 then
		HTTP.write(table.concat(chunk, "\n") .. "\n")
	end
	-- the dump cost follows the flow count, so the browser tunes its poll interval by it
	HTTP.write(string.format("#cost=%d\n", math.floor((os.clock() - t0) * 1000)))
end

function action_clients_set()
	if clients_need_fix() then
		return clients_json({ ok = false, need_fix = true })
	end
	-- the lists live in uci, so they can be prepared while the core is stopped
	local running = is_running()

	local action = HTTP.formvalue("action")
	local scope = HTTP.formvalue("scope") or "item"
	if action ~= "proxy" and action ~= "direct" then
		return clients_json({ ok = false, err = "invalid_action" })
	end
	if scope ~= "all" and scope ~= "item" then
		return clients_json({ ok = false, err = "invalid_scope" })
	end

	local ac_mode = clients_ac_mode()
	local color, script_args, flush_color = nil, nil, nil

	if scope == "all" then
		local target_mode = action == "direct" and 1 or 0
		uci:set("openclash", "config", "lan_ac_mode", tostring(target_mode))
		if target_mode == 1 then
			clients_apply_list("lan_ac_white_ips", {})
			clients_apply_list("lan_ac_white_macs", {})
			flush_color = "white"
		else
			clients_apply_list("lan_ac_black_ips", {})
			clients_apply_list("lan_ac_black_macs", {})
			flush_color = "black"
		end
		ac_mode = target_mode
	else
		local ip = UTIL.trim(HTTP.formvalue("ip") or "")
		local mac = UTIL.trim(HTTP.formvalue("mac") or ""):lower()
		if (ip ~= "" and not ip4_to_int(ip)) or (mac ~= "" and not mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$")) then
			return clients_json({ ok = false, err = "invalid_device" })
		end
		if ip == "" and mac == "" then
			return clients_json({ ok = false, err = "invalid_device" })
		end

		-- exceptions always live in the list matching the current default policy
		if ac_mode == 1 then
			color = "white"
		else
			color = "black"
		end
		local list_ips = color == "white" and "lan_ac_white_ips" or "lan_ac_black_ips"
		local list_macs = color == "white" and "lan_ac_white_macs" or "lan_ac_black_macs"
		local other_ips = color == "white" and "lan_ac_black_ips" or "lan_ac_white_ips"
		local other_macs = color == "white" and "lan_ac_black_macs" or "lan_ac_white_macs"

		-- add = make this device an exception of the current default policy
		local add = (ac_mode == 1 and action == "proxy") or (ac_mode == 0 and action == "direct")
		if add then
			local ips = clients_list_values(list_ips)
			if ip ~= "" then
				local dup = false
				for _, v in ipairs(ips) do if v == ip then dup = true end end
				if not dup then ips[#ips + 1] = ip end
			end
			clients_apply_list(list_ips, ips)
			local macs = clients_list_values(list_macs)
			if mac ~= "" then
				local dup = false
				for _, v in ipairs(macs) do if v:lower() == mac then dup = true end end
				if not dup then macs[#macs + 1] = mac end
			end
			clients_apply_list(list_macs, macs)
			-- drop the same device from the opposite list so the new direction wins
			if ip ~= "" then
				local others = {}
				for _, v in ipairs(clients_list_values(other_ips)) do
					if v ~= ip then others[#others + 1] = v end
				end
				clients_apply_list(other_ips, others)
			end
			if mac ~= "" then
				local others = {}
				for _, v in ipairs(clients_list_values(other_macs)) do
					if v:lower() ~= mac then others[#others + 1] = v end
				end
				clients_apply_list(other_macs, others)
			end
			script_args = { color, "add", ip, mac }
		else
			-- an IPv4 range around the device keeps the entry effective even after
			-- the exact address is removed; surface it instead of a silent no-op
			if ip ~= "" and clients_range_cover(clients_list_values(list_ips), ip) then
				return clients_json({ ok = false, err = "range_covered" })
			end
			local ips = {}
			for _, v in ipairs(clients_list_values(list_ips)) do
				if not (ip ~= "" and v == ip) then ips[#ips + 1] = v end
			end
			clients_apply_list(list_ips, ips)
			local macs = {}
			for _, v in ipairs(clients_list_values(list_macs)) do
				if not (mac ~= "" and v:lower() == mac) then macs[#macs + 1] = v end
			end
			clients_apply_list(list_macs, macs)
			script_args = { color, "del", ip, mac }
		end
	end
	uci:commit("openclash")

	local applying = false
	if running then
		if flush_color then
			SYS.call(string.format("sh /usr/share/openclash/openclash_client_ac.sh %s flush >/dev/null 2>&1", flush_color))
			-- a mode flip swaps the sets the firewall rules point at, so the rules must be rebuilt
			applying = true
			SYS.call("/etc/init.d/openclash reload 'manual' >/dev/null 2>&1 &")
		elseif script_args then
			local quoted = {}
			for i = 1, 4 do quoted[i] = UTIL.shellquote(script_args[i] or "") end
			local rc = SYS.call(string.format("sh /usr/share/openclash/openclash_client_ac.sh %s %s %s %s >/dev/null 2>&1", quoted[1], quoted[2], quoted[3], quoted[4]))
			if rc == 3 then
				applying = true
				SYS.call("/etc/init.d/openclash reload 'manual' >/dev/null 2>&1 &")
			end
		end

		-- drop existing connections so the change applies to them immediately
		if applying then
			SYS.call("(sleep 3; sh /usr/share/openclash/openclash_history_get.sh close_all_conection) >/dev/null 2>&1 &")
		else
			SYS.call("sh /usr/share/openclash/openclash_history_get.sh close_all_conection >/dev/null 2>&1 &")
		end
	end

	clients_json({
		ok = true,
		applying = applying,
		core_running = running,
		ac_mode = ac_mode,
		default_dir = ac_mode == 1 and "direct" or "proxy"
	})
end

function action_clients_meta()
	local mac = UTIL.trim(HTTP.formvalue("mac") or ""):lower()
	if not mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then
		return clients_json({ ok = false, err = "invalid_mac" })
	end

	local name = HTTP.formvalue("name")
	local icon = HTTP.formvalue("icon")
	local pin = HTTP.formvalue("pin")
	if icon ~= nil then
		icon = UTIL.trim(icon)
		if icon ~= "" and not clients_icon_ok(icon) then
			return clients_json({ ok = false, err = "invalid_icon" })
		end
	end

	local meta = clients_meta_read()
	local entry = meta[mac] or {}
	if name ~= nil then
		name = clients_utf8_cut(UTIL.trim(name), 20)
		entry.name = name ~= "" and name or nil
	end
	if icon ~= nil then
		entry.icon = icon ~= "" and icon or nil
	end
	if pin ~= nil then
		entry.pin = (pin == "1") and true or nil
	end
	if entry.name or entry.icon or entry.pin then
		meta[mac] = entry
	else
		meta[mac] = nil
	end
	clients_meta_write(meta)

	clients_json({ ok = true })
end

function action_clients_dns_switch()
	local redirect_dns = tonumber(fs.uci_get_config("config", "enable_redirect_dns") or "0") or 0
	if redirect_dns == 2 then
		return clients_json({ ok = true, already = true })
	end
	uci:set("openclash", "config", "enable_redirect_dns", "2")
	uci:commit("openclash")
	-- a stopped core applies the value at its next start
	if not is_running() then
		return clients_json({ ok = true, reloaded = false, core_running = false })
	end
	-- blocks until the rules are applied so the caller can show the real progress
	local ok = SYS.call("/etc/init.d/openclash reload 'dns-switch' >/dev/null 2>&1") == 0
	clients_json({ ok = ok, reloaded = ok, core_running = true })
end
