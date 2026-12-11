#!/usr/bin/env python3
"""根据正式 RTL 回归产物和 HDMI CTS 合同生成 Markdown 证据矩阵。"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import tomllib


ROOT = Path(__file__).resolve().parents[1]
EVIDENCE_RE = re.compile(r"^(?:MODEL_EQUIVALENT_(?:SERIAL_\w+_PASS|PROFILE_PASS|PASS)|CTS_(?:PHASE2|MATRIX|DYNAMIC|AUDIO)_\w+|CTS730_(?:RESULT|PASS)|TEST_PASS):?[ \t]+[^\r\n]+$", re.MULTILINE)
FAILURE_RE = re.compile(r"^\s*(?:Fatal:|ERROR:)", re.MULTILINE)


def read_bench(run_root: Path, bench: dict) -> tuple[str, list[str]]:
    name = bench["name"]
    run_dir = run_root / name
    try:
        state = json.loads((run_dir / "bench.json").read_text(encoding="utf-8"))
    except FileNotFoundError:
        return "待验证", []
    except (OSError, ValueError):
        return "元数据无效", []

    if state.get("name") != name:
        return "用例名不匹配", []
    status = state.get("status")
    if status not in {"passed", "failed"}:
        return {"running": "运行中"}.get(status, "状态无效"), []
    try:
        log = (run_dir / "run.log").read_bytes()
    except OSError:
        return "缺少日志", []
    if status == "failed":
        # 失败时运行器未签入输出哈希，逐场景日志仅作故障定位。
        text = log.decode("utf-8", errors="replace")
        return "失败（场景日志仅供诊断）", [*EVIDENCE_RE.findall(text), *re.findall(r"^Fatal:.*$", text, re.MULTILINE)]
    if state.get("output_hashes", {}).get("run.log") != hashlib.sha256(log).hexdigest():
        return "日志校验失败", []
    text = log.decode("utf-8", errors="replace")
    markers = bench.get("success_markers", ["TEST_PASS:"])
    if FAILURE_RE.search(text) or not any(marker in text for marker in markers):
        return "日志结论不一致", []
    if re.search(r"^CTS_PHASE2_CONTROL_GAP_FAIL:", text, re.MULTILINE):
        return "部分通过（普通控制段不达标）", EVIDENCE_RE.findall(text)
    return "MODEL_EQUIVALENT", EVIDENCE_RE.findall(text)


def render(contract: dict, benches: dict, run_root: Path) -> str:
    results = {name: read_bench(run_root, bench) for name, bench in benches.items()}
    lines = [
        "# HDMI 1.4b CTS 验证矩阵", "",
        "本报告读取项目回归保存的 `bench.json` 和 `run.log`，校验日志 SHA-256，按合同列出测试与仿真产物。",
        f"回归产物目录：`{run_root.resolve().as_posix()}`。报告不证明产物与其他工作树一致。",
        "运行器默认尝试复用结果，并会重新计算输入指纹。", "",
        "| CTS | 项目范围 | 仿真用例及结果 |", "| --- | --- | --- |",
    ]
    for test in contract["tests"]:
        names = test.get("model_evidence_benches", [])
        planned = test.get("planned_benches", [])
        evidence_rows = [f"`{name}` · {results[name][0]}" for name in names]
        evidence_rows.extend(f"`{name}` · 候选证据，{results[name][0]}" for name in planned)
        evidence = "<br>".join(evidence_rows)
        if test.get("coverage_scope") and test["id"] in {"7-18", "7-29", "7-30"}:
            evidence = "<br>".join(filter(None, (evidence, test["coverage_scope"])))
        if test.get("host_parser_test"):
            evidence = "主机测试需结合所选回归的主机日志核验"
        lines.append(f"| {test['id']} · {test['name']} | {test['disposition']} | {evidence or '—'} |")

    lines.extend(["", "## Phase 2 场景日志", ""])
    for name, (status, markers) in results.items():
        if (name not in {"tb_hdmi_source_protocol_monitor", "tb_hdmi_14b_cts_scoreboard"}
                and not name.startswith(("tb_cts_", "tb_hdmi_cts730_"))):
            continue
        lines.extend([f"### `{name}`", "", f"回归状态 **{status}**", ""])
        if markers:
            lines.extend(["```text", *markers, "```", ""])
    lines.extend([
        "## 实板与认证", "",
        "- CTS 7-1 需要 `BOARD_VERIFIED`。需验证 DDC、HPD 拉低超过 100 ms 后重读 EDID，以及与实际接收端的互操作。",
        "- CTS 7-2 至 7-15 的电气测量需要实板、夹具和仪器。",
        "- `ATC_CERTIFIED` 需要 HDMI 授权测试中心对相应产品和构建出具结果。", "",
    ])
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-root", type=Path, default=ROOT / "build/fpga-flow/tests/rtl")
    parser.add_argument("--output", type=Path, default=ROOT / "docs/cts-1.4b-verification-matrix.md")
    args = parser.parse_args()
    project = tomllib.loads((ROOT / "fpga-project.toml").read_text(encoding="utf-8"))
    contract = json.loads((ROOT / "contracts/hdmi_source_cts.json").read_text(encoding="utf-8"))
    benches = {bench["name"]: bench for bench in project["tests"]["bench"]}
    args.output.write_text(render(contract, benches, args.run_root), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
