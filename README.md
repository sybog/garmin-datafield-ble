# garmin-datafield-ble —— 验证 CIQ DataField 能否 scan/connect/write 到手机 peripheral

**本阶段目标（聚焦前半部分）：** 只验证手表上的 CIQ DataField 作为 BLE **central**，能否
`scan → pairDevice → connect → requestWrite` 把跑步实时数据（心率/配速/步频/距离/时间）
写到手机端一个 BLE **peripheral**。手机怎么桥接到眼镜暂时不管。

## 角色与数据流

```
[Enduro 2: CIQ DataField]  --BLE central-->  [iPhone: CBPeripheralManager]
        每秒 requestWrite(11 字节)                     didReceiveWrite 解析并显示
```

为什么是这个方向：CIQ 的 `BluetoothLowEnergy` 模块**只有 central 角色**（官方文档原话
"functionality in the central role"），手表不能广播/当 peripheral，只能反过来——
手机当 peripheral 被手表连。iOS 的 CoreBluetooth 做 peripheral 成熟稳定，比安卓/鸿蒙稳。

## ⚠️ device id：Enduro 2 = `fenix7x`

Enduro 2 与 fēnix 7X **共用同一个 device profile**（`compiler.json` 里
`deviceId: "fenix7x"`，`displayName: "fēnix® 7X / … / Enduro™ 2"`，`deviceGroup: "API level 5.2"`）。
所以 manifest 的 `<iq:product>` 和编译 `-d` 都用 **`fenix7x`**，编出的 prg 能直接装到 Enduro 2。
SDK Manager 里**没有独立的 Enduro 2 可装**，它归在 fenix7x 这个 profile 下。

## 关键 API 事实（已对照官方文档 + 样例核实，并已编译通过）

- 架构：`Application.AppBase`（`entry` 指向它）+ `WatchUi.SimpleDataField`（实现 `compute(info)`）。
- 数据来自 `Activity.Info`：`currentHeartRate`(bpm)、`currentSpeed`(m/s)、`currentCadence`(**rpm**)、
  `elapsedDistance`(米)、`timerTime`(**毫秒**)。
- 连接：`BluetoothLowEnergy.pairDevice(scanResult)`，回调 `onConnectedStateChanged`。
- 发现：`device.getService(stringToUuid(SVC))` → `service.getCharacteristic(stringToUuid(CHR))`。
- 写：`characteristic.requestWrite([... ]b)`（ByteArray 字面量，**≤20 字节**，无需 writeType）。
- 字符串格式化是实例方法 `n.format("%d")`（没有 `String.format` / 静态 `Number.format`）。
- `import` **不支持** `as` 别名；`Iterator.next()` 要 `as BluetoothLowEnergy.ScanResult`。

## 文件

- `manifest.xml` / `monkey.jungle` / `resources/` / `source/runnerble_datafield.mc` —— 手表端 DataField
- `ios/` —— iOS 验证 app（CoreBluetooth peripheral）
- `dev.der` —— 本地签名 key（命令行 build 用；VS Code 插件会用自己的 key）

## 11 字节 payload 编码（手表 write，iOS 解析）

| 偏移 | 长度 | 含义 | 单位 |
|---|---|---|---|
| 0 | 1 | magic `0x52` ('R') | - |
| 1 | 1 | 心率 hr | bpm |
| 2-3 | 2 | 配速 pace（大端） | 秒/公里 |
| 4 | 1 | 步频 cadence | 步/分(rpm) |
| 5-7 | 3 | 距离 distance（大端） | 米 |
| 8-10 | 3 | 活动时间 timerTime（大端） | 秒 |

## 手表端 build & 部署到 Enduro 2

手表 USB 连电脑，模式选 **Garmin**（Settings → System → USB Mode → Garmin）。

**首选：VS Code（已装 monkey-c 插件）**
打开本目录 → 命令面板 → **Connect IQ: Send to Device**。它自动选 device、签名、推送。
若推不动，先退出 Garmin Express（避免抢占 USB），再重试。

**命令行备选**（已验证可编译产出 `bin/runnerble.prg`）：
```sh
SDK="/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262"
"$SDK/bin/monkeyc" -f monkey.jungle -o bin/runnerble.prg -d fenix7x -w -y dev.der
```

手表上：开始一个**跑步（running）活动** → 添加本 DataField（`BLE RUN`）→ 它会开始 BLE 扫描。

## 手机端 build & 运行

见 `ios/README.md`。要点：真机运行，开蓝牙；Info.plist 加 `NSBluetoothAlwaysUsageDescription`。

## 成功判据

iPhone 屏幕上每秒刷新一行 `HR / 配速 / 步频 / 距离 / 时间`，且随你跑步变化
→ 证明「手表读得到 + 连得上 + 写得出去」，本阶段验证通过。

## 已知坑

1. **iOS peripheral 不广播手机本名**：本例用自定义 local name `GARMIN-VERIFY`，手表按它匹配。
2. **别用模拟器验 BLE**：CIQ 模拟器做 BLE 要额外插 nRF52840 dongle，且 SDK 9.2 的模拟器 BLE 桥有已知 bug
   （`onConnectedStateChanged` 永不触发，CIQQA-4692）。BLE 一律真机验。
3. **步频**：无步频传感器/未计算时 `currentCadence` 可能为 null，代码已兜底为 0。
4. **首次连上 iOS 偶发 `service not found`**：iOS 侧 service 还没 `didAdd` 完就被连；手表端重连一次即可。
