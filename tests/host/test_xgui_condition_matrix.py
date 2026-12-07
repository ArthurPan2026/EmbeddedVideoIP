from __future__ import annotations

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
XGUI_TCL = ROOT / "ip/video_pipeline_1_0/xgui/embedded_video_ip_top_v1_0.tcl"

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

set mode_states 0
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
  check {[get_property value width] == $expected_width} "derived input width state=$state"
  check {[get_property value height] == $expected_height} "derived input height state=$state"
  check {[_evip_derived_mode_mask enable720 enable1080p30 enable1080p60] == $expected_mask} "derived mode mask state=$state"
  check {![get_property enabled width] && ![get_property enabled height]} "read-only input limits state=$state"

  set mock(model_width,value) 0
  set mock(model_height,value) 0
  update_MODELPARAM_VALUE.MAX_INPUT_WIDTH model_width width
  update_MODELPARAM_VALUE.MAX_INPUT_HEIGHT model_height height
  check {[get_property value model_width] == $expected_width} "model width propagation state=$state"
  check {[get_property value model_height] == $expected_height} "model height propagation state=$state"
  incr mode_states
}

set dvi_audio_states 0
foreach dvi {0 1} {
  foreach audio {0 1} {
    set mock(dvi,value) $dvi
    set mock(audio,value) $audio
    set mock(audio,enabled) true
    update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ sample_rate audio dvi
    update_PARAM_VALUE.COLORIMETRY colorimetry dvi
    update_PARAM_VALUE.YCC_RANGE ycc_range dvi
    check {[get_property enabled audio]} "audio capability checkbox remains configurable dvi=$dvi audio=$audio"
    check {[get_property enabled sample_rate] == ($audio && !$dvi)} "sample-rate dependency dvi=$dvi audio=$audio"
    check {[get_property enabled colorimetry] == !$dvi} "colorimetry dependency dvi=$dvi"
    check {[get_property enabled ycc_range] == !$dvi} "YCbCr-range dependency dvi=$dvi"
    incr dvi_audio_states
  }
}

if {$mode_states != 8 || $dvi_audio_states != 4} {
  error "unexpected XGUI matrix size"
}
puts "XGUI_CONDITION_MATRIX_PASS: modes=$mode_states dvi_audio=$dvi_audio_states"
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
            "XGUI_CONDITION_MATRIX_PASS: modes=8 dvi_audio=4",
            result.stdout,
        )


if __name__ == "__main__":
    unittest.main()
