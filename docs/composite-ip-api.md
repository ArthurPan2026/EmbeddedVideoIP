# Composite IP interface

**English** · [简体中文](composite-ip-api.zh-CN.md)

| Port | Function |
|---|---|
| S_AXIS_VIDEO | One 24-bit pixel per accepted transfer |
| S_AXI | AXI-Lite controls, input dimensions, status and audio |
| S_AXIS_AUDIO_PCM | Optional stereo 24-bit PCM |
| aclk / aresetn | Video and control clock and active-low reset |
| audio_pcm_clk | PCM input clock |
| hdmi_ref_clk | Output timing reference |
| TMDS | Three differential data outputs and one clock pair |

Follow UG934 RBG ordering. TDATA[23:16], [15:8] and [7:0] carry R, B and G. TUSER[0] marks SOF and TLAST marks EOL. Hold pixel and flags while valid and stalled. The stream omits sync and blanking.

| Mode ID | VIC | Active size | Rate |
|---:|---:|---:|---|
| 0 | 1 | 640x480 | 60 Hz mandatory |
| 1 | 4 | 1280x720 | 60 Hz optional |
| 2 | 34 | 1920x1080 | 30 Hz optional |
| 3 | 16 | 1920x1080 | 60 Hz optional |

Selected modes determine maximum dimensions. DVI-only defaults off. Enabling it disables HDMI audio, rate and YCbCr controls, preserves saved audio values and removes packet and audio hardware. HDMI can switch between RGB and YCbCr 4:4:4 at runtime.

## PS sequence

1. Read HPD and EDID using platform callbacks.
2. Read the mode mask, DVI-only and audio with VideoOut_GetBuildCapabilities. Select the EDID intersection with VideoOut_SelectEdidMode.
3. Prepare matching 24-bit RBG frames upstream.
4. Pass selection, capabilities and actual dimensions to VideoOut_ConfigureMode.
5. Poll VideoOut_GetStatus until ready and idle. On rejection check dimensions and mask. See [registers](register-map.md) and [migration](compatibility.md).
