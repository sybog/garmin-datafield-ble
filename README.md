# ARC - Garmin BLE 数据字段

一个 Connect IQ 数据字段，通过蓝牙低功耗（BLE）将运动数据流式传输到附近的 peripherals。

> **状态：** 积极开发中，尚未就绪可用。

## 功能

- [x] 缓存上次配对结果，重连时跳过重新扫描
- [x] 使用厂商自定义（非 SIG）128 位 UUID 注册 GATT 服务

## 使用 VS Code Monkey C 扩展

前置：安装扩展（`.vscode/extensions.json` 已声明推荐），用 SDK Manager 下载 SDK 与设备模拟器，然后执行一次 `Monkey C: Verify Installation` 确认环境就绪。

### 运行测试

命令面板执行 `Monkey C: Run Tests`（也可在资源管理器中右键文件/目录触发）。它会编译单元测试固件、启动模拟器并询问目标设备；本仓库候选设备见 `.vscode/settings.json` 的 `monkeyC.testDevices`（fenix7x、instinct2）。

### 生成签名密钥

命令面板执行 `Monkey C: Generate a Developer Key`，生成新密钥并自动设为当前密钥（写入 `monkeyC.developerKeyPath`）。本仓库约定使用仓库根的 `developer_key`，生成后把 `monkeyC.developerKeyPath` 指向它，构建与测试签名都走这把钥匙。

### 构建可侧载的 prg

命令面板执行 `Monkey C: Build for Device`，向导中选择设备、输出位置与构建模式（Debug 或 Release 都会产出可在真机运行的 `.prg`）。仓库也已配好构建任务（`tasks.json`，`Ctrl+Shift+B` 选 `monkeyc: fenix7x` / `monkeyc: instinct2`），产物为 `bin/arc-<device>.prg`。

侧载：手表 USB 连接电脑（挂载为磁盘），将 `.prg` 拷贝到设备的 `/GARMIN/APPS` 目录即可。

扩展指南：<https://developer.garmin.com/connect-iq/reference-guides/visual-studio-code-extension>

## 坑点（实测于真机/模拟器）

### BLE

1. **`registerProfile()` 是必须的。** 没有它，CIQ BLE 协议栈在连接后不会自动发现服务，`getService()` 返回 null，写入会被静默跳过。
2. **`WRITE_TYPE_DEFAULT` 实际上是无响应写入。** 当 peripheral 的特征只声明了 `.write`（有响应写入）时，无响应的命令会在 peripheral 的 ATT 层被丢弃且无响应，而手表端仍报告成功。应使用 `WRITE_TYPE_WITH_RESPONSE` 以匹配特征实际支持的方式。
3. **每次写入硬上限 20 字节。**
4. **`onProfileRegister` 不能用来门控扫描。** 该回调只在扫描或设备配对已启动后才会到达；等它报告成功后再启动扫描，等于等一个只有扫描本身才能触发的回调——死锁。应在注册后立即开始扫描；`onProfileRegister` 仅用于报告非成功状态。

### 模拟器

5. **签名密钥必须与 VS Code 使用的一致（developer_key）。** 模拟器按应用 id + 签名安装；用其他密钥构建的包会被静默丢弃，屏幕继续显示旧代码。线索是 VM 日志 `CIQ_LOG.YML` 中的 `Signature check failed`。
