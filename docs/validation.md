# 验证与验收

## 回归范围

| 层级 | 检查内容 |
|---|---|
| PS 主机 | EDID 与编译能力交集、HPD 重试、DVI 回退、库安装 |
| AXI Video | RBG 直通、背压、SOF/EOL、尺寸变化及 AXI-Lite 提交 |
| HDMI | 四档时序、InfoFrame、音频、ACR、TMDS、DVI 帧格式 |
| Vivado | VLNV 2.0 打包、Catalog 实例化、参数与端口、全模式综合和实现 |

发布验证覆盖全模式组合。单独核对 HDMI 音频、YCbCr 和 DVI-only 裁剪。接入工程另行记录 VPSS、板级约束、部署和显示互操作结果。

## XGUI 组合验证

8 种模式掩码、DVI-only 开关、音频开关、5 个采样率、2 种色度和 2 种 YCbCr 范围组成 640 个状态。Z3 检查尺寸、掩码及选项依赖，测试矩阵调用真实 Tcl 回调。Vivado Catalog 在两种链路能力下各检查八种模式掩码和音频端口。

```sh
python3.15 -m pip install -r tools/requirements-xgui-formal.txt
python3.15 tools/verify_xgui_formal.py --output build/fpga-flow/xgui-formal-proof.json
python3.15 -m unittest discover -s tests/host
```

## 证据与限制

保存源码身份、Vivado 版本、目标器件、参数组合、运行编号和产物 SHA-256。11 月的旧缩放器测试只适用于历史接口。dev.18 和 dev.28 的打包及接入回归验证了当时的产物，不能替代当前版本实测。

[CTS 验证矩阵](cts-1.4b-verification-matrix.md)由工具生成。数字验证、整机实板观测、电气测试和正式认证分别记录。详见[HDMI 规范说明](hdmi-1.4b-conformance.md)。
