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

proc assert_bool {actual expected label} {
  if {![string is boolean -strict $actual] || ![string is boolean -strict $expected]} {
    error "$label: got '$actual', expected $expected"
  }
  set actual [expr {$actual ? 1 : 0}]
  set expected [expr {$expected ? 1 : 0}]
  if {$actual != $expected} { error "$label: got '$actual', expected $expected" }
}

proc choice_value {kind code representation} {
  if {$representation eq "stored"} { return $code }
  switch -- $kind {
    bool {
      if {$code} { return On }
      return Off
    }
    source_mode - format_mode {
      if {$code} { return {Compile-Time Fixed} }
      return {Runtime AXI-Lite}
    }
    fixed_source {
      return [lindex [list {BRAM RGB565} {HLS AXI4-Stream} {VDMA MM2S}] $code]
    }
    color_mode {
      if {$code} { return {YCbCr 4:4:4} }
      return RGB
    }
    default { error "unknown mock choice kind: $kind" }
  }
}

set state_count 0
set validation_count 0
foreach representation {display stored} {
  for {set bram_on 0} {$bram_on <= 1} {incr bram_on} {
    for {set hls_on 0} {$hls_on <= 1} {incr hls_on} {
      for {set vdma_on 0} {$vdma_on <= 1} {incr vdma_on} {
        for {set source_policy 0} {$source_policy <= 1} {incr source_policy} {
          for {set fixed_input 0} {$fixed_input <= 2} {incr fixed_input} {
            for {set format_policy 0} {$format_policy <= 1} {incr format_policy} {
              for {set audio_on 0} {$audio_on <= 1} {incr audio_on} {
                for {set ycbcr_on 0} {$ycbcr_on <= 1} {incr ycbcr_on} {
                  for {set scaler_on 0} {$scaler_on <= 1} {incr scaler_on} {
                    set mock(audio,value) [choice_value bool $audio_on $representation]
                    set mock(output_color,value) [choice_value color_mode $ycbcr_on $representation]
                    set mock(bram,value) [choice_value bool $bram_on $representation]
                    set mock(hls,value) [choice_value bool $hls_on $representation]
                    set mock(vdma,value) [choice_value bool $vdma_on $representation]
                    set mock(source_mode,value) [choice_value source_mode $source_policy $representation]
                    set mock(fixed_source,value) [choice_value fixed_source $fixed_input $representation]
                    set mock(format_mode,value) [choice_value format_mode $format_policy $representation]
                    set mock(scaler,value) [choice_value bool $scaler_on $representation]
                    set mock(audio_rate,value) 48000
                    set mock(colorimetry,value) 0
                    set mock(ycc_range,value) 0
                    set mock(scaler_width,value) 1280
                    set mock(scaler_height,value) 720
                    set mock(line_buffer,value) 0
                    set mock(fixed_format,value) 2

                    init_params instance audio_rate audio colorimetry output_color ycc_range \
                      fixed_source source_mode scaler_width scaler scaler_height line_buffer \
                      fixed_format format_mode hls vdma

                    assert_bool $mock(audio_rate,enabled) $audio_on "audio-rate state"
                    assert_bool $mock(colorimetry,enabled) $ycbcr_on "colorimetry state"
                    assert_bool $mock(ycc_range,enabled) $ycbcr_on "YCC-range state"
                    assert_bool $mock(fixed_source,enabled) $source_policy "fixed-source state"
                    set expected_format_select [expr {!($source_policy && ($fixed_input == 0))}]
                    assert_bool $mock(format_mode,enabled) $expected_format_select "format-selection state"
                    assert_bool $mock(scaler_width,enabled) $scaler_on "scaler-width state"
                    assert_bool $mock(scaler_height,enabled) $scaler_on "scaler-height state"
                    assert_bool $mock(line_buffer,enabled) $scaler_on "line-buffer state"
                    set expected_fixed_format [expr {$format_policy && ($hls_on || $vdma_on) && !($source_policy && ($fixed_input == 0))}]
                    assert_bool $mock(fixed_format,enabled) $expected_fixed_format "fixed-format state"
                    incr state_count

                    if {$format_policy == 0 && $audio_on == 0 && $ycbcr_on == 0 && $scaler_on == 0} {
                      set actual_valid [validate_PARAM_VALUE.ENABLE_BRAM_SOURCE bram hls vdma source_mode fixed_source]
                      set any_source [expr {$bram_on || $hls_on || $vdma_on}]
                      set fixed_source_available [expr {($fixed_input == 0 && $bram_on) || ($fixed_input == 1 && $hls_on) || ($fixed_input == 2 && $vdma_on)}]
                      set expected_valid [expr {$any_source && (!$source_policy || $fixed_source_available)}]
                      assert_bool $actual_valid $expected_valid "source-validation state"
                      incr validation_count
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

if {$state_count != 1536} { error "expected 1536 parameter states, got $state_count" }
if {$validation_count != 96} { error "expected 96 source-validation states, got $validation_count" }
puts "XGUI_CONDITION_MATRIX_PASS: states=$state_count source_validation=$validation_count"
"""


class XguiConditionMatrixTests(unittest.TestCase):
    def test_every_controller_combination_in_display_and_stored_forms(self) -> None:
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
        self.assertIn("XGUI_CONDITION_MATRIX_PASS: states=1536 source_validation=96", result.stdout)


if __name__ == "__main__":
    unittest.main()
