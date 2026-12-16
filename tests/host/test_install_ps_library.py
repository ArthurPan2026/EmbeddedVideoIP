from __future__ import annotations

import sys
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from install_ps_library import BEGIN, END, install  # noqa: E402


class InstallPsLibraryTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.app_src = Path(self.temp.name) / "app" / "src"
        self.app_src.mkdir(parents=True)
        self.config = self.app_src / "UserConfig.cmake"
        self.config.write_text(
            "set(USER_INCLUDE_DIRECTORIES)\nset(USER_COMPILE_SOURCES)\n",
            encoding="utf-8",
        )

    def test_install_is_versioned_and_idempotent(self) -> None:
        outputs = install(ROOT, self.app_src)
        self.assertEqual(len(outputs), 8)
        self.assertEqual((self.app_src/"Video/Lib/Src/video_modes.inc").read_bytes(),
                         (ROOT/"software/video_modes.inc").read_bytes())
        once = self.config.read_text(encoding="utf-8")
        self.assertEqual(once.count(BEGIN), 1)
        self.assertEqual(once.count(END), 1)
        self.assertIn("list(APPEND USER_INCLUDE_DIRECTORIES", once)
        self.assertIn("Video/Lib/Src/video_out.c", once)
        self.assertIn("Video/Lib/Src/video_edid.c", once)
        self.assertIn("Video/Lib/XilinxZynq7000/video_out_xilinx.c", once)
        self.assertIn("Video/Lib/Inc", once)
        self.assertEqual(
            (self.app_src / "Video/Lib/Inc/video_edid.h").read_bytes(),
            (ROOT / "software/video_edid.h").read_bytes(),
        )
        self.assertEqual(install(ROOT, self.app_src), outputs)
        self.assertEqual(self.config.read_text(encoding="utf-8"), once)
        self.assertEqual(
            (self.app_src / "Video/Lib/Src/video_out.c").read_bytes(),
            (ROOT / "software/video_out.c").read_bytes(),
        )
        self.assertEqual(
            (self.app_src / "Video/Lib/Src/video_edid.c").read_bytes(),
            (ROOT / "software/video_edid.c").read_bytes(),
        )

    def test_rejects_collision_before_modifying_config(self) -> None:
        target = self.app_src / "Video/Lib/Inc/video_out.h"
        target.parent.mkdir(parents=True)
        target.write_text("user-owned file\n", encoding="utf-8")
        before = self.config.read_bytes()
        with self.assertRaisesRegex(ValueError, "collision"):
            install(ROOT, self.app_src)
        self.assertEqual(self.config.read_bytes(), before)
        self.assertEqual(target.read_text(encoding="utf-8"), "user-owned file\n")

    def test_respects_complete_manual_configuration(self) -> None:
        original = '''set(USER_INCLUDE_DIRECTORIES
    "${CMAKE_CURRENT_SOURCE_DIR}/Video/Lib/Inc"
    "${CMAKE_CURRENT_SOURCE_DIR}/Video/Lib/XilinxZynq7000"
)
set(USER_COMPILE_SOURCES
    "Video/Lib/Src/video_out.c"
    "Video/Lib/Src/video_edid.c"
    "Video/Lib/XilinxZynq7000/video_out_xilinx.c"
)
'''
        self.config.write_text(original, encoding="utf-8")
        install(ROOT, self.app_src)
        self.assertEqual(self.config.read_text(encoding="utf-8"), original)
        self.assertTrue((self.app_src / "Video/Lib/Inc/video_out.h").is_file())
        self.assertTrue((self.app_src / "Video/Lib/Inc/video_edid.h").is_file())

    def test_completes_partial_manual_configuration(self) -> None:
        cmake_source_dir = chr(36) + "{CMAKE_CURRENT_SOURCE_DIR}"
        original = (
            f'list(APPEND USER_INCLUDE_DIRECTORIES "{cmake_source_dir}/Video/Lib/Inc")\n'
            'set(USER_COMPILE_SOURCES "user.c")\n'
        )
        self.config.write_text(original, encoding="utf-8")
        install(ROOT, self.app_src)
        updated = self.config.read_text(encoding="utf-8")
        self.assertIn('set(USER_COMPILE_SOURCES "user.c")', updated)
        self.assertIn("Video/Lib/XilinxZynq7000", updated)
        self.assertIn("Video/Lib/Src/video_edid.c", updated)
        self.assertEqual(updated.count("Video/Lib/Inc"), 1)
        self.assertEqual(updated.count("Video/Lib/Src/video_out.c"), 1)
        self.assertTrue((self.app_src / "Video/Lib/Src/video_out.c").is_file())

    def test_upgrades_legacy_marked_configuration_without_duplicates(self) -> None:
        cmake_source_dir = chr(36) + "{CMAKE_CURRENT_SOURCE_DIR}"
        original = f'''set(USER_INCLUDE_DIRECTORIES
    "{cmake_source_dir}/Video/Lib/Inc"
    "{cmake_source_dir}/Video/Lib/XilinxZynq7000"
)
set(USER_COMPILE_SOURCES
    "Video/Lib/Src/video_out.c"
    "Video/Lib/XilinxZynq7000/video_out_xilinx.c"
)
set(USER_LINK_DIRECTORIES user-owned-path)
# BEGIN EmbeddedVideoIP PS library
# version: 0.1.0-dev.3; paired PS library for the PL IP in ip_repo/.
list(APPEND USER_INCLUDE_DIRECTORIES
    "{cmake_source_dir}/Video/Lib/Inc"
    "{cmake_source_dir}/Video/Lib/XilinxZynq7000"
)
list(APPEND USER_COMPILE_SOURCES
    "Video/Lib/Src/video_out.c"
    "Video/Lib/XilinxZynq7000/video_out_xilinx.c"
)
# END EmbeddedVideoIP PS library
'''
        self.config.write_text(original, encoding="utf-8")
        outputs = install(ROOT, self.app_src)
        updated = self.config.read_text(encoding="utf-8")
        owned = updated.split(BEGIN, 1)[1].split(END, 1)[0]
        self.assertEqual(updated.count(BEGIN), 1)
        self.assertEqual(updated.count(END), 1)
        self.assertIn('set(USER_LINK_DIRECTORIES user-owned-path)', updated)
        self.assertEqual(updated.count("Video/Lib/Inc"), 1)
        self.assertEqual(updated.count("Video/Lib/XilinxZynq7000"), 2)
        self.assertEqual(updated.count("Video/Lib/Src/video_out.c"), 1)
        self.assertEqual(updated.count("Video/Lib/XilinxZynq7000/video_out_xilinx.c"), 1)
        self.assertEqual(updated.count("Video/Lib/Src/video_edid.c"), 1)
        self.assertIn("Video/Lib/Src/video_edid.c", owned)
        self.assertNotIn("Video/Lib/Src/video_out.c", owned)
        self.assertNotIn("USER_INCLUDE_DIRECTORIES", owned)
        self.assertEqual(
            (self.app_src / "Video/Lib/Src/video_edid.c").read_bytes(),
            (ROOT / "software/video_edid.c").read_bytes(),
        )
        self.assertEqual(install(ROOT, self.app_src), outputs)
        self.assertEqual(self.config.read_text(encoding="utf-8"), updated)

if __name__ == "__main__":
    unittest.main()
