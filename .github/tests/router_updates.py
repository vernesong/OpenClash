"""Offline tests for subscription, resource and package updates."""
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

APP = Path(__file__).resolve().parents[2] / "luci-app-openclash"
SCRIPTS = APP / "root/usr/share/openclash"
DEFAULTS = (APP / "root/etc/uci-defaults/luci-openclash").read_text()


def function(source, name):
    start = source.index(name + "()")
    return source[start:source.index("\n}", start)] + "\n}\n"


def run(source, work, *args):
    return subprocess.run(["bash", "-s", "--", *args], input=source, text=True, cwd=work,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE)


class RouterUpdates(unittest.TestCase):
    def test_subscription_parameters_and_cron(self):
        init = (APP / "root/etc/init.d/openclash").read_text()
        source = function((SCRIPTS / "openclash.sh").read_text(), "convert_custom_param")
        for name in ("cron_append", "valid_cron_field", "add_config_cron"):
            source += function(init, name)
        with tempfile.TemporaryDirectory() as work:
            result = run(source + r'''
urlencode() { printf '%s' "$1"; }
for kv in a=1 b=2 a=3 ab=4; do convert_custom_param "$kv"; done
echo "$append_custom_params"
CRON_FILE=cron
uci_get_config() { case "$1" in enabled) echo 1 ;; hour) echo "$h" ;; week) echo "$w" ;; esac; }
h="1,3-6/2" w=Mon add_config_cron enabled hour week job
h=24 w=9 add_config_cron enabled hour week job
cat cron
''', work)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.splitlines(), [
                "&a=1`3&b=2&ab=4", "0 1,3-6/2 * * Mon job #openclash-cron-task",
                "0 1 * * 0 job #openclash-cron-task"])

    def test_cron_weekday_expressions(self):
        init = (APP / "root/etc/init.d/openclash").read_text()
        source = function(init, "valid_cron_field") + function(init, "add_config_cron") + r"""
uci_get_config() { case "$1" in enabled) echo 1 ;; hour) echo 3 ;; week) printf '%s' "$value" ;; esac; }
cron_append() { printf '%s\n' "$1"; }
for value in "$@"; do add_config_cron enabled hour week job; done
"""
        valid = ("Mon-Fri", "Mon,Wed", "tUE-THu/2,Sat", "0,Mon,3-5", "1-5/2", "*", "*/2")
        invalid = ("", "Foo", "Mon-Foo", "Wed,", "1-9", "Mon/0", "Mon Tue", "Mon\nTue", "Mon:*")
        with tempfile.TemporaryDirectory() as work:
            result = run(source, work, *valid, *invalid)
            self.assertEqual(result.returncode, 0, result.stderr)
            expected = valid + ("0",) * len(invalid)
            self.assertEqual(result.stdout.splitlines(),
                             [f"0 3 * * {week} job #openclash-cron-task" for week in expected])

    def test_cron_hour_expressions(self):
        init = (APP / "root/etc/init.d/openclash").read_text()
        source = function(init, "valid_cron_field") + function(init, "add_config_cron") + r"""
uci_get_config() { case "$1" in enabled) echo 1 ;; hour) printf '%s' "$value" ;; week) echo Mon-Fri ;; esac; }
cron_append() { printf '%s\n' "$1"; }
for value in "$@"; do add_config_cron enabled hour week job; done
"""
        valid = tuple(map(str, range(24))) + ("09", "00,08,23", "1,3-6/2", "*/2", "0-23/3", "*")
        invalid = ("", "24", "25-26", "*/0", "1-2/00", "3,24", "1,,2", "10-", "1 2", "2\n3", "03:*", "2\n3:*")
        with tempfile.TemporaryDirectory() as work:
            result = run(source, work, *valid, *invalid)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.splitlines(), [
                f"0 {hour} * * Mon-Fri job #openclash-cron-task" for hour in valid + ("1",) * len(invalid)])

    def test_overwrite_cron(self):
        init = (APP / "root/etc/init.d/openclash").read_text()
        source = "".join(function(init, name) for name in
                         ("cron_quote", "cron_append", "valid_cron_field", "add_overwrite_cron"))
        with tempfile.TemporaryDirectory() as work:
            result = run(source + r"""
CRON_FILE=cron
OVERWRITE_CRON_FILE=restart
md5sum() { cat >/dev/null; echo 01234567; }
echo '#restart 01234567' >restart
config_get_bool() { enable=1; }
config_get() { name=test; type=http; url=https://example.org; update_days="$d"; update_hour="$h"; }
LOG_WARN() { :; }
for h in off 24 03:00 '03:*' '*/0' $'3\n4' $'3\n4:*' 09 '1,3-6/2'; do d=Mon-Fri add_overwrite_cron section; done
for d in off 7 'Mon:*' '*/0' $'5\n6' '0,2'; do h=23 add_overwrite_cron section; done
cat cron
""", work)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual([line.split(" source ")[0] for line in result.stdout.splitlines()],
                             ["0 09 * * Mon-Fri", "0 1,3-6/2 * * Mon-Fri", "0 23 * * 0,2"])
            self.assertEqual(result.stdout.count("restart #openclash-overwrite-download"), 3)

    def test_resource_location_changes(self):
        init = (APP / "root/etc/init.d/openclash").read_text()
        source = function((SCRIPTS / "openclash_ps.sh").read_text(), "replace_openclash_file")
        source += function((SCRIPTS / "openclash_curl.sh").read_text(), "install_downloaded_resource")
        source += function(init, "migrate_resource")
        with tempfile.TemporaryDirectory() as work:
            result = run(source + r"""
set -e
SAVE_ETAG_TO_CACHE() { echo "$2" >etag; }
NEW_ETAG=new
mkdir flash ram
for name in Country.mmdb GeoSite.dat GeoIP.dat ASN.mmdb Model.bin china_ip_route.ipset china_ip6_route.ipset; do
    flash="$PWD/flash/$name"
    ram="$PWD/ram/$name"
    echo old >"$flash"
    echo first >download
    install_downloaded_resource ./download "$ram"
    small_flash_memory=1
    migrate_resource "$flash" "$ram"
    migrate_resource "$flash" "$ram"
    test -L "$flash" && test "$(cat "$flash")" = first || exit 1
    echo second >download
    install_downloaded_resource ./download "$flash"
    small_flash_memory=0
    migrate_resource "$flash" "$ram"
    migrate_resource "$flash" "$ram"
    test ! -L "$flash" && test "$(cat "$flash")" = second && test ! -e "$ram" || exit 2
    small_flash_memory=1
    migrate_resource "$flash" "$ram"
    test -L "$flash" && test "$(cat "$ram")" = second || exit 3
    # An overwrite download replaces the link before the next startup.
    touch -t 202001010000 "$ram"
    echo third >download
    mv -f download "$flash"
    migrate_resource "$flash" "$ram"
    test -L "$flash" && test "$(cat "$ram")" = third || exit 7
    small_flash_memory=0
    ( cp() { return 1; }; ! migrate_resource "$flash" "$ram" ) || exit 4
    test "$(cat "$flash")" = third && test "$(cat "$ram")" = third || exit 5
    migrate_resource "$flash" "$ram"
    test ! -L "$flash" && test "$(cat "$flash")" = third && test ! -e "$ram" || exit 6
    test "$(cat etag)" = new
    touch -t 202001010000 "$flash"
    : >"$ram"
    migrate_resource "$flash" "$ram"
    test "$(cat "$flash")" = third && test ! -e "$ram" || exit 8
    mv "$flash" "$ram"
    : >"$flash"
    small_flash_memory=1
    migrate_resource "$flash" "$ram"
    test -L "$flash" && test "$(cat "$ram")" = third || exit 9
    : >download
    if NEW_ETAG=empty install_downloaded_resource ./download "$ram"; then exit 10; fi
    test "$(cat "$ram")" = third && test "$(cat etag)" = new || exit 11
    mkdir "bad-$name"
    touch -t 202001010000 "$ram"
    if migrate_resource "$ram" "bad-$name"; then exit 12; fi
    test ! -L "$ram" && test "$(cat "$ram")" = third || exit 13
done
""", work)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_empty_direct_resource_download(self):
        curl = function((SCRIPTS / "openclash_curl.sh").read_text(), "DOWNLOAD_FILE_CURL")
        curl = curl.replace("/tmp/etc/openclash", "./ram").replace("/etc/openclash", "./flash").replace("/tmp/", "./")
        with tempfile.TemporaryDirectory() as work:
            result = run(curl + r"""
mkdir flash ram
LOG_OUT() { :; }
GET_ETAG_BY_PATH() { :; }
SAVE_ETAG_TO_CACHE() { touch saved; }
resolve_checksum_from_url() { :; }
verify_sha256_checksum() { :; }
curl() { : >"$DOWNLOAD_TMP"; echo 'etag: empty' >"$HEADER_TMP"; printf '200\n'; }
for path in ./flash/Country.mmdb ./ram/GeoIP.dat; do
    echo good >"$path"
    DOWNLOAD_FILE_CURL example "$path" "$path" && exit 1
    test "$(cat "$path")" = good && test ! -e saved || exit 2
done
DOWNLOAD_FILE_CURL example ./flash/custom.list ./flash/custom.list || exit 3
test -e ./flash/custom.list
""", work)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_filter_failure_preserves_subscription(self):
        update = (SCRIPTS / "openclash.sh").read_text()
        source = "".join(function(update, name) for name in ("config_cus_up", "config_error", "config_su_check"))
        source = source.replace('/usr/share/openclash', str(SCRIPTS))
        with tempfile.TemporaryDirectory() as work:
            result = run(source + r"""
LOG_FILE=log
LOG_ERROR() { :; }
LOG_OUT() { :; }
only_download=0
CFG_FILE=./download.yaml
CONFIG_FILE=./profile.yaml
key_match_param='['
echo 'proxies: [{name: NO, type: direct}]' >"$CFG_FILE"
echo old >"$CONFIG_FILE"
replace_subscription() { exit 1; }
config_su_check
test "$exit_code" = 1 && test "$(cat "$CONFIG_FILE")" = old && test ! -e "$CFG_FILE" || exit 2
exit_code=0
key_match_param='^B$'
printf '%s\n' 'proxies: [{name: A, type: direct}, {name: B, type: direct}]' 'rules: ["MATCH,A"]' >"$CFG_FILE"
yaml_sub_validate() { return 0; }
config_test() {
    grep -q 'MATCH,A' "$CFG_FILE" && ! grep -q 'name: A' "$CFG_FILE" && touch invalid
    return 1
}
config_su_check
test -e invalid && test "$exit_code" = 1 && test "$(cat "$CONFIG_FILE")" = old && test ! -e "$CFG_FILE"
""", work)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_partial_dashboard_preserves_working_assets(self):
        restore = DEFAULTS[DEFAULTS.index("openclash_restore_ui()"):DEFAULTS.index("restore_package_tree()")]
        with tempfile.TemporaryDirectory() as work:
            base = Path(work)
            complete = '<script src="./assets/app.js?v=1"></script>'
            for panel, entry in (("metacubexd", None), ("zashboard", ""), ("yacd", None), ("dashboard", complete)):
                live, backup = base / "live" / panel, base / "backup" / panel
                for folder, content in ((live, "working"), (backup, "saved")):
                    (folder / "assets").mkdir(parents=True)
                    (folder / "assets/app.js").write_text(content)
                    (folder / "registerSW.js").write_text(content)
                (live / "index.html").write_text("working")
                if entry is not None:
                    (backup / "index.html").write_text(entry)
                (backup / "assets/.custom").write_text("custom")
            for tag in ('<script src=\n"./missing.js"></script>', '<link href=missing.css>', '<script src="empty.js"></script>'):
                (base / "backup/yacd/index.html").write_text(tag)
                (base / "backup/yacd/empty.js").touch()
                result = run(restore + "\nopenclash_restore_ui backup live", work)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual((base / "live/yacd/index.html").read_text(), "working")
            for panel in ("metacubexd", "zashboard", "yacd", "dashboard"):
                live = base / "live" / panel
                expected = complete if panel == "dashboard" else "working"
                self.assertEqual((live / "index.html").read_text(), expected)
                self.assertEqual((live / "assets/.custom").read_text(), "custom")
                for path in ("registerSW.js", "assets/app.js"):
                    self.assertEqual((live / path).read_text(), "saved" if panel == "dashboard" else "working")

    @unittest.skipUnless(Path("/proc/self/mountinfo").is_file(), "APK restore uses Linux mount metadata")
    def test_apk_partial_dashboard_merge(self):
        hook = (APP / "files/apk-assets.sh").read_text()
        ruby = hook.split("<<'RUBY'\n", 1)[1].split("\nRUBY\n", 1)[0]
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            live, backup = root / "ui", root / "backup"
            ruby = ruby.replace("/usr/share/openclash/ui", str(live))
            for path, data in ((live, "working"), (backup, "saved")):
                (path / "yacd/assets").mkdir(parents=True)
                (path / "yacd/assets/app.js").write_text(data)
            (live / "yacd/index.html").write_text("working")
            (backup / "yacd/index.html").touch()
            (backup / "yacd/assets/custom.js").write_text("custom")
            topology = root / "mounts"
            topology.write_bytes(subprocess.check_output(["ruby", "-", "--topology", live], input=ruby.encode()))
            for entry in ("", '<script src=\n"missing.js"></script>', '<link href=missing.css>',
                          '<script src="assets/app.js"></script>'):
                (backup / "yacd/index.html").write_text(entry)
                partial = "app.js" not in entry
                subprocess.run(["ruby", "-", backup, live, topology], input=ruby, text=True, check=True)
                self.assertEqual((live / "yacd/index.html").read_text(), "working" if partial else entry)
                self.assertEqual((live / "yacd/assets/app.js").read_text(), "working" if partial else "saved")
                self.assertEqual((live / "yacd/assets/custom.js").read_text(), "custom")

    def test_package_versions(self):
        version = function((APP.parent / "install.sh").read_text(), "installed_plugin_version")
        verify = function((SCRIPTS / "openclash_update.sh").read_text(), "check_install_success")
        with tempfile.TemporaryDirectory() as work:
            result = run(version + verify + r'''
opkg() { echo "Version: $version"; }
apk() { echo "luci-app-openclash-$version aarch64 [installed]"; }
for PKG_TYPE in opkg apk; do
    for version in 0.48.022 0.48.022-2 0.48.022-r10; do
        [ "$(installed_plugin_version)" = 0.48.022 ] || exit 1
        check_install_success 0.48.022 || exit 1
        if check_install_success 0.48.021; then exit 1; fi
    done
done
''', work)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_route_replacement_and_etag(self):
        source = "".join(function((SCRIPTS / file).read_text(), name) for file, name in (
            ("openclash_ps.sh", "replace_openclash_file"),
            ("openclash_curl.sh", "install_downloaded_resource"),
            ("openclash_chnroute.sh", "update_chnroute")))
        source = source.replace("/tmp/", "./") + r'''
LOG_OUT() { :; }
DOWNLOAD_FILE_CURL() { cp input "$2"; }
SAVE_ETAG_TO_CACHE() { echo "$2" >etag; }
NEW_ETAG=new
if [ "$3" = fail ]; then mv() { return 1; }; fi
FW4=$1
update_chnroute route "$2" url ./rules 1 route
'''
        with tempfile.TemporaryDirectory() as work:
            path = Path(work)
            for family, cidr in (("inet", "192.0.2.0/24"), ("inet6", "2001:db8::/32")):
                for fw in ("", "fw4"):
                    for extra, mode in (("bad", ""), ("", "fail"), ("", "")):
                        (path / "rules").write_text("old")
                        (path / "etag").write_text("old")
                        (path / "input").write_text(f"# list\n{cidr}\n{extra}\n")
                        result = run(source, work, fw, family, mode)
                        success = not extra and not mode
                        self.assertEqual(result.returncode == 0, success, result.stderr)
                        self.assertEqual((path / "etag").read_text().strip(), "new" if success else "old")
                        rules = (path / "rules").read_text()
                        if success:
                            self.assertIn(cidr, rules)
                            self.assertTrue(rules.startswith("define " if fw else "create "))
                        else:
                            self.assertEqual(rules, "old")
                        self.assertFalse(list(path.glob(".openclash-file.*")))

    def test_apk_only_requires_verified_mounts_for_resources_being_saved(self):
        hook = (APP / "files/apk-assets.sh").read_text()
        start = hook.index("\tmount_topology()")
        hook = hook[:start] + '\tmount_topology() { echo "parent unverified"; }\n' + hook[hook.index("\tsame_topology()", start):]
        hook = hook.replace("/usr/share/openclash/ui", "ui").replace("/www/luci-static/resources/openclash/pac", "pac")
        hook = hook.replace("/tmp/", "tmp/") + '\nopenclash_apk_assets backup pkg\n'
        for asset in ("", "ui", "pac", "tmp/openclash_ui", "tmp/pac"):
            with tempfile.TemporaryDirectory() as work:
                root = Path(work)
                (root / "pkg").mkdir()
                (root / "tmp").mkdir()
                (root / "tmp/openclash.bak").touch()
                if asset:
                    (root / asset).mkdir()
                result = run(hook, work)
                self.assertEqual(result.returncode, 1 if asset else 0, (asset, result.stderr))

    def test_incomplete_backup_preserves_apk_assets(self):
        makefile = (APP / "Makefile").read_text()

        def macro(name):
            return makefile.split("define " + name + "\n", 1)[1].split("\nendef", 1)[0]

        with tempfile.TemporaryDirectory() as work:
            backup = Path(work) / "package-backup"
            backup.mkdir()
            hooks = {}
            for hook, arg, expected in (("preinst", "openclash-preflight", []),
                                        ("preinst", "upgrade", []),
                                        ("preinst", "1", ["restore", "hold"]),
                                        ("postinst", "1", ["restore"])):
                script = macro("Package/$(PKG_NAME)/" + hook)
                script = script.replace("$(OpenClash/apk_assets)", 'openclash_apk_assets() { echo "$1"; }')
                script = script.replace("$(OpenClash/check_backup)", macro("OpenClash/check_backup"))
                script = script.replace("$(OpenClash/backup)", "exit 88")
                script = script.replace("/tmp/openclash-package-backup", "package-backup")
                script = script.replace("/etc/", "etc/").replace("/tmp/", "tmp/").replace("$$", "$")
                hooks[hook] = script
                for populated in (False, True):
                    partial = backup / "openclash.bak"
                    if populated:
                        partial.write_text("partial")
                    result = run(script, work, arg, "old")
                    self.assertEqual(result.returncode, 1, result.stderr)
                    self.assertEqual(result.stdout.splitlines(), expected, (hook, arg))
                    if populated:
                        self.assertEqual(partial.read_text(), "partial")
                        partial.unlink()

            # A completed snapshot from a failed earlier install must not authorize this one.
            (backup / "ready").touch()
            (backup / "apk-mounts").mkdir()
            (backup / "apk-prepared").touch()
            pre = hooks["preinst"].replace('echo "$1";', 'echo "$1"; [ "$1" != restore-backup ];')
            result = run(pre, work, "1", "old")
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertEqual(result.stdout.splitlines(), ["restore", "restore-backup", "hold"])
            post = hooks["postinst"].split("keep_stopped=0", 1)[0] + "echo configure"
            result = run(post, work, "1", "old")
            self.assertEqual(result.stdout.splitlines(), ["restore"])
            self.assertEqual(result.returncode, 1)
            self.assertTrue((backup / "ready").exists())

            pre = hooks["preinst"].replace("exit 88", ":")
            self.assertEqual(run(pre, work, "1", "old").returncode, 0)
            self.assertEqual(run(post, work, "1", "old").stdout.splitlines(), ["restore", "configure"])
            self.assertNotEqual(run(post, work, "1", "old").returncode, 0)


    @staticmethod
    def restore_script():
        restore = DEFAULTS[:DEFAULTS.index("# First-boot")]
        restore += DEFAULTS[DEFAULTS.index("openclash_restore_ui()"):DEFAULTS.index("#allow large config")]
        restore = re.sub(r"(?<![\w.])/(etc|lib|tmp|usr|www)/", r"./\1/", restore.replace("/sbin/uci", "uci"))
        restore = restore.replace("restore_package_tree /tmp ", "restore_package_tree ./tmp ")
        return restore

    def test_only_complete_package_snapshots_are_restored(self):
        with tempfile.TemporaryDirectory() as work:
            base = Path(work)
            for name in ("etc/config", "etc/openclash", "tmp/openclash-package-backup"):
                (base / name).mkdir(parents=True)
            live = base / "etc/config/openclash"
            legacy = base / "tmp/openclash.bak"
            backup = base / "tmp/openclash-package-backup"
            live.write_text("current")
            partial = backup / "openclash.bak"
            partial.write_text("incomplete")
            run_restore = "uci() { return 0; }\n" + self.restore_script()
            for coexist in (False, True):
                if coexist:
                    legacy.write_text("previous")
                result = run(run_restore, work)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(live.read_text(), "current")
                self.assertEqual(partial.read_text(), "incomplete")
            self.assertEqual(legacy.read_text(), "previous")
            partial.unlink()
            self.assertNotEqual(run(run_restore, work).returncode, 0)
            backup.rmdir()
            self.assertEqual(run(run_restore, work).returncode, 0)
            self.assertEqual(live.read_text(), "previous")
            self.assertFalse(legacy.exists())

    def test_snapshot_failure_keeps_original_files(self):
        with tempfile.TemporaryDirectory() as work:
            base = Path(work)
            for name in ("etc/config", "etc/openclash/uci", "tmp"):
                (base / name).mkdir(parents=True)
            config = base / "etc/config/openclash"
            dynamic = base / "etc/openclash/uci/openclash"
            snapshot = base / "tmp/openclash.config.before_merge"
            config.write_text("config openclash 'config'\n")
            dynamic.write_text("config servers 'sample'\n")
            snapshot.write_text("previous")
            commands = """
mv() { return 1; }
uci() { touch called; }
"""
            result = run(commands + self.restore_script(), work)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse((base / "called").exists())
            self.assertTrue(dynamic.exists())
            self.assertEqual(snapshot.read_text(), "previous")
            self.assertFalse(list((base / "tmp").glob("openclash.config.before_merge.*")))

    def test_pending_backup_survives_failed_import_and_commit(self):
        restore = self.restore_script()
        commands = r'''
fail=$1
uci() {
    case "$2" in
        -f) [ "$fail" != import ] && cp "$3" imported ;;
        commit) [ "$fail" != commit ] || return 1
                if [ -f imported ]; then mv imported ./etc/config/openclash; fi ;;
    esac
}
'''
        with tempfile.TemporaryDirectory() as work:
            base = Path(work)
            backup = base / "tmp/openclash-package-backup"
            for name in ("etc/config", "etc/openclash", "tmp/openclash", "tmp/openclash-package-backup/openclash/uci"):
                (base / name).mkdir(parents=True)
            for marker in ("ready", "keep-stopped"):
                (backup / marker).touch()
            (base / "tmp/openclash.bak").write_text("legacy")
            (base / "tmp/openclash/custom").write_text("preserved")
            original = "config openclash 'config'\n option enabled '1'\nconfig servers 'old'\n"
            (backup / "openclash.bak").write_text(original)
            snapshot = base / "tmp/openclash.config.before_merge"
            dynamic = backup / "openclash/uci/openclash"
            dynamic.write_text("config servers 'sample'\n")
            for fail in ("import", "commit"):
                result = run(commands + restore, work, fail)
                self.assertNotEqual(result.returncode, 0)
                self.assertTrue((backup / "keep-stopped").exists())
                self.assertTrue(dynamic.exists())
                self.assertEqual(snapshot.read_text(), original)
            result = run(commands + restore, work, "")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("config servers 'sample'", (base / "etc/config/openclash").read_text())
            self.assertIn("option enabled '1'", (base / "etc/config/openclash").read_text())
            self.assertEqual((base / "etc/openclash/custom").read_text(), "preserved")
            self.assertFalse((base / "etc/openclash/uci/openclash").exists())
            self.assertFalse(backup.exists())
            self.assertNotIn("config servers 'old'", (base / "etc/config/openclash").read_text())
            self.assertEqual(snapshot.read_text(), original)
            self.assertEqual(snapshot.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__":
    unittest.main()
