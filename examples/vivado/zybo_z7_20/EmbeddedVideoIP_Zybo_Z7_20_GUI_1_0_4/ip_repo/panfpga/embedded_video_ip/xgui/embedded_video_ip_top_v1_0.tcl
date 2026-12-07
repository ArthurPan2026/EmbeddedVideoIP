# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "AUDIO_SAMPLE_RATE_HZ" -parent ${Page_0}
  ipgui::add_param $IPINST -name "AXI_ADDR_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "BRAM_ADDR_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "COLORIMETRY" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ENABLE_BRAM_SOURCE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ENABLE_HDMI_AUDIO" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ENABLE_HLS_SOURCE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ENABLE_SCALER" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ENABLE_VDMA_SOURCE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "FIXED_FORMAT" -parent ${Page_0}
  ipgui::add_param $IPINST -name "FIXED_SOURCE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "FORMAT_SELECT_MODE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "LINE_BUFFER_IMPLEMENTATION" -parent ${Page_0}
  ipgui::add_param $IPINST -name "MAX_INPUT_HEIGHT" -parent ${Page_0}
  ipgui::add_param $IPINST -name "MAX_INPUT_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "MAX_SCALER_INPUT_HEIGHT" -parent ${Page_0}
  ipgui::add_param $IPINST -name "MAX_SCALER_INPUT_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "OUTPUT_COLOR_DEPTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "OUTPUT_COLOR_MODE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "SOURCE_SELECT_MODE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "YCC_RANGE" -parent ${Page_0}


}

proc update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ { PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ } {
	# Procedure called to update AUDIO_SAMPLE_RATE_HZ when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ { PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ } {
	# Procedure called to validate AUDIO_SAMPLE_RATE_HZ
	return true
}

proc update_PARAM_VALUE.AXI_ADDR_WIDTH { PARAM_VALUE.AXI_ADDR_WIDTH } {
	# Procedure called to update AXI_ADDR_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.AXI_ADDR_WIDTH { PARAM_VALUE.AXI_ADDR_WIDTH } {
	# Procedure called to validate AXI_ADDR_WIDTH
	return true
}

proc update_PARAM_VALUE.BRAM_ADDR_WIDTH { PARAM_VALUE.BRAM_ADDR_WIDTH } {
	# Procedure called to update BRAM_ADDR_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.BRAM_ADDR_WIDTH { PARAM_VALUE.BRAM_ADDR_WIDTH } {
	# Procedure called to validate BRAM_ADDR_WIDTH
	return true
}

proc update_PARAM_VALUE.COLORIMETRY { PARAM_VALUE.COLORIMETRY } {
	# Procedure called to update COLORIMETRY when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.COLORIMETRY { PARAM_VALUE.COLORIMETRY } {
	# Procedure called to validate COLORIMETRY
	return true
}

proc update_PARAM_VALUE.ENABLE_BRAM_SOURCE { PARAM_VALUE.ENABLE_BRAM_SOURCE } {
	# Procedure called to update ENABLE_BRAM_SOURCE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ENABLE_BRAM_SOURCE { PARAM_VALUE.ENABLE_BRAM_SOURCE } {
	# Procedure called to validate ENABLE_BRAM_SOURCE
	return true
}

proc update_PARAM_VALUE.ENABLE_HDMI_AUDIO { PARAM_VALUE.ENABLE_HDMI_AUDIO } {
	# Procedure called to update ENABLE_HDMI_AUDIO when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ENABLE_HDMI_AUDIO { PARAM_VALUE.ENABLE_HDMI_AUDIO } {
	# Procedure called to validate ENABLE_HDMI_AUDIO
	return true
}

proc update_PARAM_VALUE.ENABLE_HLS_SOURCE { PARAM_VALUE.ENABLE_HLS_SOURCE } {
	# Procedure called to update ENABLE_HLS_SOURCE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ENABLE_HLS_SOURCE { PARAM_VALUE.ENABLE_HLS_SOURCE } {
	# Procedure called to validate ENABLE_HLS_SOURCE
	return true
}

proc update_PARAM_VALUE.ENABLE_SCALER { PARAM_VALUE.ENABLE_SCALER } {
	# Procedure called to update ENABLE_SCALER when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ENABLE_SCALER { PARAM_VALUE.ENABLE_SCALER } {
	# Procedure called to validate ENABLE_SCALER
	return true
}

proc update_PARAM_VALUE.ENABLE_VDMA_SOURCE { PARAM_VALUE.ENABLE_VDMA_SOURCE } {
	# Procedure called to update ENABLE_VDMA_SOURCE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ENABLE_VDMA_SOURCE { PARAM_VALUE.ENABLE_VDMA_SOURCE } {
	# Procedure called to validate ENABLE_VDMA_SOURCE
	return true
}

proc update_PARAM_VALUE.FIXED_FORMAT { PARAM_VALUE.FIXED_FORMAT } {
	# Procedure called to update FIXED_FORMAT when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.FIXED_FORMAT { PARAM_VALUE.FIXED_FORMAT } {
	# Procedure called to validate FIXED_FORMAT
	return true
}

proc update_PARAM_VALUE.FIXED_SOURCE { PARAM_VALUE.FIXED_SOURCE } {
	# Procedure called to update FIXED_SOURCE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.FIXED_SOURCE { PARAM_VALUE.FIXED_SOURCE } {
	# Procedure called to validate FIXED_SOURCE
	return true
}

