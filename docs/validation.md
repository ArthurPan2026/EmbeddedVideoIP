# Verification and Acceptance

EmbeddedVideoIP validation is scoped to the IP package, PS library, HDMI transmitter behavior and consumer integration contract. Consumer project configuration, VPSS resources, board pin timing, deployment and display interoperability are recorded separately.

## Automated verification

| Area | Evidence |
|---|---|
| Host PS API | Compile and run VideoOut mode/capability, EDID intersection, HPD retry, DVI fallback and Xilinx library installer tests |
| XGUI | Exercise all eight optional-mode combinations, derived input limits, DVI-only dependencies and invalid mode masks |
| AXI Video RTL | Verify 24-bit RBG pass-through, SOF/EOL monitor, TREADY backpressure, size mismatch rejection and AXI-Lite commit |
| HDMI RTL | Reuse transmitter and CTS benches for timing profiles, packet scheduling, InfoFrames, audio, ACR, TMDS and DVI framing |
| Vivado package/catalog | Generate VLNV 2.0, inspect interfaces and parameters, instantiate IP in a Block Design and open a generated GUI project |
| Synthesis/implementation | Sign off EVIP resources and timing for the full compiled-mode configuration plus DVI/HDMI capability profiles |

The release suite must exercise the all-mode capability set. Optional focused profiles cover HDMI audio, YCbCr and DVI-only synthesis. VPSS is outside the EVIP package; a consuming system must report its VPSS and integrated path resources/timing independently.

## Consumer and board evidence

The consumer project must record source/VPSS output format and dimensions, the EVIP build mode mask, EDID choice, tool version, package identity and output bitstream hash. For physical integration, record HPD/DDC status, selected VIC, captured input/output timing, video and audio results, and any display-specific behavior.

Board execution and cold-start testing are separate evidence. A host test or RTL simulation does not prove board deployment, electrical HDMI compliance, display interoperability or ATC certification.

## Reproducible identity

Release output contains hardware IP and PS libraries, each bound to the 1.1.0 source commit and SHA-256 file manifest. Vivado output is generated beneath build/fpga-flow. Source and package identity checks must pass before release publication.

Historical 1.0.4 evidence remains in its dated validation documents and does not apply automatically to VLNV 2.0.
