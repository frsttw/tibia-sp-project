"""Check installation and recovery against an isolated Windows fixture."""

import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def verify(upstream, setup):
    def run(action, expected=0):
        result = subprocess.run([str(setup), action, str(client), str(server)], capture_output=True, text=True)
        if result.returncode != expected:
            raise RuntimeError(f"{action}: expected exit code {expected}, got {result.returncode}\n{result.stderr}")

    entries = (ROOT / "installer/client-base.tsv").read_text().splitlines()
    originals = {}
    with tempfile.TemporaryDirectory(dir=setup.parent) as directory:
        client, server = (Path(directory) / name for name in ("Client test", "Local world"))
        for line in entries:
            relative, content_hash = line.split("\t")
            name = relative.removeprefix("client/")
            text = (upstream / name).read_text(encoding="utf-8-sig")
            if hashlib.sha256(text.encode()).hexdigest() != content_hash:
                raise ValueError(f"The test checkout does not match {name}")
            path = client / name
            path.parent.mkdir(parents=True, exist_ok=True)
            original = text.replace("\n", "\r\n").encode()
            path.write_bytes(original)
            originals[path] = original
        (client / "init.lua").touch()
        (server / "data/scripts").mkdir(parents=True)
        (server / "canary.exe").touch()
        config = server / "config.lua"
        config.write_text('ip = "0.0.0.0"\nbindOnlyGlobalAddress = true\n')
        save = server / "save-test.txt"
        save.write_text("untouched")
        resident_settings = server / "data/frstt_sp_residents.lua"
        resident_settings.write_text('return {marketMerchant = "Fixture Merchant"}\n')
        original_settings = resident_settings.read_bytes()
        travel_settings = server / "data/frstt_sp_travel.lua"
        travel_settings.write_text('return {towns = {}, hunts = {}}\n')
        original_travel = travel_settings.read_bytes()
        run("check", 1)
        config.write_text('ip = "127.0.0.1"\nbindOnlyGlobalAddress = true\n')
        path = next(iter(originals))
        path.write_text("custom modification")
        run("install", 1)
        assert path.read_text() == "custom modification"
        path.write_bytes(originals[path])
        run("check")
        run("install")
        run("install")
        server_script = server / "data/scripts/creaturescripts/player/frstt_sp_session.lua"
        assert server_script.read_bytes() == (ROOT / "overlay/server" / server_script.relative_to(server)).read_bytes()
        resident_script = server / "data/scripts/globalevents/frstt_sp_residents.lua"
        assert resident_script.read_bytes() == (ROOT / "overlay/server" / resident_script.relative_to(server)).read_bytes()
        assert resident_settings.read_bytes() == original_settings
        assert travel_settings.read_bytes() == original_travel

        # A second run can recover a stopped installation that finished only part of the copy.
        server_script.unlink()
        path.write_bytes(originals[path])
        run("install")
        installed = server_script.read_bytes()
        server_script.write_text("custom modification")
        run("remove", 1)
        assert server_script.read_text() == "custom modification"
        server_script.write_bytes(installed)
        run("remove")
        run("check")
        assert not server_script.exists()
        assert not resident_script.exists()
        assert all(path.read_bytes() == original for path, original in originals.items())
        assert save.read_text() == "untouched"
        assert travel_settings.read_bytes() == original_travel
        assert resident_settings.read_bytes() == original_settings
        assert "\n" in config.read_text()
    print("Passed: compatibility checks, install, retry, conflict preservation and removal.")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: python installer/smoke.py OTCLIENT_4_2_CHECKOUT SETUP_EXE")
    verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
