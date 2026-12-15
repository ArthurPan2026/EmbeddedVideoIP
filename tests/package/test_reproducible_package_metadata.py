from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ReproduciblePackageMetadataTests(unittest.TestCase):
    def test_metadata_is_stable_across_run_directories_and_vivado_timestamps(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory) / "project"
            source = project / "ip/video_pipeline_1_0/hdl/core.sv"
            source.parent.mkdir(parents=True)
            source.write_text("module core; endmodule\n", encoding="utf-8")
            package1 = project / "build/fpga-flow/runs/run-a/work/packages/ip_repo/ArthurPanFPGA/embedded_video_ip"
            (package1 / "src").mkdir(parents=True)
            (package1 / "src/core.sv").write_text(source.read_text(encoding="utf-8"), encoding="utf-8")
            (package1 / "component.xml").write_text(
                '<spirit:component xmlns:spirit="urn:spirit" xmlns:xilinx="urn:xilinx">'
                '<spirit:name>src/core.sv</spirit:name>'
                '<xilinx:coreCreationDateTime>2026-12-01T10:00:00Z</xilinx:coreCreationDateTime>'
                '</spirit:component>\n', encoding="utf-8"
            )
            package2 = project / "build/fpga-flow/runs/run-b/work/packages/ip_repo/ArthurPanFPGA/embedded_video_ip"
            package2.parent.mkdir(parents=True)
            shutil.copytree(package1, package2)
            component2 = package2 / "component.xml"
            component2.write_text(component2.read_text(encoding="utf-8").replace(
                "2026-12-01T10:00:00Z", "2026-12-02T19:45:00Z"), encoding="utf-8")
            env = os.environ | {"SOURCE_DATE_EPOCH": "315532800"}
            command = [sys.executable, str(ROOT / "tools/generate_package_metadata.py"),
                       "--root", str(project), "--vivado-version", "2025.2.1"]
            for package in (package1, package2):
                subprocess.run([*command, "--package", str(package)], check=True, env=env,
                               capture_output=True, text=True)
            metadata1 = json.loads((package1 / "PACKAGE_METADATA.json").read_text(encoding="utf-8"))
            metadata2 = json.loads((package2 / "PACKAGE_METADATA.json").read_text(encoding="utf-8"))
            self.assertEqual(metadata1, metadata2)
            self.assertEqual(metadata1["package"]["root"], "ip_repo/ArthurPanFPGA/embedded_video_ip")
            self.assertEqual((package1 / "component.xml").read_bytes(), (package2 / "component.xml").read_bytes())
            self.assertIn(b"1980-01-01T00:00:00Z", (package1 / "component.xml").read_bytes())


if __name__ == "__main__":
    unittest.main()
