"""Offline fixtures for the report helpers. No router, config or service is read."""
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[2] / "luci-app-openclash/root/usr/share/openclash"
SHELL = (SCRIPTS / "openclash_debug.sh").read_text()


class DebugPrivacyTest(unittest.TestCase):
    def test_no_raw_log_or_custom_script(self):
        helpers = SHELL[SHELL.index("diagnostic_log_summary()"):SHELL.index("set_lock ||")]
        with tempfile.TemporaryDirectory() as d:
            script = Path(d) / "custom.sh"
            script.write_text("# private-comment\nrun private-argument\n")
            report = subprocess.check_output(
                ["sh", "-c", helpers + '\ndiagnostic_file_summary "$1"\ndiagnostic_log_summary', "sh", script],
                input="level=error https://private.invalid/secret\n[Warning] private-node\nAuthorization: private\n",
                text=True,
            )
        self.assertIn("Total=3 Error=1 Warning=1", report)
        self.assertNotIn("private", report)
        self.assertNotIn("cat /etc/openclash/custom/", SHELL)
        self.assertIn('| diagnostic_log_summary >> "$DEBUG_LOG"', SHELL)
        self.assertNotIn("-XPATCH", SHELL)

    def test_only_finished_report_is_read(self):
        controller = (SCRIPTS.parents[3] / "luasrc/controller/openclash.lua").read_text()
        handler = controller.split("function action_gen_debug_logs()", 1)[1].split("function action_get_debug_logs()", 1)[0]
        self.assertIn("wait $DEBUG_PID && exec cat /tmp/openclash_debug_summary.log", handler)
        get_handler = controller.split("function action_get_debug_logs()", 1)[1].split("function action_backup()", 1)[0]
        self.assertIn("/tmp/openclash_debug_summary.log", get_handler)
        self.assertNotIn("/tmp/openclash_debug.log", handler + get_handler)
        self.assertIn('mv -f "$DEBUG_LOG" /tmp/openclash_debug_summary.log', SHELL)
        self.assertNotIn("tail -c", handler)
        self.assertIn("DEBUG_LOG=$(mktemp ", SHELL)
        self.assertGreater(SHELL.index('mv -f "$DEBUG_LOG"'), SHELL.rindex("sed -i"))
        for raw in ("ip link show >>", "cat /tmp/resolv.conf.auto >>", "$(uci show dhcp.", "cat /tmp/resolv.conf.d/"):
            self.assertNotIn(raw, SHELL)

    def test_report_stream_status(self):
        controller = (SCRIPTS.parents[3] / "luasrc/controller/openclash.lua").read_text()
        handler = controller[controller.index("function action_gen_debug_logs()"):controller.index("function action_get_debug_logs()")]
        handler = controller[controller.index("local function stream_reader_lines"):controller.index("function try_read(")] + handler
        fixture = r"""
local function run(chunks, expectedStatus, expectedLines)
    local status, lines = 200, {}
    HTTP = {prepare_content=function() end, status=function(code) status=code end}
    function stream_line(line) table.insert(lines, line) end
    function ltn12_popen()
        if not chunks then return nil end
        return setmetatable({kill=function() end}, {__call=function() return table.remove(chunks, 1) end})
    end
    action_gen_debug_logs()
    assert(status == expectedStatus)
    assert(table.concat(lines, "|") == expectedLines)
end
run(nil, 500, "")
run({"", ""}, 500, "")
run({"", "sum", "mary\nnext\n"}, 200, "summary|next")
run({"final"}, 200, "final")
"""
        subprocess.run([shutil.which("lua5.1") or shutil.which("luajit") or "lua", "-"],
                       text=True, input=handler + fixture, check=True)

    def test_checkin_persists_only_a_throttle_marker(self):
        auto = (SCRIPTS / "openclash_oix_checkin.lua").read_text()
        auto = auto[auto.index("local function oix_checkin()"):]
        controller = (SCRIPTS.parents[3] / "luasrc/controller/openclash.lua").read_text()
        manual = controller[controller.index("function oix_checkin()"):].split("\nend\n", 1)[0] + "\nend\n"
        fixture = """
local saved, logs, request, reply, user, response, cleared
local fs = {
  uci_get_config=function(_, key) return key == 'oix_token' and 'user' or '1' end,
  readfile=function() return saved end, mtime=function() return os.time() end,
  oix_cli=function() request=request+1; return reply end,
  writefile=function(path, value) assert(path == '/tmp/oix_checkin'); saved=value end,
  unlink=function(path) assert(path == '/tmp/oix_info'); cleared=true end,
  append_log=function(line) logs=logs .. line end
}
local uci = {load=function() end, get=function() return user end}
local json = {stringify=function() return 'private' end}
local HTTP = {prepare_content=function() end, write_json=function(data) response=data.result end}
local function oix_valid_token() return true end
local function oix_ensure_core() return true end
local function oix_cli_error(r) return r.error end
local function auto()
""" + auto + """
end
""" + manual + """
user, request, logs, reply = 'user', 0, '', {checkin='private'}
auto()
assert(saved == '1' and cleared and request == 1)
auto()
assert(request == 1)
saved, cleared, reply = nil, false, {error='private', code='auth'}
auto()
assert(saved == '1' and cleared)
saved, reply = nil, nil
auto()
assert(saved == '1')
saved, user, reply = nil, 'changed', {checkin='private'}
auto()
assert(saved == nil)
user = 'user'
oix_checkin()
assert(saved == '1' and response.data.checkin == 'private')
saved, reply = nil, {error='private'}
oix_checkin()
assert(saved == nil and response.msg == 'private')
assert(not logs:find('private'))
"""
        subprocess.run([shutil.which("lua5.1") or shutil.which("luajit") or "lua", "-"],
                       text=True, input=fixture, check=True)

    def test_config_summary(self):
        expression = SHELL.split('ruby_read "$summary_config" "', 1)[1].split('" 2>', 1)[0]
        with tempfile.TemporaryDirectory() as d:
            config = Path(d) / "fixture.yaml"
            config.write_text("secret: private\nauthentication: [private]\nproxy-providers: {name: private}\n"
                              "port: 7890\nallow-lan: false\nmixed-port: private\nrules: [private]\n")
            report = subprocess.check_output(
                ["ruby", "-I", SCRIPTS, "-ryaml", "-rYAML", "-e",
                 "YAML.overwrite_read(ARGV[0], ARGV[1])", config, expression], text=True)
        self.assertIn("port: 7890", report)
        self.assertIn("rules-count: 1", report)
        self.assertIn("proxy-providers-count: 1", report)
        self.assertNotIn("private", report)

    def test_connection_export_is_aggregate_only(self):
        script = (SCRIPTS / "openclash_debug_getcon.lua").read_text()
        code = script[script.index("local function dump_connections"):script.index("local function debug_getcon")]
        fixture = """
dump_connections({connections = {
  {metadata={host="private-host",network="TCP"}, rulePayload="private-rule", chains={"private-node"}},
  {metadata={network="udp"}}, {metadata={network="private-other"}}
}})
"""
        result = subprocess.check_output([shutil.which("lua5.1") or shutil.which("luajit") or "lua", "-"],
                                         text=True, input=code + fixture)
        self.assertEqual(result, "Total=3 TCP=1 UDP=1 Other=1\n")


if __name__ == "__main__":
    unittest.main()
