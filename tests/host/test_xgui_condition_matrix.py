from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[2]
XGUI_TCL = ROOT / "ip/video_pipeline_1_0/xgui/embedded_video_ip_top_v1_0.tcl"
PACKAGE_TCL = ROOT / "tools/package_composite_ip.tcl"
EXAMPLE_ROOT = ROOT / "examples/vivado/zybo_z7_20/EmbeddedVideoIP_Zybo_Z7_20_GUI_1_1_0"
EXAMPLE_XGUI_TCL = EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip/xgui/embedded_video_ip_top_v1_0.tcl"
EXAMPLE_COMPONENT_XML = EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip/component.xml"
EXAMPLE_PACKAGE_METADATA = EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip/PACKAGE_METADATA.json"
EXAMPLE_XCI = EXAMPLE_ROOT / (
    "EmbeddedVideoIP_Zybo_Z7_20_GUI_1_1_0.srcs/sources_1/bd/"
    "embedded_video_ip_gui_example/ip/"
    "embedded_video_ip_gui_example_embedded_video_ip_0_0/"
    "embedded_video_ip_gui_example_embedded_video_ip_0_0.xci"
)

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
  if {$name eq "enabled" && $value ne "true" && $value ne "false"} {
    error "enabled must use canonical true/false values, got '$value'"
  }
  set ::mock($object,$name) $value
}

proc check {condition label} {
  if {![uplevel 1 [list expr $condition]]} {
    error "$label failed"
  }
}

set supported_rates {32000 44100 48000 88200 96000 176400 192000}
for {set m 0} {$m < 512} {incr m} {
  set mock(mask,value) $m
  check {[validate_PARAM_VALUE.SUPPORTED_VICS mask] eq [expr {$m & 1 ? "true" : "false"}]} "validity $m"
  if {!($m & 1)} {continue}
  set w 0
  set h 0
  set i 0
  foreach x {640 1280 1920 1920 720 720 720 720 1280} y {480 720 1080 1080 480 480 576 576 720} {
    if {$m & (1 << $i)} {set w [expr {max($x,$w)}]
                         set h [expr {max($y,$h)}]}
    incr i
  }
  check {[_evip_derived_width mask] == $w && [_evip_derived_height mask] == $h} "geometry $m"
}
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

  update_PARAM_VALUE.MAX_INPUT_WIDTH width mask
  update_PARAM_VALUE.MAX_INPUT_HEIGHT height mask

  set expected_width [expr {(($state & 6) != 0) ? 1920 : (($state & 1) ? 1280 : 640)}]
  set expected_height [expr {(($state & 6) != 0) ? 1080 : (($state & 1) ? 720 : 480)}]
  set expected_mask [expr {1 | (($state & 1) ? 2 : 0) |
                           (($state & 2) ? 4 : 0) |
                           (($state & 4) ? 8 : 0)}]
  set mock(mask,value) $expected_mask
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

            update_PARAM_VALUE.MAX_INPUT_WIDTH width mask
            update_PARAM_VALUE.MAX_INPUT_HEIGHT height mask
            update_PARAM_VALUE.ENABLE_HDMI_AUDIO audio dvi
            update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ sample_rate audio dvi
            update_PARAM_VALUE.COLORIMETRY colorimetry dvi
            update_PARAM_VALUE.YCC_RANGE ycc_range dvi

            check {[get_property value width] == $expected_width} "derived input width state=$state dvi=$dvi audio=$audio"
            check {[get_property value height] == $expected_height} "derived input height state=$state dvi=$dvi audio=$audio"
            check {[validate_PARAM_VALUE.SUPPORTED_VICS mask]} "derived mode mask state=$state"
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

            set effective_audio [expr {$audio && !$dvi}]
            check {[get_property value audio] == $audio} "DVI-only preserves the HDMI audio choice dvi=$dvi audio=$audio"
            set expected_audio_enabled [expr {$dvi ? "false" : "true"}]
            set expected_sample_rate_enabled [expr {$effective_audio ? "true" : "false"}]
            check {[get_property enabled audio] eq $expected_audio_enabled} "audio checkbox editability dvi=$dvi audio=$audio"
            check {[get_property enabled sample_rate] eq $expected_sample_rate_enabled} "sample-rate dependency dvi=$dvi audio=$audio"
            check {[get_property enabled colorimetry] eq $expected_audio_enabled} "colorimetry dependency dvi=$dvi"
            check {[get_property enabled ycc_range] eq $expected_audio_enabled} "YCbCr-range dependency dvi=$dvi"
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
    $primary_states != 32 || $full_combinations != 896} {
  error "unexpected XGUI matrix size"
}
puts "XGUI_CONDITION_MATRIX_PASS: modes=8 primary_states=$primary_states full_combinations=$full_combinations"
"""


TCL_INIT_GUI = r"""
source {@XGUI_TCL@}
array set mock {}

