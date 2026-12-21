"""Build the offline Windows installer with the Windows .NET Framework compiler."""

import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]


def build():
    output = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else ROOT / "dist"
    output.mkdir(parents=True, exist_ok=True)
    compiler = Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    executable = output / "Tibia-SP-FRSTT-Edition-Setup.exe"
    source = ROOT / "overlay"
    files = sorted(path for path in source.rglob("*") if path.is_file())
    base = dict(line.split("\t") for line in (ROOT / "installer/client-base.tsv").read_text().splitlines())
    manifest = []
    with tempfile.TemporaryDirectory(dir=output) as temp:
        payload = Path(temp) / "payload.zip"
        with zipfile.ZipFile(payload, "w", zipfile.ZIP_DEFLATED) as archive:
            for path in files:
                relative = path.relative_to(source).as_posix()
                if relative == "server/data/frstt_sp_residents.lua":
                    raise ValueError("Keep local resident settings outside the installer source.")
                if path.suffix not in {".lua", ".otmod", ".otui", ".json"} or not path.resolve().is_relative_to(source):
                    raise ValueError(f"Unexpected file in installer: {relative}")
                data = path.read_bytes().replace(b"\r\n", b"\n")
                manifest.append(f"{relative}\t{base.pop(relative, '-')}\t{hashlib.sha256(data).hexdigest()}")
                archive.writestr(relative, data)
            if base:
                raise ValueError(f"Missing client replacements: {', '.join(base)}")
            archive.writestr("manifest.tsv", "\n".join(manifest))
            for name in ("OTClient.txt", "Canary.txt", "CREDITS.md"):
                archive.write(ROOT / "licenses" / name, f"licenses/{name}")

        subprocess.run(
            [
                str(compiler), "/nologo", "/target:winexe", "/platform:x64", "/optimize+",
                "/warnaserror+", f"/out:{executable}", "/reference:System.Windows.Forms.dll",
                "/reference:System.Drawing.dll", "/reference:System.IO.Compression.dll",
                f"/resource:{payload},Payload",
                f"/resource:{ROOT / 'art/cover.png'},Cover",
                str(ROOT / "installer/Setup.cs"), str(ROOT / "installer/Package.cs"),
            ],
            check=True,
        )
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    executable.with_suffix(".exe.sha256").write_text(f"{digest}  {executable.name}\n", encoding="ascii")
    print(executable)


if __name__ == "__main__":
    build()
