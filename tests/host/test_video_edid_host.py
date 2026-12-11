from __future__ import annotations

from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class VideoEdidHostTests(unittest.TestCase):
    def test_connection_policy(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            binary = Path(directory) / "test_video_out"
            subprocess.run(
                ["gcc", "-std=c99", "-Wall", "-Wextra", "-Werror", "-pedantic",
                 f"-I{ROOT / 'software'}", str(ROOT / "software/video_edid.c"),
                 str(ROOT / "software/video_out.c"), str(ROOT / "tests/host/test_video_out.c"),
                 "-o", str(binary)],
                check=True,
                cwd=ROOT,
            )
            result = subprocess.run([str(binary)], capture_output=True, text=True, cwd=ROOT)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn("VIDEO_OUT_HOST_TEST_PASS", result.stdout)

    def test_portable_edid_api(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            binary = Path(directory) / "test_video_edid"
            subprocess.run(
                [
                    "gcc",
                    "-std=c99",
                    "-Wall",
                    "-Wextra",
                    "-Werror",
                    "-pedantic",
                    f"-I{ROOT / 'software'}",
                    str(ROOT / "software/video_edid.c"),
                    str(ROOT / "tests/host/test_video_edid.c"),
                    "-o",
                    str(binary),
                ],
                check=True,
                cwd=ROOT,
            )
            result = subprocess.run(
                [str(binary)],
                capture_output=True,
                text=True,
                cwd=ROOT,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn("VIDEO_EDID_HOST_TEST_PASS", result.stdout)


if __name__ == "__main__":
    unittest.main()
