#!/usr/bin/env python3
"""Write and verify canonical-source/package identity metadata."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from typing import Iterable
import xml.etree.ElementTree as ET

RETIRED_RTL_FILES = {
    "axi_lite_video_regs.sv",
    "axis_rgb888.sv",
    "axis_video_mux3.sv",
    "axis_video_nn_scaler.sv",
    "axis_video_nn_scaler_prefetch.sv",
    "video_bram_rgb565_reader.sv",
    "video_pipeline_v1_0.sv",
    "video_pipeline_v1_0_wrapper.v",
}


def reproducible_core_creation_datetime(root: Path) -> str:
    raw_epoch = os.environ.get("SOURCE_DATE_EPOCH")
    if raw_epoch is None:
        try:
            raw_epoch = subprocess.check_output(
                ["git", "-C", str(root), "show", "-s", "--format=%ct", "HEAD"],
                text=True, stderr=subprocess.DEVNULL,
            ).strip()
        except (OSError, subprocess.CalledProcessError):
            raw_epoch = "315532800"  # 1980-01-01 UTC for non-Git package fixtures.
    try:
        epoch = int(raw_epoch)
    except (TypeError, ValueError) as exc:
        raise ValueError("SOURCE_DATE_EPOCH must be an integer Unix timestamp") from exc
    return datetime.fromtimestamp(epoch, tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def normalize_component_creation_datetime(root: Path, package: Path) -> None:
    component = package / "component.xml"
    contents = component.read_bytes()
    pattern = re.compile(
        rb"(<(?P<prefix>[A-Za-z_][\w.-]*):coreCreationDateTime\b[^>]*>).*?(</(?P=prefix):coreCreationDateTime\s*>)",
        re.DOTALL,
    )
    match = pattern.search(contents)
    if match is None:
        return
    timestamp = reproducible_core_creation_datetime(root).encode("ascii")
    normalized = contents[:match.start()] + match.group(1) + timestamp + match.group(3) + contents[match.end():]
    if normalized != contents:
        component.write_bytes(normalized)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def tree_digest(root: Path, files: Iterable[Path]) -> tuple[str, dict[str, str]]:
    entries: dict[str, str] = {}
    for path in sorted(files, key=lambda item: item.relative_to(root).as_posix()):
        if path.is_file() and not path.is_symlink():
            entries[path.relative_to(root).as_posix()] = sha256(path)
    payload = json.dumps(entries, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    return hashlib.sha256(payload).hexdigest(), entries


def canonical_files(root: Path) -> list[Path]:
    selected: list[Path] = []
    for base in (root / "ip/video_pipeline_1_0/hdl", root / "ip/video_pipeline_1_0/constraints"):
        if base.is_dir():
            selected.extend(
                path for path in base.rglob("*")
                if path.is_file() and not path.is_symlink()
                and path.name not in RETIRED_RTL_FILES
            )
    return selected


def check_registered_canonical_sources(root: Path, package: Path) -> dict[str, str]:
    """Compare registered copies with canonical RTL and reject stale copies."""
    component = package / "component.xml"
    try:
        tree = ET.parse(component)
    except (OSError, ET.ParseError) as exc:
        raise ValueError(f"invalid component.xml: {component}: {exc}") from exc
    canonical = root / "ip/video_pipeline_1_0/hdl"
    references = {element.text for element in tree.iter() if element.tag.endswith("}name") and element.text}
    compared: dict[str, str] = {}
    for source in sorted(canonical.iterdir()):
        if (source.suffix.lower() not in {".sv", ".v"} or not source.is_file()
                or source.name in RETIRED_RTL_FILES):
            continue
        relative = "src/" + source.name
        if relative not in references:
            continue
        packaged = package / relative
        if not packaged.is_file() or packaged.is_symlink() or sha256(packaged) != sha256(source):
            raise ValueError(f"packaged RTL differs from canonical source: {relative}")
        compared[relative] = sha256(source)
    if not compared:
        raise ValueError(f"component.xml does not register canonical RTL: {component}")
    for filename in ("src/embedded_video_ip_video_out.v", "sim/embedded_video_ip_video_out.v"):
        generated = package / filename
        if generated.is_file():
            contents = generated.read_text(encoding="utf-8", errors="replace")
            if ".vtg_vsync(1'b0)" in contents or ".vtg_vsync(1'b1)" in contents:
                raise ValueError(f"generated video timing VSYNC is tied to a constant: {filename}")
    return compared


def build_metadata(root: Path, package: Path, vivado_version: str = "unknown") -> dict:
    compared = check_registered_canonical_sources(root, package)
    canonical_hash, canonical_entries = tree_digest(root, canonical_files(root))
    package_files = [
        path for path in package.rglob("*")
        if path.is_file() and not path.is_symlink() and path.name != "PACKAGE_METADATA.json"
    ]
    package_hash, package_entries = tree_digest(package, package_files)
    return {
        "schema_version": 1,
        "canonical_source": {
            "root": "ip/video_pipeline_1_0",
            "sha256": canonical_hash,
            "files": canonical_entries,
        },
        "package": {
            "root": "ip_repo/ArthurPanFPGA/embedded_video_ip",
            "sha256": package_hash,
            "files": package_entries,
        },
        "registered_canonical_sources": compared,
        "toolchain": {"vivado": vivado_version},
        "tool": "generate_package_metadata.py",
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--vivado-version", default=None)
    args = parser.parse_args()
    root = args.root.resolve()
    package = args.package.resolve()
    metadata_path = package / "PACKAGE_METADATA.json"
    if args.verify:
        if not metadata_path.is_file():
            print(f"missing metadata: {metadata_path}")
            return 2
        actual = json.loads(metadata_path.read_text(encoding="utf-8"))
        toolchain = actual.get("toolchain", {})
        version = toolchain.get("vivado", "unknown") if isinstance(toolchain, dict) else "unknown"
        expected = build_metadata(root, package, version)
        if actual != expected:
            print("PACKAGE_METADATA_MISMATCH")
            return 2
        print("PACKAGE_METADATA_PASS")
        return 0
    normalize_component_creation_datetime(root, package)
    expected = build_metadata(root, package, args.vivado_version or "unknown")
    metadata_path.write_text(json.dumps(expected, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(f"PACKAGE_METADATA_WRITTEN {metadata_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