proc update_PARAM_VALUE.FORMAT_SELECT_MODE { PARAM_VALUE.FORMAT_SELECT_MODE } {
	# Procedure called to update FORMAT_SELECT_MODE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.FORMAT_SELECT_MODE { PARAM_VALUE.FORMAT_SELECT_MODE } {
	# Procedure called to validate FORMAT_SELECT_MODE
	return true
}

proc update_PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION { PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION } {
	# Procedure called to update LINE_BUFFER_IMPLEMENTATION when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION { PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION } {
	# Procedure called to validate LINE_BUFFER_IMPLEMENTATION
	return true
}

proc update_PARAM_VALUE.MAX_INPUT_HEIGHT { PARAM_VALUE.MAX_INPUT_HEIGHT } {
	# Procedure called to update MAX_INPUT_HEIGHT when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.MAX_INPUT_HEIGHT { PARAM_VALUE.MAX_INPUT_HEIGHT } {
	# Procedure called to validate MAX_INPUT_HEIGHT
	return true
}

proc update_PARAM_VALUE.MAX_INPUT_WIDTH { PARAM_VALUE.MAX_INPUT_WIDTH } {
	# Procedure called to update MAX_INPUT_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.MAX_INPUT_WIDTH { PARAM_VALUE.MAX_INPUT_WIDTH } {
	# Procedure called to validate MAX_INPUT_WIDTH
	return true
}

proc update_PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT { PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT } {
	# Procedure called to update MAX_SCALER_INPUT_HEIGHT when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT { PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT } {
	# Procedure called to validate MAX_SCALER_INPUT_HEIGHT
	return true
}

proc update_PARAM_VALUE.MAX_SCALER_INPUT_WIDTH { PARAM_VALUE.MAX_SCALER_INPUT_WIDTH } {
	# Procedure called to update MAX_SCALER_INPUT_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.MAX_SCALER_INPUT_WIDTH { PARAM_VALUE.MAX_SCALER_INPUT_WIDTH } {
	# Procedure called to validate MAX_SCALER_INPUT_WIDTH
	return true
}

proc update_PARAM_VALUE.OUTPUT_COLOR_DEPTH { PARAM_VALUE.OUTPUT_COLOR_DEPTH } {
	# Procedure called to update OUTPUT_COLOR_DEPTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.OUTPUT_COLOR_DEPTH { PARAM_VALUE.OUTPUT_COLOR_DEPTH } {
	# Procedure called to validate OUTPUT_COLOR_DEPTH
	return true
}

proc update_PARAM_VALUE.OUTPUT_COLOR_MODE { PARAM_VALUE.OUTPUT_COLOR_MODE } {
	# Procedure called to update OUTPUT_COLOR_MODE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.OUTPUT_COLOR_MODE { PARAM_VALUE.OUTPUT_COLOR_MODE } {
	# Procedure called to validate OUTPUT_COLOR_MODE
	return true
}

proc update_PARAM_VALUE.SOURCE_SELECT_MODE { PARAM_VALUE.SOURCE_SELECT_MODE } {
	# Procedure called to update SOURCE_SELECT_MODE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.SOURCE_SELECT_MODE { PARAM_VALUE.SOURCE_SELECT_MODE } {
	# Procedure called to validate SOURCE_SELECT_MODE
	return true
}

proc update_PARAM_VALUE.YCC_RANGE { PARAM_VALUE.YCC_RANGE } {
	# Procedure called to update YCC_RANGE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.YCC_RANGE { PARAM_VALUE.YCC_RANGE } {
	# Procedure called to validate YCC_RANGE
	return true
}


proc update_MODELPARAM_VALUE.MAX_INPUT_WIDTH { MODELPARAM_VALUE.MAX_INPUT_WIDTH PARAM_VALUE.MAX_INPUT_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.MAX_INPUT_WIDTH}] ${MODELPARAM_VALUE.MAX_INPUT_WIDTH}
}

proc update_MODELPARAM_VALUE.MAX_INPUT_HEIGHT { MODELPARAM_VALUE.MAX_INPUT_HEIGHT PARAM_VALUE.MAX_INPUT_HEIGHT } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.MAX_INPUT_HEIGHT}] ${MODELPARAM_VALUE.MAX_INPUT_HEIGHT}
}

proc update_MODELPARAM_VALUE.BRAM_ADDR_WIDTH { MODELPARAM_VALUE.BRAM_ADDR_WIDTH PARAM_VALUE.BRAM_ADDR_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.BRAM_ADDR_WIDTH}] ${MODELPARAM_VALUE.BRAM_ADDR_WIDTH}
}

proc update_MODELPARAM_VALUE.AXI_ADDR_WIDTH { MODELPARAM_VALUE.AXI_ADDR_WIDTH PARAM_VALUE.AXI_ADDR_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.AXI_ADDR_WIDTH}] ${MODELPARAM_VALUE.AXI_ADDR_WIDTH}
}

proc update_MODELPARAM_VALUE.ENABLE_BRAM_SOURCE { MODELPARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_BRAM_SOURCE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ENABLE_BRAM_SOURCE}] ${MODELPARAM_VALUE.ENABLE_BRAM_SOURCE}
}

proc update_MODELPARAM_VALUE.ENABLE_HLS_SOURCE { MODELPARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ENABLE_HLS_SOURCE}] ${MODELPARAM_VALUE.ENABLE_HLS_SOURCE}
}

proc update_MODELPARAM_VALUE.ENABLE_VDMA_SOURCE { MODELPARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ENABLE_VDMA_SOURCE}] ${MODELPARAM_VALUE.ENABLE_VDMA_SOURCE}
}

