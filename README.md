# TangoInnos Host-Only OTA Firmware Cloud Catalog

30 系列 × 5 子系列（共 150 个通道）统一主机无线升级（Host-Only OTA）云端目录仓库，配合 **Tango Air** 客户端使用。

## 日常一键发布命令（Windows PowerShell）

在本仓库根目录执行一条命令即可完成固件归档、SHA-256 校验计算、`catalog.json` 更新并自动推送上线：

```powershell
.\publish_firmware.ps1 `
  -Channel fire4000_sub0 `
  -Version 2.1.4 `
  -FirmwareFile "D:\固件输出\v2.1.4_Tango.hex" `
  -Notes "• 优化测距速度与稳定性" `
  -Push
```

## 常用通道名参考

| 通道名 (`-Channel`) | 产品系列 | 说明 |
| :--- | :--- | :--- |
| `fire2000_sub0` ~ `fire2000_sub4` | FIRE2000 (`0x2000`) | 标准版及衍生子系列 1~4 |
| `fire4000_sub0` ~ `fire4000_sub4` | FIRE4000 (`0x4000`) | Tango 标准版及衍生子系列 1~4 |
| `fire8000_sub0` ~ `fire8000_sub4` | FIRE8000 (`0x8000`) | 标准版及衍生子系列 1~4 |
| `henrich_env_sub0` | Henrich 环境传感器 (`0x0400`) | 暂无衍生 |
| `henrich_anemo_sub0` | Henrich 风速计集成环境传感器 (`0x0500`) | 暂无衍生 |
| `daylight_scope_sub0` | 白光瞄准 (`0x0600`) | 暂无衍生 |
| `fire_control_scope_sub0` | 火控瞄准镜 (`0x0700`) | 暂无衍生 |

> 其余 `#08 ~ #30` 系列通道均已按 `series08_sub0` ~ `series30_sub4` 预置在 `catalog.json` 中。
