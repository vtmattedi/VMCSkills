"""Exercise both bootstrap implementations against disposable real Git repositories.

Only remote identity is shimmed; fetch, ancestry, merge and cache behavior use real Git.
The installer is a fixture, so tests never touch the user's actual agent skill directories.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
REAL_GIT = shutil.which("git")
SHELL = os.environ.get("VMC_TEST_SHELL", "bash")

class BootstrapTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.remote = self.root / "remote.git"
        self.seed = self.root / "seed"
        self.repo = self.root / "checkout"
        self.env = os.environ.copy()
        self.env.update(GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.invalid",
                        GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.invalid",
                        GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=str(self.root / "empty-config"),
                        GIT_TERMINAL_PROMPT="0")
        (self.root / "empty-config").touch()
        self.git(self.root, "init", "--bare", "--initial-branch=main", str(self.remote))
        self.git(self.root, "clone", str(self.remote), str(self.seed))
        scripts = self.seed / "scripts"
        scripts.mkdir()
        for name in ("check.sh", "check.ps1"):
            shutil.copyfile(ROOT / "scripts" / name, scripts / name)
        (scripts / "install.sh").write_text(
            '#!/usr/bin/env bash\nset -eu\ngitdir=$(git rev-parse --absolute-git-dir)\n'
            '[[ ! -f "$gitdir/fail-install" ]] || exit 1\nprintf "installed\\n" >> "$gitdir/installed"\n',
            encoding="utf-8")
        (scripts / "install.ps1").write_text(
            '$ErrorActionPreference = "Stop"\n$d = git rev-parse --absolute-git-dir\n'
            'if (Test-Path (Join-Path $d "fail-install")) { throw "fixture failure" }\n'
            'Add-Content (Join-Path $d "installed") "installed"\n', encoding="utf-8")
        self.commit(self.seed, "initial")
        self.git(self.seed, "push", "-u", "origin", "main")
        self.git(self.root, "clone", str(self.remote), str(self.repo))
        self.state = self.repo / ".git" / "vmcskills-bootstrap"
        shim = self.root / "shim"
        shim.mkdir()
        wrapper = shim / "git-wrapper.py"
        wrapper.write_text(
            'import os, subprocess, sys\n'
            'args = sys.argv[1:]\n'
            'if args == ["remote", "get-url", "origin"] and os.environ.get("VMC_TEST_TRUST") == "1":\n'
            '    print("https://github.com/vtmattedi/VMCSkills.git"); sys.exit(0)\n'
            'if args and args[0] == "fetch":\n'
            '    with open(os.environ["VMC_TEST_FETCH_LOG"], "a") as f: f.write("fetch\\n")\n'
            'sys.exit(subprocess.call([os.environ["VMC_TEST_REAL_GIT"], *args]))\n',
            encoding="utf-8")
        if os.name == "nt":
            (shim / "git.ps1").write_text(
                "& '" + sys.executable.replace("'", "''") + "' (Join-Path $PSScriptRoot 'git-wrapper.py') @args\n"
                "exit $LASTEXITCODE\n", encoding="utf-8")
        else:
            launcher = shim / "git"
            launcher.write_text(f'#!/bin/sh\nexec "{sys.executable}" "$(dirname "$0")/git-wrapper.py" "$@"\n',
                                encoding="utf-8")
            launcher.chmod(0o755)
        self.log = self.root / "fetch.log"
        self.env.update(PATH=str(shim) + os.pathsep + self.env["PATH"],
                        VMC_TEST_REAL_GIT=REAL_GIT, VMC_TEST_TRUST="1",
                        VMC_TEST_FETCH_LOG=str(self.log))

    def git(self, cwd, *args):
        return subprocess.check_output([REAL_GIT, *args], cwd=cwd, env=self.env,
                                       stderr=subprocess.STDOUT, text=True).strip()

    def commit(self, repo, message):
        self.git(repo, "add", "-A")
        self.git(repo, "commit", "--allow-empty", "-m", message)

    def upstream_commit(self):
        self.commit(self.seed, "upstream")
        self.git(self.seed, "push")
        return self.git(self.seed, "rev-parse", "HEAD")

    def check(self, expected, *, force=False, readonly=False):
        if SHELL == "bash":
            cmd = ["bash", str(self.repo / "scripts" / "check.sh")]
            if force: cmd.append("--force")
            if readonly: cmd.append("--check-only")
        else:
            cmd = [SHELL, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                   "-File", str(self.repo / "scripts" / "check.ps1")]
            if force: cmd.append("-Force")
            if readonly: cmd.append("-CheckOnly")
        result = subprocess.run(cmd, cwd=self.root, env=self.env, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("VMC_BOOTSTRAP status=" + expected + "\n", result.stdout.replace("\r\n", "\n"))

    def count(self):
        return len(self.log.read_text().splitlines()) if self.log.exists() else 0

    def head(self):
        return self.git(self.repo, "rev-parse", "HEAD")

    def test_cache_expiry_force_and_update(self):
        self.check("current")
        self.check("cached-current")
        self.assertEqual(self.count(), 1)
        tip = self.upstream_commit()
        before = self.head()
        self.check("cached-current")
        self.assertEqual(self.head(), before)
        cache = self.state / "auto.cache"
        fields = cache.read_text().strip().split("|")
        fields[0] = str(int(time.time()) - 901)
        cache.write_text("|".join(fields) + "\n")
        self.check("updated")
        self.assertEqual(self.head(), tip)
        self.assertTrue((self.repo / ".git" / "installed").exists())
        self.check("cached-current")
        self.check("current", force=True)
        self.assertEqual(self.count(), 3)

    def test_check_only_does_not_suppress_update(self):
        tip = self.upstream_commit()
        before = self.head()
        self.check("available", readonly=True, force=True)
        self.assertEqual(self.head(), before)
        self.assertFalse((self.repo / ".git" / "installed").exists())
        self.check("updated")
        self.assertEqual(self.head(), tip)

    def test_dirty_and_untrusted(self):
        (self.repo / "local.txt").write_text("keep")
        before = self.head()
        self.check("dirty")
        self.assertEqual((self.repo / "local.txt").read_text(), "keep")
        self.assertEqual(self.head(), before)
        (self.repo / "local.txt").unlink()
        self.env["VMC_TEST_TRUST"] = "0"
        self.check("unexpected-remote")
        self.assertEqual(self.count(), 0)

    def test_ahead_and_diverged(self):
        self.commit(self.repo, "local")
        before = self.head()
        self.check("ahead")
        self.upstream_commit()
        self.check("diverged", force=True)
        self.assertEqual(self.head(), before)

    def test_detached_unsupported_missing_upstream(self):
        self.git(self.repo, "switch", "--detach")
        self.check("detached")
        self.git(self.repo, "switch", "-c", "other")
        self.check("unsupported-channel")
        self.git(self.repo, "switch", "main")
        self.git(self.repo, "branch", "--unset-upstream")
        self.check("no-upstream")
        self.assertEqual(self.count(), 0)

    def test_preview_channel_and_mismatched_upstream(self):
        preview = "feat/engineering-skills-v1"
        self.git(self.seed, "switch", "-c", preview)
        self.git(self.seed, "push", "-u", "origin", preview)
        self.git(self.repo, "fetch", "origin")
        self.git(self.repo, "switch", "--track", "origin/" + preview)
        self.check("current")
        tip = self.upstream_commit()
        self.check("updated", force=True)
        self.assertEqual(self.head(), tip)
        self.git(self.repo, "branch", "--set-upstream-to=origin/main")
        self.check("unexpected-upstream")
        self.assertEqual(self.count(), 2)

    def test_lock_and_offline(self):
        (self.state / "lock").mkdir(parents=True)
        self.check("busy")
        self.assertTrue((self.state / "lock").is_dir())
        (self.state / "lock").rmdir()
        self.remote.rename(self.root / "gone.git")
        before = self.head()
        self.check("offline")
        self.check("cached-offline")
        self.assertEqual(self.head(), before)
        self.assertEqual(self.count(), 1)

    def test_install_recovery(self):
        tip = self.upstream_commit()
        blocker = self.repo / ".git" / "fail-install"
        blocker.touch()
        self.check("install-failed")
        self.assertEqual(self.head(), tip)
        self.assertTrue((self.state / "install-pending").exists())
        blocker.unlink()
        self.check("current")
        self.assertFalse((self.state / "install-pending").exists())
        self.assertTrue((self.repo / ".git" / "installed").exists())

if __name__ == "__main__":
    unittest.main(verbosity=2)