proc update_MODELPARAM_VALUE.SOURCE_SELECT_MODE { MODELPARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.SOURCE_SELECT_MODE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.SOURCE_SELECT_MODE}] ${MODELPARAM_VALUE.SOURCE_SELECT_MODE}
}

proc update_MODELPARAM_VALUE.FIXED_SOURCE { MODELPARAM_VALUE.FIXED_SOURCE PARAM_VALUE.FIXED_SOURCE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.FIXED_SOURCE}] ${MODELPARAM_VALUE.FIXED_SOURCE}
}

proc update_MODELPARAM_VALUE.FORMAT_SELECT_MODE { MODELPARAM_VALUE.FORMAT_SELECT_MODE PARAM_VALUE.FORMAT_SELECT_MODE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.FORMAT_SELECT_MODE}] ${MODELPARAM_VALUE.FORMAT_SELECT_MODE}
}

proc update_MODELPARAM_VALUE.FIXED_FORMAT { MODELPARAM_VALUE.FIXED_FORMAT PARAM_VALUE.FIXED_FORMAT } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.FIXED_FORMAT}] ${MODELPARAM_VALUE.FIXED_FORMAT}
}

proc update_MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH { MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH PARAM_VALUE.MAX_SCALER_INPUT_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.MAX_SCALER_INPUT_WIDTH}] ${MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH}
}

proc update_MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT { MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT}] ${MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT}
}

proc update_MODELPARAM_VALUE.ENABLE_SCALER { MODELPARAM_VALUE.ENABLE_SCALER PARAM_VALUE.ENABLE_SCALER } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ENABLE_SCALER}] ${MODELPARAM_VALUE.ENABLE_SCALER}
}

proc update_MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION { MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION}] ${MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION}
}

proc update_MODELPARAM_VALUE.ENABLE_HDMI_AUDIO { MODELPARAM_VALUE.ENABLE_HDMI_AUDIO PARAM_VALUE.ENABLE_HDMI_AUDIO } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ENABLE_HDMI_AUDIO}] ${MODELPARAM_VALUE.ENABLE_HDMI_AUDIO}
}

proc update_MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ { MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ}] ${MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ}
}

proc update_MODELPARAM_VALUE.OUTPUT_COLOR_MODE { MODELPARAM_VALUE.OUTPUT_COLOR_MODE PARAM_VALUE.OUTPUT_COLOR_MODE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.OUTPUT_COLOR_MODE}] ${MODELPARAM_VALUE.OUTPUT_COLOR_MODE}
}

proc update_MODELPARAM_VALUE.COLORIMETRY { MODELPARAM_VALUE.COLORIMETRY PARAM_VALUE.COLORIMETRY } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.COLORIMETRY}] ${MODELPARAM_VALUE.COLORIMETRY}
}

proc update_MODELPARAM_VALUE.YCC_RANGE { MODELPARAM_VALUE.YCC_RANGE PARAM_VALUE.YCC_RANGE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.YCC_RANGE}] ${MODELPARAM_VALUE.YCC_RANGE}
}

proc update_MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH { MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH PARAM_VALUE.OUTPUT_COLOR_DEPTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.OUTPUT_COLOR_DEPTH}] ${MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH}
}


proc _evip_add_group {IPINST name parent display tooltip} {
  set group [ipgui::add_group $IPINST -name $name -parent $parent -layout vertical]
  set_property display_name $display $group
  set_property tooltip $tooltip $group
  return $group
}

proc _evip_add_param {IPINST name parent display tooltip widget} {
  set param [ipgui::add_param $IPINST -name $name -parent $parent]
  set_property display_name $display $param
  set_property tooltip $tooltip $param
  if {$widget ne ""} {
    set_property widget $widget $param
  }
  return $param
}

proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"

  set Page_Video [ipgui::add_page $IPINST -name "Video"]
  set Video_Sources [_evip_add_group $IPINST "video_sources" $Page_Video \
    "\u89c6\u9891\u6e90 / Video Sources" \
    "\u9009\u62e9\u6b64 IP \u4e2d\u4fdd\u7559\u7684\u89c6\u9891\u8f93\u5165\u901a\u8def\u3002\u81f3\u5c11\u4fdd\u7559\u4e00\u4e2a\u6e90\uff1b\u7f16\u8bd1\u671f\u56fa\u5b9a\u6e90\u65f6\uff0c\u56fa\u5b9a\u6e90\u5fc5\u987b\u5df2\u542f\u7528\u3002Keep at least one source enabled; a fixed source must be enabled."]
  _evip_add_param $IPINST ENABLE_BRAM_SOURCE $Video_Sources \
    "BRAM Source" \
    "\u542f\u7528 RGB565 BRAM \u5e27\u7f13\u5b58\u8f93\u5165\u3002Enable the BRAM RGB565 video path. Parameter: ENABLE_BRAM_SOURCE." checkBox
  _evip_add_param $IPINST ENABLE_HLS_SOURCE $Video_Sources \
    "HLS AXI4-Stream Source" \
    "\u542f\u7528 HLS AXI4-Stream \u89c6\u9891\u8f93\u5165\u3002Enable the HLS AXI4-Stream video path. Parameter: ENABLE_HLS_SOURCE." checkBox
  _evip_add_param $IPINST ENABLE_VDMA_SOURCE $Video_Sources \
    "VDMA MM2S Source" \
    "\u542f\u7528 VDMA MM2S \u89c6\u9891\u8f93\u5165\u3002Enable the VDMA MM2S video path. Parameter: ENABLE_VDMA_SOURCE." checkBox

  set Video_Limits [_evip_add_group $IPINST "video_limits" $Page_Video \
    "\u8f93\u5165\u5c3a\u5bf8 / Input Limits" \
    "\u58f0\u660e\u6b64 IP \u63a5\u53d7\u7684\u6700\u5927\u8f93\u5165\u753b\u9762\u5c3a\u5bf8\u3002\u5355\u4f4d\u4e3a\u50cf\u7d20\u3002"]
  _evip_add_param $IPINST MAX_INPUT_WIDTH $Video_Limits \
    "Max Input Width (px)" \
    "\u5f53\u524d\u53d1\u5e03\u914d\u7f6e\u652f\u6301 1 \u5230 1280 \u50cf\u7d20\u3002\u53c2\u6570\u540d\uff1aMAX_INPUT_WIDTH\u3002 Parameter: MAX_INPUT_WIDTH." textEdit
  _evip_add_param $IPINST MAX_INPUT_HEIGHT $Video_Limits \
    "Max Input Height (px)" \
    "\u5f53\u524d\u53d1\u5e03\u914d\u7f6e\u652f\u6301 1 \u5230 720 \u50cf\u7d20\u3002\u53c2\u6570\u540d\uff1aMAX_INPUT_HEIGHT\u3002 Parameter: MAX_INPUT_HEIGHT." textEdit

  set Video_Scaler [_evip_add_group $IPINST "video_scaler" $Page_Video \
    "\u7f29\u653e / Scaling" \
    "\u5173\u95ed\u540e\u4f7f\u7528\u5e27\u611f\u77e5\u76f4\u901a\u8def\u5f84\uff1b\u6253\u5f00\u540e\u4f7f\u7528\u6700\u8fd1\u90bb\u7f29\u653e\u5668\u3002"]
  _evip_add_param $IPINST ENABLE_SCALER $Video_Scaler \
    "Enable Scaler" \
    "\u542f\u7528\u6216\u5173\u95ed\u89c6\u9891\u7f29\u653e\u3002Disable the scaler for frame-aware pass-through. Parameter: ENABLE_SCALER." checkBox
  _evip_add_param $IPINST MAX_SCALER_INPUT_WIDTH $Video_Scaler \
    "Buffer Width (px)" \
    "\u7f29\u653e\u8def\u5f84\u5185\u90e8\u7f13\u5b58\u53ef\u5bb9\u7eb3\u7684\u6700\u5927\u8f93\u5165\u5bbd\u5ea6\uff1b\u53ef\u5c0f\u4e8e\u5916\u90e8\u8f93\u5165\u4e0a\u9650\u3002 Parameter: MAX_SCALER_INPUT_WIDTH." textEdit
  _evip_add_param $IPINST MAX_SCALER_INPUT_HEIGHT $Video_Scaler \
    "Buffer Height (px)" \
    "\u7f29\u653e\u8def\u5f84\u5185\u90e8\u7f13\u5b58\u53ef\u5bb9\u7eb3\u7684\u6700\u5927\u8f93\u5165\u9ad8\u5ea6\uff1b\u53ef\u5c0f\u4e8e\u5916\u90e8\u8f93\u5165\u4e0a\u9650\u3002 Parameter: MAX_SCALER_INPUT_HEIGHT." textEdit

  set Page_HDMI [ipgui::add_page $IPINST -name "HDMI Output"]
  set HDMI_Color [_evip_add_group $IPINST "hdmi_color" $Page_HDMI \
    "\u8272\u5f69\u683c\u5f0f / Color Output" \
    "\u9009\u62e9 HDMI \u8f93\u51fa\u50cf\u7d20\u683c\u5f0f\u548c YCbCr \u8272\u5f69\u5143\u6570\u636e\u3002\u5f53\u524d\u53d1\u9001\u5668\u56fa\u5b9a\u4e3a 8 bpc\u3002"]
  _evip_add_param $IPINST OUTPUT_COLOR_MODE $HDMI_Color \
    "Output Color Mode" \
    "RGB \u6216 YCbCr 4:4:4\u3002Current HDMI transmitter supports RGB and YCbCr 4:4:4 at 8 bpc. Parameter: OUTPUT_COLOR_MODE." comboBox
  _evip_add_param $IPINST COLORIMETRY $HDMI_Color \
    "Colorimetry" \
    "\u4ec5 YCbCr \u8f93\u51fa\u4f7f\u7528\uff1aBT.601 \u6216 BT.709\u3002Disabled for RGB output. Parameter: COLORIMETRY." comboBox
  _evip_add_param $IPINST YCC_RANGE $HDMI_Color \
    "YCbCr Range" \
    "\u4ec5 YCbCr \u8f93\u51fa\u4f7f\u7528\uff1a\u6709\u9650\u8303\u56f4\u6216\u5168\u8303\u56f4\u3002Disabled for RGB output. Parameter: YCC_RANGE." comboBox

  set HDMI_Audio [_evip_add_group $IPINST "hdmi_audio" $Page_HDMI \
    "\u97f3\u9891 / Audio" \
    "\u914d\u7f6e\u53ef\u9009 HDMI PCM \u97f3\u9891\u3002\u5173\u95ed\u65f6\u91c7\u6837\u7387\u53c2\u6570\u4e0d\u9002\u7528\u3002"]
  _evip_add_param $IPINST ENABLE_HDMI_AUDIO $HDMI_Audio \
    "Enable HDMI Audio" \
    "\u542f\u7528 HDMI PCM \u97f3\u9891\u6570\u636e\u5305\u3002\u9ed8\u8ba4\u503c\u4fdd\u6301\u5173\u95ed\u3002Enable HDMI PCM audio packets. Parameter: ENABLE_HDMI_AUDIO." checkBox
  _evip_add_param $IPINST AUDIO_SAMPLE_RATE_HZ $HDMI_Audio \
    "Sample Rate" \
    "\u53ea\u652f\u6301 48 kHz\u300196 kHz \u6216 192 kHz\u3002The HDL parameter remains expressed in Hz. Parameter: AUDIO_SAMPLE_RATE_HZ." comboBox

  set Page_Advanced [ipgui::add_page $IPINST -name "Advanced"]
  set Static_Policy [_evip_add_group $IPINST "static_policy" $Page_Advanced \
    "\u7f16\u8bd1\u671f\u7b56\u7565 / Elaboration-Time Policy" \
    "\u9ed8\u8ba4\u4f7f\u7528 AXI-Lite \u8fd0\u884c\u65f6\u9009\u62e9\u3002\u56fa\u5b9a\u7b56\u7565\u4f1a\u5728\u7efc\u5408\u65f6\u88c1\u526a\u8f93\u5165\u901a\u8def\u3002"]
  _evip_add_param $IPINST SOURCE_SELECT_MODE $Static_Policy \
    "Source Selection" \
    "\u8fd0\u884c\u65f6 AXI-Lite \u63a7\u5236\u4e3a 0\uff1b\u7f16\u8bd1\u671f\u56fa\u5b9a\u6e90\u4e3a 1\u3002Runtime selection is the default. Parameter: SOURCE_SELECT_MODE." comboBox
  _evip_add_param $IPINST FIXED_SOURCE $Static_Policy \
    "Fixed Video Source" \
    "\u4ec5\u5728\u7f16\u8bd1\u671f\u56fa\u5b9a\u6e90\u6a21\u5f0f\u4e0b\u4f7f\u7528\uff1b\u6240\u9009\u6e90\u5fc5\u987b\u5df2\u542f\u7528\u3002 Parameter: FIXED_SOURCE." comboBox
  _evip_add_param $IPINST FORMAT_SELECT_MODE $Static_Policy \
    "Format Selection" \
    "\u8fd0\u884c\u65f6 AXI-Lite \u63a7\u5236\u4e3a 0\uff1b\u7f16\u8bd1\u671f\u56fa\u5b9a\u683c\u5f0f\u4e3a 1\u3002\u56fa\u5b9a BRAM \u6e90\u59cb\u7ec8\u4f7f\u7528 RGB565\uff0c\u6b64\u65f6\u6b64\u9879\u4e0d\u9002\u7528\u3002 Parameter: FORMAT_SELECT_MODE." comboBox
  _evip_add_param $IPINST FIXED_FORMAT $Static_Policy \
    "Fixed Pixel Format" \
    "\u4ec5\u7f16\u8bd1\u671f\u56fa\u5b9a\u683c\u5f0f\u4e14\u5b58\u5728 HLS/VDMA \u8f93\u5165\u65f6\u4f7f\u7528\uff1bBRAM \u6e90\u56fa\u5b9a\u4e3a RGB565\u3002 Parameter: FIXED_FORMAT." comboBox

  set Memory_Config [_evip_add_group $IPINST "memory_config" $Page_Advanced \
    "\u5b58\u50a8\u4e0e\u603b\u7ebf / Memory and Bus" \
    "\u4f4d\u5bbd\u987b\u4e0e\u5916\u90e8 BRAM \u548c AXI-Lite \u4e92\u8fde\u76f8\u5339\u914d\u3002"]
  _evip_add_param $IPINST BRAM_ADDR_WIDTH $Memory_Config \
    "BRAM Address Width" \
    "\u987b\u5339\u914d\u5916\u90e8 BRAM \u5730\u5740\u7a7a\u95f4\u3002\u9ed8\u8ba4\u503c 18 bit\u3002 Parameter: BRAM_ADDR_WIDTH." textEdit
  _evip_add_param $IPINST AXI_ADDR_WIDTH $Memory_Config \
    "AXI Address Width" \
    "AXI-Lite \u5bc4\u5b58\u5668\u5730\u5740\u6620\u5c04\u81f3\u5c11\u9700\u8981 6 bit\u3002\u9ed8\u8ba4\u503c 6 bit\u3002 Parameter: AXI_ADDR_WIDTH." textEdit

  set Scaler_Implementation [_evip_add_group $IPINST "scaler_implementation" $Page_Advanced \
    "\u7f29\u653e\u5b9e\u73b0 / Scaler Implementation" \
    "\u9009\u62e9\u8d44\u6e90\u5b9e\u73b0\uff1b\u66f4\u6539\u4f1a\u5f71\u54cd\u7efc\u5408\u51fa\u7684\u7f29\u653e\u5b58\u50a8\u7ed3\u6784\u3002"]
  _evip_add_param $IPINST LINE_BUFFER_IMPLEMENTATION $Scaler_Implementation \
    "Line Buffer" \
    "0 \u4e3a\u5355\u884c LUTRAM\uff1b1 \u4e3a\u53cc\u884c BRAM \u9884\u53d6\u3002\u6b64\u53c2\u6570\u4ec5\u5728\u542f\u7528\u7f29\u653e\u5668\u65f6\u751f\u6548\u3002 Parameter: LINE_BUFFER_IMPLEMENTATION." comboBox
}

