#!/usr/bin/env python3
"""EmbeddedVideoIP SymbiYosys 形式化验证运行器（覆盖 HDMI 1.4b / CTS 1.4b 核心属性）。"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
FORMAL_DIR = pathlib.Path(__file__).resolve().parent
HDL_DIR = ROOT / "ip/video_pipeline_1_0/hdl"
RUN_DIR = ROOT / "build/formal"

JOBS = [
    {
        "name": "hdmi_bch_ecc",
        "cts": "CTS 7-17 / Spec 5.2.3.1",
        "top": "hdmi_bch_ecc_formal",
        "mode": "bmc",
        "depth": 1,
        "engine": "smtbmc bitwuzla",
        "sources": ["ip/video_pipeline_1_0/hdl/hdmi_bch_ecc.sv", "tests/formal/hdmi_bch_ecc_formal.sv"],
    },
    {
        "name": "hdmi_terc4_encoder",
        "cts": "CTS 7-16 / Table 5-2",
        "top": "hdmi_terc4_encoder_formal",
        "mode": "bmc",
        "depth": 1,
        "engine": "smtbmc bitwuzla",
        "sources": ["ip/video_pipeline_1_0/hdl/hdmi_terc4_encoder.sv", "tests/formal/hdmi_terc4_encoder_formal.sv"],
    },
    {
        "name": "hdmi_tmds_symbol_encoder",
        "cts": "CTS 7-16 / Spec 5.4.4",
        "top": "hdmi_tmds_symbol_encoder_formal",
        "mode": "bmc",
        "depth": 8,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_terc4_encoder.sv",
            "ip/video_pipeline_1_0/hdl/hdmi_tmds_symbol_encoder.sv",
            "tests/formal/hdmi_tmds_symbol_encoder_formal.sv",
        ],
    },
    {
        "name": "hdmi_line_slot_scheduler",
        "cts": "CTS 7-17 / 7-18 / 7-33",
        "top": "hdmi_line_slot_scheduler_formal",
        "mode": "bmc",
        "depth": 20,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_line_slot_scheduler.sv",
            "tests/formal/hdmi_line_slot_scheduler_formal.sv",
        ],
    },
    {
        "name": "hdmi_packet_assembler",
        "cts": "CTS 7-17 (32-beat & AVI)",
        "top": "hdmi_packet_assembler_formal",
        "mode": "bmc",
        "depth": 38,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_bch_ecc.sv",
            "ip/video_pipeline_1_0/hdl/hdmi_packet_assembler.sv",
            "tests/formal/hdmi_packet_assembler_formal.sv",
        ],
    },
    {
        "name": "hdmi_mode_transition_ctrl",
        "cts": "Mode FSM / Lock Fail-Safe",
        "top": "hdmi_mode_transition_ctrl_formal",
        "mode": "prove",
        "depth": 20,
        "engine": "abc pdr",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_mode_transition_ctrl.sv",
            "tests/formal/hdmi_mode_transition_ctrl_formal.sv",
        ],
    },
    {
        "name": "audio_pcm_async_fifo",
        "cts": "CDC Async FIFO / Gray",
        "top": "audio_pcm_async_fifo_formal",
        "mode": "bmc",
        "depth": 14,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/audio_pcm_async_fifo.sv",
            "tests/formal/audio_pcm_async_fifo_formal.sv",
        ],
    },
    {
        "name": "hdmi_gain_bus_cdc",
        "cts": "CDC 4-Phase Bundled Data",
        "top": "hdmi_gain_bus_cdc_formal",
        "mode": "bmc",
        "depth": 24,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/embedded_video_ip_reset_sync.sv",
            "ip/video_pipeline_1_0/hdl/hdmi_gain_bus_cdc.sv",
            "tests/formal/hdmi_gain_bus_cdc_formal.sv",
        ],
    },
    {
        "name": "embedded_video_ip_axis_core",
        "cts": "AXI-Lite SLVERR / DVI_ONLY",
        "top": "embedded_video_ip_axis_core_formal",
        "mode": "bmc",
        "depth": 16,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/embedded_video_ip_axis_core.sv",
            "tests/formal/embedded_video_ip_axis_core_formal.sv",
        ],
    },
    {
        "name": "hdmi_infoframes_and_layout",
        "cts": "CTS 7-27 / 7-28 / 7-31 / 7-32",
        "top": "hdmi_infoframes_and_layout_formal",
        "mode": "bmc",
        "depth": 1,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_avi_infoframe.sv",
            "ip/video_pipeline_1_0/hdl/hdmi_audio_infoframe.sv",
            "ip/video_pipeline_1_0/hdl/hdmi_audio_sample_packet.sv",
            "tests/formal/hdmi_infoframes_and_layout_formal.sv",
        ],
    },
    {
        "name": "hdmi_video_timing_gen",
        "cts": "Raster Bounds / Profile Restart / Safe Blank",
        "top": "hdmi_video_timing_gen_formal",
        "mode": "bmc",
        "depth": 24,
        "engine": "smtbmc bitwuzla",
        "sources": [
            "ip/video_pipeline_1_0/hdl/hdmi_video_timing_gen.sv",
            "tests/formal/hdmi_video_timing_gen_formal.sv",
        ],
    },
]


def find_sby_env() -> tuple[str, dict[str, str]]:
    env = os.environ.copy()
    candidates = []
    if env.get("OSS_CAD_SUITE_ROOT"):
        candidates.append(pathlib.Path(env["OSS_CAD_SUITE_ROOT"]) / "bin")
    candidates.append(pathlib.Path("/home/pzy/.local/share/oss-cad-suite/2026-12-08/bin"))
    for c in candidates:
        if (c / "sby").is_file():
            env["PATH"] = f"{c}:{env.get('PATH', '')}"
            return str(c / "sby"), env
    sby = shutil.which("sby")
    if sby:
        return sby, env
    raise RuntimeError("未找到 sby，请设置 OSS_CAD_SUITE_ROOT 或将 oss-cad-suite/bin 加入 PATH")


def prep_yosys_compat_source(src_path: pathlib.Path) -> pathlib.Path:
    if src_path.name not in ("hdmi_avi_infoframe.sv", "hdmi_audio_infoframe.sv", "hdmi_audio_sample_packet.sv"):
        return src_path
    prep_dir = RUN_DIR / "_prep"
    prep_dir.mkdir(parents=True, exist_ok=True)
    out = prep_dir / src_path.name
    txt = src_path.read_text(encoding="utf-8")
    txt = txt.replace(
        "output logic [55:0] subpacket [0:3]",
        "output logic [55:0] subpacket0, output logic [55:0] subpacket1, output logic [55:0] subpacket2, output logic [55:0] subpacket3",
    )
    txt = txt.replace(
        "input  logic [47:0] stereo_sample [0:3],",
        "input  logic [47:0] stereo_sample0, input logic [47:0] stereo_sample1, input logic [47:0] stereo_sample2, input logic [47:0] stereo_sample3,",
    )
    nl = chr(10)
    if "subpacket0" in txt:
        txt = txt.replace(
            ");",
            ");" + nl + "  logic [55:0] subpacket [0:3];" + nl +
            "  assign subpacket0 = subpacket[0]; assign subpacket1 = subpacket[1];" + nl +
            "  assign subpacket2 = subpacket[2]; assign subpacket3 = subpacket[3];",
            1,
        )
    if "stereo_sample0" in txt:
        txt = txt.replace(
            "assign subpacket3 = subpacket[3];",
            "assign subpacket3 = subpacket[3];" + nl + "  logic [47:0] stereo_sample [0:3];" + nl +
            "  assign stereo_sample[0] = stereo_sample0; assign stereo_sample[1] = stereo_sample1;" + nl +
            "  assign stereo_sample[2] = stereo_sample2; assign stereo_sample[3] = stereo_sample3;",
            1,
        )
    out.write_text(txt, encoding="utf-8")
    return out


def make_sby(job: dict) -> str:
    if job["name"] in {"hdmi_mode_transition_ctrl", "embedded_video_ip_axis_core",
                       "hdmi_infoframes_and_layout", "hdmi_video_timing_gen"}:
        sources = [HDL_DIR / "evip_modes.sv", *(ROOT / s for s in job["sources"])]
        read_cmd = ("plugin -i slang\nread_slang --top " + job["top"] +
                    " " + " ".join(map(str, sources)))
    else:
        read_cmd = "read -formal -sv " + " ".join(str(prep_yosys_compat_source(ROOT / s)) for s in job["sources"])
    return (
        "[options]\n"
        f"mode {job['mode']}\n"
        f"depth {job['depth']}\n"
        "\n[engines]\n"
        f"{job['engine']}\n"
        "\n[script]\n"
        f"{read_cmd}\n"
        f"prep -top {job['top']}\n"
    )


def run_one(job: dict, sby: str, env: dict[str, str]) -> dict:
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    cfg = RUN_DIR / f"{job['name']}.sby"
    workdir = RUN_DIR / job["name"]
    cfg.write_text(make_sby(job), encoding="utf-8")
    t0 = time.monotonic()
    proc = subprocess.run(
        [sby, "-f", "-d", str(workdir), str(cfg)],
        env=env,
        capture_output=True,
        text=True,
    )
    dt = time.monotonic() - t0
    ok = proc.returncode == 0
    return {
        "name": job["name"],
        "cts": job["cts"],
        "mode": job["mode"],
        "depth": job["depth"],
        "passed": ok,
        "elapsed_s": round(dt, 2),
        "tail": (proc.stdout + "\n" + proc.stderr).splitlines()[-20:],
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", action="append", help="只运行指定目标名称（可重复）")
    ap.add_argument("--jobs", type=int, default=4, help="并发任务数")
    args = ap.parse_args()

    sby, env = find_sby_env()
    selected = JOBS
    if args.only:
        want = set(args.only)
        selected = [j for j in JOBS if j["name"] in want]
        if not selected:
            print(f"未匹配到目标: {args.only}", file=sys.stderr)
            return 2

    results: list[dict] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = [ex.submit(run_one, j, sby, env) for j in selected]
        for fut in concurrent.futures.as_completed(futs):
            res = fut.result()
            results.append(res)
            tag = "PASS" if res["passed"] else "FAIL"
            print(f"[EVIP-FORMAL-{tag}] {res['name']:30s} ({res['mode']:5s} d={res['depth']:2d}) {res['elapsed_s']:5.2f}s  [{res['cts']}]", flush=True)
            if not res["passed"]:
                for line in res["tail"]:
                    print("   | " + line)

    results.sort(key=lambda r: r["name"])
    report_path = RUN_DIR / "evip_formal_report.json"
    report_path.write_text(json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8")
    passed = sum(1 for r in results if r["passed"])
    print(f"\nSUMMARY: {passed}/{len(results)} formal targets PASSED. Report: {report_path}")
    return 0 if passed == len(results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