set mock(ENABLE_HDMI_AUDIO,value) 1
set mock(DVI_ONLY,value) 0

proc get_property {name object} {
  if {![info exists ::mock($object,$name)]} {
    error "missing mock property $name for $object"
  }
  return $::mock($object,$name)
}

proc set_property {name value object} {
  if {$name eq "enabled" && $value ne "true" && $value ne "false"} {
    error "enabled must use canonical true/false values, got '$value'"
  }
  set ::mock($object,$name) $value
}

namespace eval ipgui {
  variable static_count 0
  proc add_page {IPINST args} { return page }
  proc add_group {IPINST args} { return group }
  proc add_param {IPINST args} { return parameter }
  proc get_guiparamspec {name args} { return $name }
  proc get_modelparamspec {name args} { return model_$name }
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
set mock(MAX_INPUT_WIDTH,value) 640
set mock(MAX_INPUT_HEIGHT,value) 480
set mock(SUPPORTED_VICS,value) 1
set mock(ENABLE_1080P30,value) 0
set mock(ENABLE_1080P60,value) 0
set mock(model_MAX_INPUT_WIDTH,value) 0
set mock(model_MAX_INPUT_HEIGHT,value) 0
set mock(model_DVI_ONLY,value) 0
init_params test_ip MAX_INPUT_WIDTH MAX_INPUT_HEIGHT SUPPORTED_VICS ENABLE_HDMI_AUDIO DVI_ONLY AUDIO_SAMPLE_RATE_HZ COLORIMETRY YCC_RANGE
if {![get_property enabled AUDIO_SAMPLE_RATE_HZ] ||
    ![get_property enabled COLORIMETRY] ||
    ![get_property enabled YCC_RANGE]} {
  error "HDMI-capable default must enable audio rate and color controls"
}
set mock(DVI_ONLY,value) 1
update_PARAM_VALUE.ENABLE_HDMI_AUDIO ENABLE_HDMI_AUDIO DVI_ONLY
update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ AUDIO_SAMPLE_RATE_HZ ENABLE_HDMI_AUDIO DVI_ONLY
update_PARAM_VALUE.COLORIMETRY COLORIMETRY DVI_ONLY
update_PARAM_VALUE.YCC_RANGE YCC_RANGE DVI_ONLY
if {[get_property enabled AUDIO_SAMPLE_RATE_HZ] ||
    [get_property enabled ENABLE_HDMI_AUDIO] ||
    [get_property value ENABLE_HDMI_AUDIO] != 1 ||
    [get_property enabled COLORIMETRY] ||
    [get_property enabled YCC_RANGE]} {
  error "DVI-only must disable HDMI-only controls"
}
set mock(DVI_ONLY,value) 0
set mock(ENABLE_HDMI_AUDIO,value) 0
update_PARAM_VALUE.ENABLE_HDMI_AUDIO ENABLE_HDMI_AUDIO DVI_ONLY
update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ AUDIO_SAMPLE_RATE_HZ ENABLE_HDMI_AUDIO DVI_ONLY
update_PARAM_VALUE.COLORIMETRY COLORIMETRY DVI_ONLY
update_PARAM_VALUE.YCC_RANGE YCC_RANGE DVI_ONLY
if {[get_property enabled AUDIO_SAMPLE_RATE_HZ] ||
    ![get_property enabled ENABLE_HDMI_AUDIO] ||
    ![get_property enabled COLORIMETRY] ||
    ![get_property enabled YCC_RANGE]} {
  error "Audio-off HDMI builds should disable only the sample-rate control"
}
puts "XGUI_INIT_GUI_PASS: default_hdmi_audio=1 static_texts=$ipgui::static_count"
"""


class XguiConditionMatrixTests(unittest.TestCase):
    def test_package_default_is_hdmi_audio_capable(self) -> None:
        package_tcl = PACKAGE_TCL.read_text(encoding="utf-8")
        self.assertRegex(package_tcl, r"(?m)^\s*ENABLE_HDMI_AUDIO\s+1\s*$")
        self.assertRegex(package_tcl, r"(?m)^\s*DVI_ONLY\s+0\s*$")
        xgui_tcl = XGUI_TCL.read_text(encoding="utf-8")
        self.assertIn(
            "proc update_PARAM_VALUE.ENABLE_HDMI_AUDIO {PARAM_VALUE.ENABLE_HDMI_AUDIO PARAM_VALUE.DVI_ONLY}",
            xgui_tcl,
        )
        self.assertIn(
            "proc update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ {PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ PARAM_VALUE.ENABLE_HDMI_AUDIO PARAM_VALUE.DVI_ONLY}",
            xgui_tcl,
        )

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
            "XGUI_CONDITION_MATRIX_PASS: modes=8 primary_states=32 full_combinations=896",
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
        self.assertIn("XGUI_INIT_GUI_PASS: default_hdmi_audio=1 static_texts=3", result.stdout)

    def test_openable_example_uses_fixed_xgui_and_matching_ipxact_checksum(self) -> None:
        self.assertTrue(EXAMPLE_XGUI_TCL.is_file())
        self.assertTrue(EXAMPLE_COMPONENT_XML.is_file())
        self.assertTrue(EXAMPLE_PACKAGE_METADATA.is_file())
        self.assertTrue(EXAMPLE_XCI.is_file())
        component_text = EXAMPLE_COMPONENT_XML.read_text(encoding="utf-8")
        self.assertIn("https://github.com/ArthurPan2026/EmbeddedVideoIP", component_text)
        self.assertIn("BUSIF_ENABLEMENT.s_axis_audio_pcm", component_text)
        self.assertIn("BUSIF_ENABLEMENT.audio_pcm_clk", component_text)
        xgui_text = EXAMPLE_XGUI_TCL.read_text(encoding="utf-8")
        for callback in (
            "update_PARAM_VALUE.ENABLE_HDMI_AUDIO",
            "update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ",
            "update_PARAM_VALUE.COLORIMETRY",
            "update_PARAM_VALUE.YCC_RANGE",
        ):
            self.assertIn(f"proc {callback}", xgui_text)
        metadata = json.loads(EXAMPLE_PACKAGE_METADATA.read_text(encoding="utf-8"))
        for relative in (
            "component.xml",
            "xgui/embedded_video_ip_top_v1_0.tcl",
        ):
            actual = hashlib.sha256(
                (EXAMPLE_ROOT / "ip_repo/panfpga/embedded_video_ip" / relative).read_bytes()
            ).hexdigest()
            self.assertEqual(metadata["package"]["files"][relative], actual)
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
        xci_text = EXAMPLE_XCI.read_text(encoding="utf-8")
        xci = json.loads(xci_text)["ip_inst"]
        self.assertEqual(xci["ip_revision"], "4")
        self.assertEqual(
            xci["parameters"]["runtime_parameters"]["IPREVISION"][0]["value"],
            "4",
            "the serialized runtime revision must match coreRevision or Vivado locks the IP",
        )
        xci_parameters = xci["parameters"]["component_parameters"]
        for parameter_name in ("ENABLE_HDMI_AUDIO", "AUDIO_SAMPLE_RATE_HZ", "COLORIMETRY", "YCC_RANGE"):
            self.assertIs(
                xci_parameters[parameter_name][0].get("enabled"),
                True,
                f"the HDMI-capable example must initialize {parameter_name} as editable",
            )
        self.assertRegex(xci_text, r'"DVI_ONLY"\s*:\s*\[\s*\{\s*"value"\s*:\s*"0"')
        self.assertRegex(xci_text, r'"ENABLE_HDMI_AUDIO"\s*:\s*\[\s*\{\s*"value"\s*:\s*"1"')
        for parameter in ("ENABLE_HDMI_AUDIO", "AUDIO_SAMPLE_RATE_HZ", "COLORIMETRY", "YCC_RANGE"):
            self.assertRegex(xci_text, rf'"{parameter}"[^\n]*"enabled"\s*:\s*true')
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
            if "PARAM_VALUE.SUPPORTED_VICS" not in EXAMPLE_XGUI_TCL.read_text():
                script = script.replace("set mock(SUPPORTED_VICS,value) 1", "set mock(ENABLE_720P60,value) 0")
                script = script.replace("MAX_INPUT_HEIGHT SUPPORTED_VICS", "MAX_INPUT_HEIGHT ENABLE_720P60 ENABLE_1080P30 ENABLE_1080P60")
            script_path.write_text(script, encoding="utf-8")
            result = subprocess.run(
                [tclsh, str(script_path)],
                text=True,
                capture_output=True,
                cwd=ROOT,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("XGUI_INIT_GUI_PASS: default_hdmi_audio=1 static_texts=3", result.stdout)


if __name__ == "__main__":
    unittest.main()