# XGUI choice parameters can expose either their stored value or display label
# through PARAM_VALUE. Match both forms so conditions follow the values users see.
proc _evip_choice_is {value choices} {
  set normalized [string trim $value]
  foreach choice $choices {
    if {[string equal -nocase $normalized $choice]} { return true }
  }
  return false
}

proc update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ { PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ PARAM_VALUE.ENABLE_HDMI_AUDIO } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_HDMI_AUDIO}] [list 1 true on enabled]]
  set_property enabled $enabled ${PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ}
}

proc update_PARAM_VALUE.COLORIMETRY { PARAM_VALUE.COLORIMETRY PARAM_VALUE.OUTPUT_COLOR_MODE } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.OUTPUT_COLOR_MODE}] [list 1 "YCbCr 4:4:4" YCbCr]]
  set_property enabled $enabled ${PARAM_VALUE.COLORIMETRY}
}

proc update_PARAM_VALUE.YCC_RANGE { PARAM_VALUE.YCC_RANGE PARAM_VALUE.OUTPUT_COLOR_MODE } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.OUTPUT_COLOR_MODE}] [list 1 "YCbCr 4:4:4" YCbCr]]
  set_property enabled $enabled ${PARAM_VALUE.YCC_RANGE}
}

proc update_PARAM_VALUE.FIXED_SOURCE { PARAM_VALUE.FIXED_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.SOURCE_SELECT_MODE}] [list 1 "Compile-Time Fixed"]]
  set_property enabled $enabled ${PARAM_VALUE.FIXED_SOURCE}
}

