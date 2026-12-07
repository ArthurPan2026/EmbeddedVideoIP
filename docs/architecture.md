# EmbeddedVideoIP 1.1.0 Architecture

## Responsibility boundary

EmbeddedVideoIP is a display output core. It accepts one normalized AMD AXI4-Stream Video input, validates SOF/EOL dimensions and backpressure behavior, converts the stream to the selected display timing, and transmits DVI/HDMI over 7-series TMDS.

The consumer owns the image source and source conversion. If the source size differs from the display mode, the consumer may place AMD Video Processing Subsystem in Scaler Only mode before EVIP and configure/reset that subsystem. The consumer also owns physical DDC/HPD access and coordinates source/scaler changes with the EVIP mode commit.

Consumer video source → consumer format adapter → optional AMD VPSS Scaler Only → EmbeddedVideoIP 1.1 → TMDS display

Consumer DDC/HPD adapter → consumer PS application → EDID selection, build capabilities, source/scaler setup and EVIP mode commit

Optional stereo PCM source → EmbeddedVideoIP audio packet path

## Video path

The packaged input is a single 24-bit AXI4-Stream Video interface. TUSER[0] marks SOF, TLAST marks EOL, and a pixel transfers only on TVALID && TREADY. The core passes the RBG-packed pixel lanes through without source conversion or scaler geometry. Its size monitor counts accepted pixels per line and lines per frame; sticky flags report malformed stream dimensions.

The downstream AXI4S-to-video bridge consumes the stream and the selected video timing. The mode controller coordinates output clock changes at a frame boundary and keeps TMDS in DVI-safe state during reset and transition. The compiled mode set always contains VIC 1 and may include VIC 4, VIC 34 and VIC 16.

## Mode selection and color/link policy

XGUI derives maximum input dimensions from the enabled output mode mask. The PS API receives a valid EDID selection, the build capabilities and the consumer's expected AXI Video size. It rejects a mode that is not compiled or an input size that differs from the selected VIC.

The application configures its source or VPSS output first, then writes INPUT_SIZE and commits mode/link/color settings in one AXI-Lite CONTROL transaction. A valid DVI sink is a normal result. Invalid or unreadable EDID is retried by the portable connection policy; after three failed attempts it reports VIC 1 DVI fallback. HPD low disables stream input and waits for a sink.

In an HDMI-capable build, PS selects RGB or YCbCr 4:4:4 at runtime. DVI-safe framing forces RGB. DVI-only is a compile-time capability that fixes RGB/DVI and removes active HDMI packet/audio generation.

## Audio and TMDS path

Optional stereo 24-bit PCM crosses from audio_pcm_clk through the asynchronous FIFO and HDMI packet scheduler. The TMDS transmitter creates AVI InfoFrame, ACR and audio sample packets when the selected link is HDMI and the audio path was compiled. DVI framing emits video without HDMI data islands. Audio sample-rate support remains a compile-time option.

The TMDS transmitter uses the four timing profiles and the 7-series serializer path. Clock, reset and packet scheduling details remain documented in the [clock domains](figures/clock-domains.svg) and [packet pipeline](figures/packet-pipeline.svg) diagrams.

## Package identity

Product version is 1.1.0; Vivado VLNV is panfpga.org:video:embedded_video_ip:2.0. Source selection, pixel format conversion and scaler implementation from 1.0.x are not part of the new package. The prior self-contained 1.0.4 XPR remains a historical example.
