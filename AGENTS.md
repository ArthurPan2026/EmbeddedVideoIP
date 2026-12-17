# EmbeddedVideoIP engineering workflow

Keep this IP in an independent checkout. Confirm the repository root, VERSION, active FPGAFlow executable and local overrides. Use the project build directory for temporary files and run records. Keep released archives and the FPGAFlow catalog separate from this working tree.

## Design and verification

1. Read fpga-project.toml, contracts/design.toml, the video and PCM contracts, the timing gate policy and both editions of the product guide. Run `fpga-flow ip review cdc` and `fpga-flow ip acceptance plan` before choosing tests.
2. Review TX and RX separately. Check mode changes, stopped clocks, reset release, FIFO ownership, Gray pointer skew and the application throughput budget. Keep the existing setup, hold, pulse width and path-specific checks. Inspect the routed design for changes that affect timing.
3. Start with the host-tools and manifest-validation suites. For RX changes use rx-edid and review the decoded packet, HPD and EDID checks. Select the remaining suites from the affected interfaces and acceptance plan. Add a failing example when fixing a defect.
4. Record verified, transferable lessons in the engineering knowledge base after removing project-specific identifiers and data. Keep measurements, individual exceptions and open issues in this repository.

## Delivery

Run `fpga-flow ip docs review` and build the product_guides stage. Check both PDFs and all affected editable diagrams against the RTL. Review the release plan, delivery contents and tool versions before execution. Use `ip acceptance audit` and `ip delivery verify` to distinguish current evidence from historical results. The local delivery includes separate hardware, driver and manual files. External interoperability and certification require separate evidence.
