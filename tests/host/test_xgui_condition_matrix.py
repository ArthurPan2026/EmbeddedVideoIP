from __future__ import annotations

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[2]
XGUI_TCL = ROOT / "ip/video_pipeline_1_0/xgui/embedded_video_ip_top_v1_0.tcl"
EXAMPLE_ROOT = ROOT / "examples/vivado/zybo_z7_20/EmbeddedVideoIP_Zybo_Z7_20_GUI_1_1_0"
EXAMPLE_XGUI_TCL = EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip/xgui/embedded_video_ip_top_v1_0.tcl"
EXAMPLE_COMPONENT_XML = EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip/component.xml"

TCL_MATRIX = r"""
source {@XGUI_TCL@}
array set mock {}

proc get_property {name object} {
  if {![info exists ::mock($object,$name)]} {
    error "missing mock property $name for $object"
  }
  return $::mock($object,$name)
}

proc set_property {name value object} {
  set ::mock($object,$name) $value
}

proc check {condition label} {
  if {![uplevel 1 [list expr $condition]]} {
    error "$label failed"
  }
}

set supported_rates {32000 44100 48000 96000 192000}
set mode_masks {}
set primary_states 0
set full_combinations 0
for {set state 0} {$state < 8} {incr state} {
  set e720 [expr {($state & 1) != 0}]
  set e1080p30 [expr {($state & 2) != 0}]
  set e1080p60 [expr {($state & 4) != 0}]
  set mock(enable720,value) $e720
  set mock(enable1080p30,value) $e1080p30
  set mock(enable1080p60,value) $e1080p60

  update_PARAM_VALUE.MAX_INPUT_WIDTH width enable720 enable1080p30 enable1080p60
  update_PARAM_VALUE.MAX_INPUT_HEIGHT height enable720 enable1080p30 enable1080p60

  set expected_width [expr {(($state & 6) != 0) ? 1920 : (($state & 1) ? 1280 : 640)}]
  set expected_height [expr {(($state & 6) != 0) ? 1080 : (($state & 1) ? 720 : 480)}]
  set expected_mask [expr {1 | (($state & 1) ? 2 : 0) |
                           (($state & 2) ? 4 : 0) |
                           (($state & 4) ? 8 : 0)}]
  lappend mode_masks $expected_mask

  foreach dvi {0 1} {
    foreach audio {0 1} {
      incr primary_states
      foreach rate $supported_rates {
        foreach color {0 1} {
          foreach ycc_range {0 1} {
            set mock(enable720,value) $e720
            set mock(enable1080p30,value) $e1080p30
            set mock(enable1080p60,value) $e1080p60
            set mock(dvi,value) $dvi
            set mock(audio,value) $audio
            set mock(audio,enabled) true
            set mock(sample_rate,value) $rate
            set mock(colorimetry,value) $color
            set mock(ycc_range,value) $ycc_range

            update_PARAM_VALUE.MAX_INPUT_WIDTH width enable720 enable1080p30 enable1080p60
            update_PARAM_VALUE.MAX_INPUT_HEIGHT height enable720 enable1080p30 enable1080p60
            update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ sample_rate audio dvi
            update_PARAM_VALUE.COLORIMETRY colorimetry dvi
            update_PARAM_VALUE.YCC_RANGE ycc_range dvi

            check {[get_property value width] == $expected_width} "derived input width state=$state dvi=$dvi audio=$audio"
            check {[get_property value height] == $expected_height} "derived input height state=$state dvi=$dvi audio=$audio"
            check {[_evip_derived_mode_mask enable720 enable1080p30 enable1080p60] == $expected_mask} "derived mode mask state=$state"
            check {![get_property enabled width] && ![get_property enabled height]} "read-only input limits state=$state"

            set mock(model_width,value) 0
            set mock(model_height,value) 0
            set mock(model_dvi,value) -1
            update_MODELPARAM_VALUE.MAX_INPUT_WIDTH model_width width
            update_MODELPARAM_VALUE.MAX_INPUT_HEIGHT model_height height
            update_MODELPARAM_VALUE.DVI_ONLY model_dvi dvi
            check {[get_property value model_width] == $expected_width} "model width propagation state=$state"
            check {[get_property value model_height] == $expected_height} "model height propagation state=$state"
            check {[get_property value model_dvi] == $dvi} "DVI-only model propagation dvi=$dvi"

            check {[get_property enabled audio] eq "true"} "audio capability checkbox remains configurable dvi=$dvi audio=$audio"
            check {[get_property enabled sample_rate] == ($audio && !$dvi)} "sample-rate dependency dvi=$dvi audio=$audio"
            check {[get_property enabled colorimetry] == !$dvi} "colorimetry dependency dvi=$dvi"
            check {[get_property enabled ycc_range] == !$dvi} "YCbCr-range dependency dvi=$dvi"
            check {[get_property value sample_rate] == $rate} "sample-rate value preservation rate=$rate dvi=$dvi audio=$audio"
            check {[get_property value colorimetry] == $color} "colorimetry value preservation color=$color"
            check {[get_property value ycc_range] == $ycc_range} "YCbCr-range value preservation range=$ycc_range"
            incr full_combinations
          }
        }
      }
    }
  }
}

if {[llength [lsort -unique $mode_masks]] != 8 ||
    $primary_states != 32 || $full_combinations != 640} {
  error "unexpected XGUI matrix size"
}
puts "XGUI_CONDITION_MATRIX_PASS: modes=8 primary_states=$primary_states full_combinations=$full_combinations"
"""


