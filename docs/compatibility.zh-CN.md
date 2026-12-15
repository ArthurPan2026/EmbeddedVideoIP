# 版本兼容与迁移

[English](compatibility.md) · **简体中文**

产品 2.0.0 的 Vivado 标识为 `ArthurPanFPGA:video:embedded_video_ip:2.0`，coreRevision 为 5。产品版本和接口标识各自独立。硬件包与 PS 库应取自同一次发布。

## 从 1.0.4 迁移

先保存原工程。记录旧模式、时钟和连接，替换旧 XCI 并重新连接接口。旧工程不能自动升级。移除源选择、像素格式、步长、帧起始地址和缩放几何寄存器的写入，改用配套 VideoOut API。帧缓冲管理和缩放由接入工程负责。旧 GUI 工程仅供追溯，避免同时载入过时的 Catalog 条目。

## 显示设备策略

- DVI-only 只提供 RGB 和 DVI 帧格式，保留已编入的输出模式。有效 EDID 缺少 HDMI VSDB 时按正常 DVI 设备处理。
- HPD 低表示设备断开，关闭输入并等待。有效 EDID 与编译能力没有交集时返回 NO_COMMON_MODE。
- HPD 高且读取或校验连续三次失败时，VideoOut_UpdateConnection 返回 DVI_FALLBACK。先将上游改为 640×480，再提交 VIC 1 和 DVI 安全设置。

[组合接口](composite-ip-api.zh-CN.md) · [缩放器接入](vpss-integration.zh-CN.md)