proc update_PARAM_VALUE.FORMAT_SELECT_MODE { PARAM_VALUE.FORMAT_SELECT_MODE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE } {
  set fixed_source_mode [_evip_choice_is [get_property value ${PARAM_VALUE.SOURCE_SELECT_MODE}] [list 1 "Compile-Time Fixed"]]
  set fixed_bram_source [_evip_choice_is [get_property value ${PARAM_VALUE.FIXED_SOURCE}] [list 0 "BRAM RGB565"]]
  set enabled [expr {!($fixed_source_mode && $fixed_bram_source)}]
  set_property enabled $enabled ${PARAM_VALUE.FORMAT_SELECT_MODE}
}

proc update_PARAM_VALUE.MAX_SCALER_INPUT_WIDTH { PARAM_VALUE.MAX_SCALER_INPUT_WIDTH PARAM_VALUE.ENABLE_SCALER } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_SCALER}] [list 1 true on enabled]]
  set_property enabled $enabled ${PARAM_VALUE.MAX_SCALER_INPUT_WIDTH}
}

proc update_PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT { PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT PARAM_VALUE.ENABLE_SCALER } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_SCALER}] [list 1 true on enabled]]
  set_property enabled $enabled ${PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT}
}

proc update_PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION { PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION PARAM_VALUE.ENABLE_SCALER } {
  set enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_SCALER}] [list 1 true on enabled]]
  set_property enabled $enabled ${PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION}
}

proc update_PARAM_VALUE.FIXED_FORMAT { PARAM_VALUE.FIXED_FORMAT PARAM_VALUE.FORMAT_SELECT_MODE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE } {
  set format_mode [_evip_choice_is [get_property value ${PARAM_VALUE.FORMAT_SELECT_MODE}] [list 1 "Compile-Time Fixed"]]
  set hls_enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_HLS_SOURCE}] [list 1 true on enabled]]
  set vdma_enabled [_evip_choice_is [get_property value ${PARAM_VALUE.ENABLE_VDMA_SOURCE}] [list 1 true on enabled]]
  set source_mode [_evip_choice_is [get_property value ${PARAM_VALUE.SOURCE_SELECT_MODE}] [list 1 "Compile-Time Fixed"]]
  set fixed_bram [_evip_choice_is [get_property value ${PARAM_VALUE.FIXED_SOURCE}] [list 0 "BRAM RGB565"]]
  set enabled [expr {$format_mode && ($hls_enabled || $vdma_enabled) && !($source_mode && $fixed_bram)}]
  set_property enabled $enabled ${PARAM_VALUE.FIXED_FORMAT}
}

proc init_params { IPINST PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ PARAM_VALUE.ENABLE_HDMI_AUDIO PARAM_VALUE.COLORIMETRY PARAM_VALUE.OUTPUT_COLOR_MODE PARAM_VALUE.YCC_RANGE PARAM_VALUE.FIXED_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.MAX_SCALER_INPUT_WIDTH PARAM_VALUE.ENABLE_SCALER PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION PARAM_VALUE.FIXED_FORMAT PARAM_VALUE.FORMAT_SELECT_MODE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE } {
  update_PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ ${PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ} ${PARAM_VALUE.ENABLE_HDMI_AUDIO}
  update_PARAM_VALUE.COLORIMETRY ${PARAM_VALUE.COLORIMETRY} ${PARAM_VALUE.OUTPUT_COLOR_MODE}
  update_PARAM_VALUE.YCC_RANGE ${PARAM_VALUE.YCC_RANGE} ${PARAM_VALUE.OUTPUT_COLOR_MODE}
  update_PARAM_VALUE.FIXED_SOURCE ${PARAM_VALUE.FIXED_SOURCE} ${PARAM_VALUE.SOURCE_SELECT_MODE}
  update_PARAM_VALUE.FORMAT_SELECT_MODE ${PARAM_VALUE.FORMAT_SELECT_MODE} ${PARAM_VALUE.SOURCE_SELECT_MODE} ${PARAM_VALUE.FIXED_SOURCE}
  update_PARAM_VALUE.MAX_SCALER_INPUT_WIDTH ${PARAM_VALUE.MAX_SCALER_INPUT_WIDTH} ${PARAM_VALUE.ENABLE_SCALER}
  update_PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT ${PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT} ${PARAM_VALUE.ENABLE_SCALER}
  update_PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION ${PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION} ${PARAM_VALUE.ENABLE_SCALER}
  update_PARAM_VALUE.FIXED_FORMAT ${PARAM_VALUE.FIXED_FORMAT} ${PARAM_VALUE.FORMAT_SELECT_MODE} ${PARAM_VALUE.ENABLE_HLS_SOURCE} ${PARAM_VALUE.ENABLE_VDMA_SOURCE} ${PARAM_VALUE.SOURCE_SELECT_MODE} ${PARAM_VALUE.FIXED_SOURCE}
}

