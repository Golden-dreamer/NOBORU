#!/usr/bin/env python3
"""Package the existing NOBORU Lua runtime and sources; no VitaSDK required."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import struct
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent
# Works both from the project root (source under NOBORU/) and from inside the
# NOBORU repository itself (source at the repository root).
SOURCE = ROOT / "source" if (ROOT / "source").is_dir() else ROOT / "NOBORU" / "source"
SETTINGS = Path("assets/libs/settings.lua")
DEV_MARKER = b"local installedDevTag = nil"
SMOKE_COMMENT = b"---Checks if given parameters is enough to execute task"

def sfo_value(data, wanted):
    magic, version, keys, values, count = struct.unpack_from("<5I", data)
    if magic != 0x46535000:
        raise ValueError("Invalid PARAM.SFO")
    for i in range(count):
        key, fmt, length, maximum, offset = struct.unpack_from("<HHIII", data, 20 + i * 16)
        name = data[keys + key:].split(b"\0", 1)[0].decode()
        if name == wanted:
            return data[values + offset:values + offset + length].rstrip(b"\0").decode()
    raise ValueError("Missing SFO key: " + wanted)

def package(files, channel, tag, smoke=False):
    output = ROOT / f"noboru-{channel.lower()}.vpk"
    directories = sorted(
        {parent for path in files for parent in path.relative_to(SOURCE).parents if parent != Path(".")},
        key=lambda path: (len(path.parts), path.as_posix()),
    )
    temporary = output.with_suffix(".vpk.tmp")
    with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in directories:
            info = zipfile.ZipInfo(path.as_posix() + "/", (2023, 7, 8, 0, 0, 0))
            info.external_attr = (0o40755 << 16) | 0x10
            archive.writestr(info, b"")
        for path in files:
            relative = path.relative_to(SOURCE)
            contents = path.read_bytes()
            if channel == "Dev" and relative == SETTINGS:
                contents = contents.replace(DEV_MARKER, f'local installedDevTag = "{tag}"'.encode(), 1)
            if smoke and relative == Path("assets/libs/net.lua"):
                contents = contents.replace(SMOKE_COMMENT, SMOKE_COMMENT + b".", 1)
            info = zipfile.ZipInfo(relative.as_posix(), (2023, 7, 8, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, contents, compresslevel=9)
    with zipfile.ZipFile(temporary) as archive:
        if archive.testzip() is not None:
            raise SystemExit("VPK integrity check failed")
        created = {Path(".")}
        for entry in archive.infolist():
            path = Path(entry.filename.rstrip("/"))
            if path.parent not in created:
                raise SystemExit("VPK directory missing before entry: " + entry.filename)
            if entry.is_dir():
                created.add(path)
        assert "eboot.bin" in archive.namelist()
        assert "sce_sys/param.sfo" in archive.namelist()
    temporary.replace(output)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_suffix(".vpk.sha256").write_text(digest + "  " + output.name + "\n")
    flag = "Pre-release" if channel == "Dev" else "Latest"
    print(f"Built {output} ({len(files)} files)\nGitHub tag: {tag} ({flag})\nSHA256 {digest}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", choices=("stable", "dev", "both"), default="both")
    dev_tag = parser.add_mutually_exclusive_group()
    dev_tag.add_argument("--dev-version", help="numeric Dev version, e.g. 0.933")
    dev_tag.add_argument("--legacy-dev-tag", help="existing timestamp tag for a migration build only")
    parser.add_argument("--smoke-dev", action="store_true", help="add a comment-only change to the Dev archive")
    args = parser.parse_args()
    if args.smoke_dev and args.channel == "stable":
        parser.error("--smoke-dev requires a Dev build")
    if args.channel == "stable" and (args.dev_version or args.legacy_dev_tag):
        parser.error("Dev options require a Dev build")
    if args.channel != "stable" and not (args.dev_version or args.legacy_dev_tag):
        parser.error("provide --dev-version for Dev builds")
    if args.dev_version and not re.fullmatch(r"[0-9]+\.[0-9]+", args.dev_version):
        parser.error("--dev-version must have the same numeric format as Stable")
    if args.legacy_dev_tag and not re.fullmatch(r"dev-[0-9]{8}-[0-9]{6}-[0-9]{6}", args.legacy_dev_tag):
        parser.error("invalid legacy Dev tag")
    for required in ("eboot.bin", "index.lua", "main.lua", "sce_sys/param.sfo"):
        if not (SOURCE / required).is_file():
            raise SystemExit("Missing: " + required)
    if sfo_value((SOURCE / "sce_sys/param.sfo").read_bytes(), "TITLE_ID") != "NOBOR0001":
        raise SystemExit("Unexpected TITLE_ID")
    compiler = shutil.which("luac")
    if compiler:
        for path in sorted(SOURCE.rglob("*.lua")):
            subprocess.run([compiler, "-p", str(path)], check=True)
    else:
        print("luac unavailable: Lua syntax check skipped")
    files = sorted(p for p in SOURCE.rglob("*") if p.is_file() and p.name != ".DS_Store")
    settings = (SOURCE / SETTINGS).read_bytes()
    version = re.search(rb"^\s*Version = (\d+\.\d+),$", settings, re.MULTILINE)
    if not version or settings.count(DEV_MARKER) != 1:
        raise SystemExit("Invalid version or Dev marker in settings.lua")
    if args.smoke_dev and (SOURCE / "assets/libs/net.lua").read_bytes().count(SMOKE_COMMENT) != 1:
        raise SystemExit("Dev smoke comment marker not found")
    if args.channel in ("stable", "both"):
        package(files, "Stable", version[1].decode())
    if args.channel in ("dev", "both"):
        tag = args.legacy_dev_tag or f"dev-{args.dev_version}"
        package(files, "Dev", tag, args.smoke_dev)

if __name__ == "__main__":
    main()
