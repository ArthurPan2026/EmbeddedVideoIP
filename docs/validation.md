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

## Formal XGUI combination proof

The finite XGUI domain contains 640 combinations: eight optional output-mode masks, DVI-only on/off, HDMI audio on/off, five audio sample rates, two colorimetry values, and two YCbCr ranges. `tools/verify_xgui_formal.py` uses Z3 to prove the mode-derived dimensions/mask and DVI/audio/color dependency invariants by checking that each negated property is unsatisfiable, then checks every discrete configuration is reachable. `tests/host/test_xgui_condition_matrix.py` evaluates the actual XGUI Tcl callbacks for the same 640 states. `tools/validate_ip_catalog.tcl` uses Vivado's Block Design API to validate the eight mode masks in both HDMI-capable and DVI-only builds, including audio-interface presence and removal.

Run the formal proof with Python 3.15:

    python3.15 -m pip install -r tools/requirements-xgui-formal.txt
    python3.15 tools/verify_xgui_formal.py --output build/fpga-flow/xgui-formal-proof.json

Run the callback matrix with the host suite, then use `video_flow.py validate` to run the Vivado Catalog matrix.

## Consumer and board evidence

The consumer project must record source/VPSS output format and dimensions, the EVIP build mode mask, EDID choice, tool version, package identity and output bitstream hash. For physical integration, record HPD/DDC status, selected VIC, captured input/output timing, video and audio results, and any display-specific behavior.

Board execution and cold-start testing are separate evidence. A host test or RTL simulation does not prove board deployment, electrical HDMI compliance, display interoperability or ATC certification.

## Reproducible identity

Release output contains hardware IP and PS libraries, each bound to the 1.1.0 source commit and SHA-256 file manifest. Vivado output is generated beneath build/fpga-flow. Source and package identity checks must pass before release publication.

Historical 1.0.4 evidence remains in its dated validation documents and does not apply automatically to VLNV 2.0.

## Formal XGUI combination proof

The full XGUI configuration domain has 640 states: eight optional output-mode masks, DVI-only on/off, HDMI audio on/off, five sample rates, two colorimetry values and two YCbCr ranges. The SMT proof reads the enum domains from the generated IP-XACT component, checks that invalid dimensions, masks or dependencies have no satisfying counterexample, and checks every discrete state is reachable. The host Tcl callback matrix evaluates the checked-in XGUI callbacks over the same 640 combinations. Vivado's Block Design API validates the IP interfaces for eight mode masks in both HDMI-capable and DVI-only configurations; the host callback matrix covers audio on/off and control editability because the Block Design API cannot edit disabled GUI parameters.

With Python 3.15, install the pinned verification dependency and run the proof and callback matrix:

    python3.15 -m pip install -r tools/requirements-xgui-formal.txt
    python3.15 tools/verify_xgui_formal.py --output build/fpga-flow/xgui-formal-proof.json
    python3.15 -m unittest discover -s tests/host -p test_xgui_condition_matrix.py -v

`video_flow.py validate` runs the Vivado IP Catalog matrix.
