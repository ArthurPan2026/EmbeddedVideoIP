from __future__ import annotations

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile


ROOT = Path(__file__).resolve().parents[2]


class ReleasePackageTests(unittest.TestCase):
    def test_ip_and_ps_archives_are_minimal_and_reproducible(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            project = work / "project"
            output = work / "release"
            package = project / "build/fpga-flow/packages/ip_repo"
            composite = package / "ArthurPanFPGA/embedded_video_ip"
            interface = package / "if/tmds_v1_0"
            composite.mkdir(parents=True)
            (composite / "src").mkdir()
            interface.mkdir(parents=True)
            (composite / "component.xml").write_text(
                '<spirit:component xmlns:spirit="urn:spirit" xmlns:xilinx="urn:xilinx">'
                '<xilinx:coreRevision>5</xilinx:coreRevision></spirit:component>\n', encoding="utf-8"
            )
            (composite / "src/core.sv").write_text("module core; endmodule\n", encoding="utf-8")
            (composite / "PACKAGE_METADATA.json").write_text(
                '{"canonical_source":{"sha256":"canonical-hash"}}\n', encoding="utf-8"
            )
            (interface / "tmds.xml").write_text("<interface/>\n", encoding="utf-8")
            (project / "VERSION").write_text("0.3.0-dev.2\n", encoding="utf-8")
            licenses = project / "LICENSES"
            licenses.mkdir()
            (licenses / "CERN-OHL-W-2.0.txt").write_text("hardware license\n", encoding="utf-8")
            (licenses / "Apache-2.0.txt").write_text("software license\n", encoding="utf-8")
            (project / "docs").mkdir()
            for name in (
                "ip-package-quickstart.md", "composite-ip-api.md", "audio-v3.md", "audio-v3.zh-CN.md",
                "compatibility.md", "register-map.md", "vpss-integration.md",
            ):
                (project / "docs" / name).write_text("Install guide\n", encoding="utf-8")
            for source in (
                "software/video_out.c",
                "software/video_modes.inc",
                "software/video_edid.c",
                "software/video_out.h",
                "software/video_edid.h",
                "software/platforms/xilinx_zynq7000/video_out_xilinx.c",
                "software/platforms/xilinx_zynq7000/video_out_xilinx.h",
            ):
                path = project / source
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("/* source */\n", encoding="utf-8")

            command = [
                sys.executable, str(ROOT / "tools/package_release.py"),
                "--root", str(project), "--output", str(output),
                "--vivado-version", "2025.2.1",
            ]
            for rx_file in ("video_rx.c", "video_rx.h"):
                (project / "software" / rx_file).write_text("/* RX fixture */", encoding="utf-8")
            subprocess.run(command, check=True, capture_output=True, text=True)
            sums_first = (output / "SHA256SUMS").read_bytes()
            archives = sorted(output.glob("*.zip"))
            self.assertEqual(len(archives), 2)
            ip_archive = next(path for path in archives if "-vivado-" in path.name)
            ps_archive = next(path for path in archives if "-PS-" in path.name)
            with zipfile.ZipFile(ip_archive) as archive:
                names = set(archive.namelist())
                self.assertIn("embedded-video-ip/ip_repo/ArthurPanFPGA/embedded_video_ip/component.xml", names)
                self.assertIn("embedded-video-ip/ip_repo/if/tmds_v1_0/tmds.xml", names)
                self.assertIn("embedded-video-ip/LICENSES/CERN-OHL-W-2.0.txt", names)
                self.assertIn("embedded-video-ip/docs/audio-v3.md", names)
                self.assertIn("embedded-video-ip/docs/audio-v3.zh-CN.md", names)
                self.assertIn("embedded-video-ip/docs/compatibility.md", names)
                self.assertIn("embedded-video-ip/docs/vpss-integration.md", names)
                release_meta = json.loads(archive.read("embedded-video-ip/RELEASE-METADATA.json"))
                self.assertEqual(release_meta["core_revision"], 5)
                self.assertEqual(release_meta["vlnv"], "ArthurPanFPGA:video:embedded_video_ip:3.0")
                self.assertNotIn("embedded-video-ip/tests/testbench.sv", names)
            with zipfile.ZipFile(ps_archive) as archive:
                self.assertTrue(any(name.endswith("/Src/video_rx.c") for name in archive.namelist()))
                self.assertTrue(any(name.endswith("/Inc/video_rx.h") for name in archive.namelist()))
                names = set(archive.namelist())
                self.assertIn("embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_out.c", names)
                self.assertIn("embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_modes.inc", names)
                self.assertIn("embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_edid.c", names)
                self.assertIn("embedded-video-ip-ps-zynq7000/Video/Lib/Inc/video_edid.h", names)
                self.assertIn("embedded-video-ip-ps-zynq7000/LICENSES/Apache-2.0.txt", names)
                release_meta = json.loads(
                    archive.read("embedded-video-ip-ps-zynq7000/RELEASE-METADATA.json")
                )
                self.assertIn(
                    "embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_edid.c",
                    release_meta["package_files"],
                )
                self.assertIn(
                    "embedded-video-ip-ps-zynq7000/Video/Lib/Inc/video_edid.h",
                    release_meta["package_files"],
                )
                self.assertNotIn("embedded-video-ip-ps-zynq7000/software/unrelated.c", names)
            subprocess.run(command, check=True, capture_output=True, text=True)
            self.assertEqual((output / "SHA256SUMS").read_bytes(), sums_first)
            for archive in archives:
                digest = hashlib.sha256(archive.read_bytes()).hexdigest()
                self.assertIn(digest.encode("ascii"), sums_first)

            ps_only_output = work / "ps-only-release"
            ps_only_command = [
                sys.executable, str(ROOT / "tools/package_release.py"),
                "--root", str(project), "--output", str(ps_only_output),
                "--ps-only",
            ]
            subprocess.run(ps_only_command, check=True, capture_output=True, text=True)
            ps_only_archives = list(ps_only_output.glob("*.zip"))
            self.assertEqual(len(ps_only_archives), 1)
            with zipfile.ZipFile(ps_only_archives[0]) as archive:
                names = set(archive.namelist())
                self.assertIn(
                    "embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_edid.c",
                    names,
                )
                self.assertIn(
                    "embedded-video-ip-ps-zynq7000/Video/Lib/Inc/video_edid.h",
                    names,
                )
                ps_meta = json.loads(
                    archive.read("embedded-video-ip-ps-zynq7000/RELEASE-METADATA.json")
                )
                self.assertIn(
                    "embedded-video-ip-ps-zynq7000/Video/Lib/Src/video_edid.c",
                    ps_meta["package_files"],
                )


if __name__ == "__main__":
    unittest.main()
