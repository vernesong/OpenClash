"""Exercise the installed backup helper with disposable settings and real tar streams."""
import io
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest

APP = Path(__file__).resolve().parents[2] / "luci-app-openclash"
HELPER = (APP / "root/usr/share/openclash/openclash_backup.rb").read_text()
SETTINGS = b"config openclash 'config'\n\toption enable '0'\n"


class Backups(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.base = Path(work.name)
        self.root = self.base / "etc/openclash"
        self.settings = self.base / "etc/config/openclash"
        self.settings.parent.mkdir(parents=True)
        self.settings.write_bytes(SETTINGS)
        for sub in ("tmp/lock", "etc/openclash/config", "etc/openclash/core", "etc/openclash/proxy_provider"):
            (self.base / sub).mkdir(parents=True)
        self.archive = self.base / "test.tar.gz"

    def helper(self, *args, fail=False, inject=""):
        code = HELPER.replace("'/etc/", "'./etc/").replace("'/tmp/", "'./tmp/")
        proc = subprocess.run(["ruby", "-e", inject + code, *args], cwd=self.base, capture_output=True)
        self.assertEqual(proc.returncode != 0, fail, proc.stderr.decode())
        return proc.stdout

    def test_copies_settings_and_keeps_local_identity(self):
        transient = [".oix_age_key", "..oix_age_key.tmp-123", ".oix_device_id", ".managed-device-v2",
                     "..managed-device-v2.tmp-123", "proxy_provider/oixCloud", "proxy_provider/.oixCloud.tmp-1"]
        for name in transient + ["config/test.yaml", "core/clash_meta", "proxy_provider/keep"]:
            (self.root / name).write_text("old")
        (self.root / "openclash").write_text("stale")
        for target, extra in ((".", []), (".", ["core"]), ("./proxy_provider", [])):
            self.archive.write_bytes(self.helper("create", target, *extra))
            with tarfile.open(self.archive) as tar:
                names = [n.removeprefix("./") for n in tar.getnames()]
                self.assertFalse(set(transient) & set(names))
                self.assertIn("proxy_provider/keep", names)
                self.assertEqual("core/clash_meta" in names, target == "." and not extra)
                if target == ".":
                    self.assertEqual(names.count("openclash"), 1)
                    self.assertEqual(tar.extractfile("./openclash").read(), SETTINGS)
                else:
                    self.assertNotIn("openclash", names)
                    continue
            (self.root / "config/test.yaml").write_text("new")
            (self.root / ".managed-device-v2").write_text("local")
            self.settings.write_bytes(b"changed")
            self.helper("restore", self.archive)
            self.assertEqual(self.settings.read_bytes(), SETTINGS)
            self.assertEqual((self.root / "config/test.yaml").read_text(), "old")
            self.assertEqual((self.root / ".managed-device-v2").read_text(), "local")
        self.helper("restore", self.archive, fail=True)

    def test_incomplete_archives_and_final_rename_failure(self):
        config = self.root / "config/test.yaml"
        config.write_text("live")
        for data in (b"", b"unrelated", SETTINGS + b"# restored\n"):
            with tarfile.open(self.archive, "w:gz") as tar:
                for name, raw in (("./openclash", data), ("./config/test.yaml", b"new"), ("./config/added", b"x")):
                    info = tarfile.TarInfo(name)
                    info.size = len(raw)
                    tar.addfile(info, io.BytesIO(raw))
            inject = ""
            if data.startswith(SETTINGS):
                inject = """
class File
  class << self
    alias real_rename rename
    def rename(src, dst)
      raise Errno::ENOSPC if dst == SETTINGS
      real_rename(src, dst)
    end
  end
end
"""
            self.helper("restore", self.archive, fail=True, inject=inject)
            self.assertEqual(config.read_text(), "live")
            self.assertFalse((self.root / "config/added").exists())
            self.assertEqual(self.settings.read_bytes(), SETTINGS)
            self.assertFalse(list(self.root.glob(".openclash-restore.*")))
        self.archive.write_bytes(b"incomplete")
        self.helper("restore", self.archive, fail=True)


if __name__ == "__main__":
    unittest.main()