proc _evip_validate_source_state {target mode fixed bram hls vdma} {
  set source_mode [_evip_choice_is [get_property value $mode] [list 1 "Compile-Time Fixed"]]
  set fixed_bram [_evip_choice_is [get_property value $fixed] [list 0 "BRAM RGB565"]]
  set fixed_hls [_evip_choice_is [get_property value $fixed] [list 1 "HLS AXI4-Stream"]]
  set fixed_vdma [_evip_choice_is [get_property value $fixed] [list 2 "VDMA MM2S"]]
  set bram_enabled [_evip_choice_is [get_property value $bram] [list 1 true on enabled]]
  set hls_enabled [_evip_choice_is [get_property value $hls] [list 1 true on enabled]]
  set vdma_enabled [_evip_choice_is [get_property value $vdma] [list 1 true on enabled]]

  if {!$bram_enabled && !$hls_enabled && !$vdma_enabled} {
    set_property errmsg "Enable at least one video source." $target
    return false
  }
  if {$source_mode} {
    if {$fixed_bram && !$bram_enabled} {
      set_property errmsg "Enable BRAM before selecting it as the fixed source." $target
      return false
    }
    if {$fixed_hls && !$hls_enabled} {
      set_property errmsg "Enable HLS before selecting it as the fixed source." $target
      return false
    }
    if {$fixed_vdma && !$vdma_enabled} {
      set_property errmsg "Enable VDMA before selecting it as the fixed source." $target
      return false
    }
  }
  set_property errmsg {} $target
  return true
}

proc validate_PARAM_VALUE.ENABLE_BRAM_SOURCE { PARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE } {
  return [_evip_validate_source_state [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.ENABLE_VDMA_SOURCE]]
}

proc validate_PARAM_VALUE.ENABLE_HLS_SOURCE { PARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE } {
  return [_evip_validate_source_state [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.ENABLE_VDMA_SOURCE]]
}

proc validate_PARAM_VALUE.ENABLE_VDMA_SOURCE { PARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE } {
  return [_evip_validate_source_state [set PARAM_VALUE.ENABLE_VDMA_SOURCE] [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.ENABLE_VDMA_SOURCE]]
}

proc validate_PARAM_VALUE.SOURCE_SELECT_MODE { PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.FIXED_SOURCE PARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE } {
  return [_evip_validate_source_state [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.ENABLE_VDMA_SOURCE]]
}

proc validate_PARAM_VALUE.FIXED_SOURCE { PARAM_VALUE.FIXED_SOURCE PARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE } {
  return [_evip_validate_source_state [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.SOURCE_SELECT_MODE] [set PARAM_VALUE.FIXED_SOURCE] [set PARAM_VALUE.ENABLE_BRAM_SOURCE] [set PARAM_VALUE.ENABLE_HLS_SOURCE] [set PARAM_VALUE.ENABLE_VDMA_SOURCE]]
}

