# EmbeddedVideoIP V2.1 architecture

**English** · [简体中文](architecture.zh-CN.md)

The [product guide](product-guide.md) uses a compact [HDMI interface diagram](figures/guide-ports.svg) for print. Its [editable source](figures/guide-ports.drawio) shows the two alternative data paths. The views below include control and clock connections.

## RX path

Sampling, lane alignment and symbol decoding feed separate asynchronous video and PCM FIFOs. RX checks header and subpacket BCH and parses AVI, Audio InfoFrames and ACR. Video holds 2048 beats and PCM holds 512 beats. Video uses rx_axis_clk. PCM and recovered sampling events use aclk. PCM · Ref · Statuss cross to the control domain. See the [integration manual](integration.md).

## TX path

![Each instance implements TX or RX. Scaling is external.](figures/video-overview.svg)

*Fig. 1. Each instance implements TX or RX. Scaling is external.* [Draw.io source](figures/video-overview.drawio)

A transfer requires TVALID and TREADY. SOF latches dimensions for the entire frame. SOF and EOL errors are diagnostic only. Select a common mode using XGUI capabilities and EDID, resize upstream and commit the link and mode together. Same-VIC color and link changes keep the clocks running. See [sink handling](compatibility.md).

## Clocks and packets

TX derives the reference clocks from a 50 MHz input through a PLL. The MMCM supplies a 5× DDR clock and two pixel-rate clocks. On RX, CLKOUT1 drives BUFR in bypass mode and BUFG in parallel. The 200 MHz rx_ref_clk calibrates IDELAYE2. The video output clock rx_axis_clk is independent. The test fixture uses 200 MHz for that clock.

HDMI buffers asynchronous PCM at the configured rate and schedules ACR and InfoFrames. DVI sends only video and control symbols. The 7-series serializer has eight minimum-period violations at 1080p60 on XC7Z020-1.

![The serial clock runs at five times the pixel clock. At 1080p60 these are 742.5 and 148.5 MHz.](figures/clock-domains.svg)

*Fig. 2. The serial clock runs at five times the pixel clock. At 1080p60 these are 742.5 and 148.5 MHz.* [Draw.io source](figures/clock-domains.drawio)

![The scheduler shares three TMDS lanes between video and data islands.](figures/packet-pipeline.svg)

*Fig. 3. The scheduler shares three TMDS lanes between video and data islands.* [Draw.io source](figures/packet-pipeline.drawio)

![Eligible packets take priority in this order — ACR, AVI, Audio InfoFrame, then samples. Only AVI can stay pending when audio is disabled.](figures/packet-staging-boundary.svg)

*Fig. 4. Eligible packets take priority in this order — ACR, AVI, Audio InfoFrame, then samples. Only AVI can stay pending when audio is disabled.* [Draw.io source](figures/packet-staging-boundary.drawio)

## Historical scaler design

Since 1.1.0, scaling belongs upstream. Figures 5 to 8 document the previous design for maintainers. For a new design see [VPSS integration](vpss-integration.md).

![Two complete lines support prefetch. Exact 1:1 bypasses the banks.](figures/scaler-prefetch.svg)

*Fig. 5. Two complete lines support prefetch. Exact 1:1 bypasses the banks.* [Draw.io source](figures/scaler-prefetch.drawio)

![The input can reuse a bank once the output advances past its line tag.](figures/scaler-bank-ownership.svg)

*Fig. 6. The input can reuse a bank once the output advances past its line tag.* [Draw.io source](figures/scaler-bank-ownership.drawio)

![Read issue and output acceptance advance different counters.](figures/scaler-axis-handshake.svg)

*Fig. 7. Read issue and output acceptance advance different counters.* [Draw.io source](figures/scaler-axis-handshake.drawio)

![The active window gates reads. Backpressure freezes accepted-pixel progress.](figures/scaler-timing-path.svg)

*Fig. 8. The active window gates reads. Backpressure freezes accepted-pixel progress.* [Draw.io source](figures/scaler-timing-path.drawio)