TCL_INIT_GUI = r"""
source {@XGUI_TCL@}
array set mock {}

proc set_property {name value object} {
  set ::mock($object,$name) $value
}

namespace eval ipgui {
  variable static_count 0
  proc add_page {IPINST args} { return page }
  proc add_group {IPINST args} { return group }
  proc add_param {IPINST args} { return parameter }
  proc add_static_text {IPINST args} {
    variable static_count
    set text_index [lsearch -exact $args -text]
    if {$text_index < 0 || $text_index + 1 >= [llength $args]} {
      error "add_static_text requires a non-empty -text argument"
    }
    if {[lindex $args [expr {$text_index + 1}]] eq ""} {
      error "add_static_text received an empty -text argument"
    }
    incr static_count
    return static_text_$static_count
  }
}

init_gui test_ip
if {$ipgui::static_count != 3} {
  error "expected 3 static texts, got $ipgui::static_count"
}
puts "XGUI_INIT_GUI_PASS: static_texts=$ipgui::static_count"
"""


class XguiConditionMatrixTests(unittest.TestCase):
    def test_mode_derivation_and_dvi_capability_dependencies(self) -> None:
        tclsh = shutil.which("tclsh")
        self.assertIsNotNone(tclsh, "tclsh is required to execute the XGUI callbacks")
        script = TCL_MATRIX.replace("@XGUI_TCL@", XGUI_TCL.as_posix())
        with tempfile.TemporaryDirectory(prefix="evip-xgui-matrix-") as temporary_dir:
            script_path = Path(temporary_dir) / "condition_matrix.tcl"
            script_path.write_text(script, encoding="utf-8")
            result = subprocess.run(
                [tclsh, str(script_path)],
                text=True,
                capture_output=True,
                cwd=ROOT,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn(
            "XGUI_CONDITION_MATRIX_PASS: modes=8 primary_states=32 full_combinations=640",
            result.stdout,
        )

    def test_init_gui_creates_every_static_text_with_text(self) -> None:
        tclsh = shutil.which("tclsh")
        self.assertIsNotNone(tclsh, "tclsh is required to execute the XGUI callbacks")
        script = TCL_INIT_GUI.replace("@XGUI_TCL@", XGUI_TCL.as_posix())
        with tempfile.TemporaryDirectory(prefix="evip-xgui-init-") as temporary_dir:
            script_path = Path(temporary_dir) / "init_gui.tcl"
            script_path.write_text(script, encoding="utf-8")
            result = subprocess.run(
                [tclsh, str(script_path)],
                text=True,
                capture_output=True,
                cwd=ROOT,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("XGUI_INIT_GUI_PASS: static_texts=3", result.stdout)

    def test_openable_example_uses_fixed_xgui_and_matching_ipxact_checksum(self) -> None:
        self.assertTrue(EXAMPLE_XGUI_TCL.is_file())
        self.assertTrue(EXAMPLE_COMPONENT_XML.is_file())
        root = ET.parse(EXAMPLE_COMPONENT_XML).getroot()
        expected_checksum = None
        for node in root.iter():
            if node.tag.rsplit("}", 1)[-1] != "file":
                continue
            children = {child.tag.rsplit("}", 1)[-1]: child.text for child in node}
            if children.get("name") != "xgui/embedded_video_ip_top_v1_0.tcl":
                continue
            expected_checksum = next(
                (value for child in node
                 if child.tag.rsplit("}", 1)[-1] == "userFileType"
                 for value in [child.text]
                 if value and value.startswith("CHECKSUM_")),
                None,
            )
            break
        self.assertIsNotNone(expected_checksum, "example IP-XACT must checksum its XGUI Tcl")
        tclsh = shutil.which("tclsh")
        self.assertIsNotNone(tclsh, "tclsh is required to execute the XGUI init procedure")
        with tempfile.TemporaryDirectory(prefix="evip-example-xgui-") as temporary_dir:
            temporary = Path(temporary_dir)
            checksum_path = temporary / "xgui_checksum.tcl"
            checksum_path.write_text(
                'set fd [open [lindex $argv 0] r]\n'
                'set data [read $fd]\n'
                'close $fd\n'
                'puts [format "CHECKSUM_%08x" [zlib crc32 $data]]\n',
                encoding="utf-8",
            )
            checksum = subprocess.run(
                [tclsh, str(checksum_path), str(EXAMPLE_XGUI_TCL)],
                text=True,
                capture_output=True,
                cwd=ROOT,
                check=False,
            )
            self.assertEqual(checksum.returncode, 0, checksum.stdout + checksum.stderr)
            self.assertEqual(checksum.stdout.strip(), expected_checksum)

            script_path = temporary / "example_init_gui.tcl"
            script = TCL_INIT_GUI.replace("@XGUI_TCL@", EXAMPLE_XGUI_TCL.as_posix())
            script_path.write_text(script, encoding="utf-8")
            result = subprocess.run(
                [tclsh, str(script_path)],
                text=True,
                capture_output=True,
                cwd=ROOT,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("XGUI_INIT_GUI_PASS: static_texts=3", result.stdout)


if __name__ == "__main__":
    unittest.main()