proc update_MODELPARAM_VALUE.MAX_INPUT_WIDTH { MODELPARAM_VALUE.MAX_INPUT_WIDTH PARAM_VALUE.MAX_INPUT_WIDTH } {
  set_property value [get_property value [set PARAM_VALUE.MAX_INPUT_WIDTH]] [set MODELPARAM_VALUE.MAX_INPUT_WIDTH]
}
proc update_MODELPARAM_VALUE.MAX_INPUT_HEIGHT { MODELPARAM_VALUE.MAX_INPUT_HEIGHT PARAM_VALUE.MAX_INPUT_HEIGHT } {
  set_property value [get_property value [set PARAM_VALUE.MAX_INPUT_HEIGHT]] [set MODELPARAM_VALUE.MAX_INPUT_HEIGHT]
}
proc update_MODELPARAM_VALUE.BRAM_ADDR_WIDTH { MODELPARAM_VALUE.BRAM_ADDR_WIDTH PARAM_VALUE.BRAM_ADDR_WIDTH } {
  set_property value [get_property value [set PARAM_VALUE.BRAM_ADDR_WIDTH]] [set MODELPARAM_VALUE.BRAM_ADDR_WIDTH]
}
proc update_MODELPARAM_VALUE.AXI_ADDR_WIDTH { MODELPARAM_VALUE.AXI_ADDR_WIDTH PARAM_VALUE.AXI_ADDR_WIDTH } {
  set_property value [get_property value [set PARAM_VALUE.AXI_ADDR_WIDTH]] [set MODELPARAM_VALUE.AXI_ADDR_WIDTH]
}
proc update_MODELPARAM_VALUE.ENABLE_BRAM_SOURCE { MODELPARAM_VALUE.ENABLE_BRAM_SOURCE PARAM_VALUE.ENABLE_BRAM_SOURCE } {
  set_property value [get_property value [set PARAM_VALUE.ENABLE_BRAM_SOURCE]] [set MODELPARAM_VALUE.ENABLE_BRAM_SOURCE]
}
proc update_MODELPARAM_VALUE.ENABLE_HLS_SOURCE { MODELPARAM_VALUE.ENABLE_HLS_SOURCE PARAM_VALUE.ENABLE_HLS_SOURCE } {
  set_property value [get_property value [set PARAM_VALUE.ENABLE_HLS_SOURCE]] [set MODELPARAM_VALUE.ENABLE_HLS_SOURCE]
}
proc update_MODELPARAM_VALUE.ENABLE_VDMA_SOURCE { MODELPARAM_VALUE.ENABLE_VDMA_SOURCE PARAM_VALUE.ENABLE_VDMA_SOURCE } {
  set_property value [get_property value [set PARAM_VALUE.ENABLE_VDMA_SOURCE]] [set MODELPARAM_VALUE.ENABLE_VDMA_SOURCE]
}
proc update_MODELPARAM_VALUE.SOURCE_SELECT_MODE { MODELPARAM_VALUE.SOURCE_SELECT_MODE PARAM_VALUE.SOURCE_SELECT_MODE } {
  set_property value [get_property value [set PARAM_VALUE.SOURCE_SELECT_MODE]] [set MODELPARAM_VALUE.SOURCE_SELECT_MODE]
}
proc update_MODELPARAM_VALUE.FIXED_SOURCE { MODELPARAM_VALUE.FIXED_SOURCE PARAM_VALUE.FIXED_SOURCE } {
  set_property value [get_property value [set PARAM_VALUE.FIXED_SOURCE]] [set MODELPARAM_VALUE.FIXED_SOURCE]
}
proc update_MODELPARAM_VALUE.FORMAT_SELECT_MODE { MODELPARAM_VALUE.FORMAT_SELECT_MODE PARAM_VALUE.FORMAT_SELECT_MODE } {
  set_property value [get_property value [set PARAM_VALUE.FORMAT_SELECT_MODE]] [set MODELPARAM_VALUE.FORMAT_SELECT_MODE]
}
proc update_MODELPARAM_VALUE.FIXED_FORMAT { MODELPARAM_VALUE.FIXED_FORMAT PARAM_VALUE.FIXED_FORMAT } {
  set_property value [get_property value [set PARAM_VALUE.FIXED_FORMAT]] [set MODELPARAM_VALUE.FIXED_FORMAT]
}
proc update_MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH { MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH PARAM_VALUE.MAX_SCALER_INPUT_WIDTH } {
  set_property value [get_property value [set PARAM_VALUE.MAX_SCALER_INPUT_WIDTH]] [set MODELPARAM_VALUE.MAX_SCALER_INPUT_WIDTH]
}
proc update_MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT { MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT } {
  set_property value [get_property value [set PARAM_VALUE.MAX_SCALER_INPUT_HEIGHT]] [set MODELPARAM_VALUE.MAX_SCALER_INPUT_HEIGHT]
}
proc update_MODELPARAM_VALUE.ENABLE_SCALER { MODELPARAM_VALUE.ENABLE_SCALER PARAM_VALUE.ENABLE_SCALER } {
  set_property value [get_property value [set PARAM_VALUE.ENABLE_SCALER]] [set MODELPARAM_VALUE.ENABLE_SCALER]
}
proc update_MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION { MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION } {
  set_property value [get_property value [set PARAM_VALUE.LINE_BUFFER_IMPLEMENTATION]] [set MODELPARAM_VALUE.LINE_BUFFER_IMPLEMENTATION]
}
proc update_MODELPARAM_VALUE.ENABLE_HDMI_AUDIO { MODELPARAM_VALUE.ENABLE_HDMI_AUDIO PARAM_VALUE.ENABLE_HDMI_AUDIO } {
  set_property value [get_property value [set PARAM_VALUE.ENABLE_HDMI_AUDIO]] [set MODELPARAM_VALUE.ENABLE_HDMI_AUDIO]
}
proc update_MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ { MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ } {
  set_property value [get_property value [set PARAM_VALUE.AUDIO_SAMPLE_RATE_HZ]] [set MODELPARAM_VALUE.AUDIO_SAMPLE_RATE_HZ]
}
proc update_MODELPARAM_VALUE.OUTPUT_COLOR_MODE { MODELPARAM_VALUE.OUTPUT_COLOR_MODE PARAM_VALUE.OUTPUT_COLOR_MODE } {
  set_property value [get_property value [set PARAM_VALUE.OUTPUT_COLOR_MODE]] [set MODELPARAM_VALUE.OUTPUT_COLOR_MODE]
}
proc update_MODELPARAM_VALUE.COLORIMETRY { MODELPARAM_VALUE.COLORIMETRY PARAM_VALUE.COLORIMETRY } {
  set_property value [get_property value [set PARAM_VALUE.COLORIMETRY]] [set MODELPARAM_VALUE.COLORIMETRY]
}
proc update_MODELPARAM_VALUE.YCC_RANGE { MODELPARAM_VALUE.YCC_RANGE PARAM_VALUE.YCC_RANGE } {
  set_property value [get_property value [set PARAM_VALUE.YCC_RANGE]] [set MODELPARAM_VALUE.YCC_RANGE]
}
proc update_MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH { MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH PARAM_VALUE.OUTPUT_COLOR_DEPTH } {
  set_property value [get_property value [set PARAM_VALUE.OUTPUT_COLOR_DEPTH]] [set MODELPARAM_VALUE.OUTPUT_COLOR_DEPTH]
}

