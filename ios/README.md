# iOS 验证 app（BLE peripheral）

目的：把 iPhone 变成一个 BLE peripheral（事实标准 Nordic UART Service），接收手表 CIQ DataField
每秒写入的 `"RUN1"` 帧（14 字节）并显示。

## 步骤

1. Xcode 新建 **iOS App**（Swift，iOS 13+，SwiftUI 或 Storyboard 均可）。
2. 把 `VerifyViewController.swift` 加入工程。
3. 设为启动界面（Storyboard 里把 Root View Controller 指过去；或 SwiftUI 里用
   `UIViewControllerRepresentable` 包一下）。
4. **Info.plist** 添加键：
   - `NSBluetoothAlwaysUsageDescription` = `需要蓝牙以接收手表数据`
5. 连接**真机**运行（CoreBluetooth 外设功能模拟器支持差），打开 iPhone 蓝牙。

## 联调

1. iPhone 上运行 app → 屏幕显示「广播中: GARMIN-VERIFY，等待手表连接…」。
2. 手表开始一个 **running** 活动 → 添加 `Runner BLE Verify` DataField。
3. 手表 DataField 按广播里的 **NUS Service UUID** 发现手机 → 连上 → 每秒写入。
4. iPhone 屏幕每秒刷新 `HR / 配速 / 步频 / 距离 / 时间` → 验证通过。

## 若手表连不上，排查顺序

- iPhone 是否在前台、蓝牙已开、app 有蓝牙权限。
- 手表 DataField 是否真在 running 活动里被加载（`onStart` 才会开始扫描）。
- NUS UUID（Service `6E400001-…` / RX `6E400002-…`）两端是否完全一致。
- 手表 BLE 连接数（`getAvailableConnectionCount()`，最多 3）。
- 若手表能连上但 `service not found`：多为 iOS 侧 service 还没 `didAdd` 完就被连；重连一次即可。
