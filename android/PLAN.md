# Android 模拟器对端 —— 实施计划（分支 feature/android-emulator-peer）

## 目标
用 **Android 模拟器 + BLEForEmulator** 当「手机侧 BLE peripheral」，替代现有 iOS/macOS 验证程序，
让真 Garmin 手表(central)能连上并每秒写遥测，从而快速推进手表 datafield 的联调，
不必再维护 iOS/macOS 那套验证 app。

## 链路（本分支走的就是这条）
```
真 Garmin 手表 (Enduro2, BLE central)
   │  BLE 空口
   ▼
Mac Studio 真实蓝牙无线电
   │  CoreBluetooth
   ▼
BLEForEmulator (macOS 菜单栏 app, 监听 :7877)
   │  TCP  10.0.2.2:7877
   ▼
Android 模拟器里的对端 app (BLE peripheral)  ← 本分支要写的
```
说明：本方案 BLE 的一端是**真手表**，绕开了 Garmin 模拟器 BLE 桥的 bug（CIQQA-4692）。

## 已确认事实（明天直接照此推进，勿重查）
- **真相源 = 手表侧 `source/RunnerField.mc` + `source/BleCentralDelegate.mc`**：手表是 central，扫描广播里 Service UUID
  `6e400001-b5a3-f393-e0a9-e50e24dcca9e`(NUS) 匹配 → 连上 → 每秒向 RX 特征
  `6e400002-b5a3-f393-e0a9-e50e24dcca9e` `requestWrite` 14 字节（`WRITE_TYPE_DEFAULT`，带响应）。
- **帧布局（magic "RUN1" = 52 55 4E 31，共 14 字节）**：
  `magic[4] + hr(1) + pace秒/公里 BE16(2) + cad rpm(1) + dist米 BE24(3) + time秒 BE24(3)`（详见根 README 表）。
- **旧 `ios/` `macos/` 验证程序的 UUID(`7A1B...`) 已过时作废**，Android 一律以手表侧 NUS 为准。
- **BLEForEmulator Android 库 API（已读源码确认）**：
  - JitPack 依赖 `com.github.engelon:BLEForEmulator:v0.1.1`；minSdk 26；需 `INTERNET` 权限。
  - peripheral 流程：`BLEBridge().connect()` → 等 `BridgeEvent.BridgeReady` →
    `startAdvertising(serviceUuids, localName, [AdvertiseCharacteristic(serviceUuid, characteristicUuid, properties, permissions)])`
    → `ConnectionRequestReceived`(手表连上) → `CharacteristicWriteReceived`(`.value: ByteArray` 即帧)。
  - **坑1**：必须等 `BridgeReady` 再发第一条命令，否则静默失败。
  - **坑2**：回调在后台线程，更新 UI 要 `runOnUiThread`。
  - **坑3**：`BridgeReady` 实际字段是 `bluetoothState`（库 README 表里写 `protocolVersion` 是错的，以源码为准）。
- **环境现状**：本机 JDK 25，**无 Android SDK / gradle / adb / emulator / AVD**。
  JDK 25 跑不动 Gradle 8.x（需 JDK ≤21）→ 推荐用 **Android Studio**（自带 JDK+SDK）打开工程；
  命令行路线则用 `sdk` 装 JDK 21 + Android cmdline-tools。

## 已完成
- 分支 `feature/android-emulator-peer`。
- 起草源码（已提交）：
  - `android/app/src/main/java/com/example/runnerblepeer/Telemetry.kt` —— 14 字节帧解析 + 渲染。
  - `android/app/src/main/java/com/example/runnerblepeer/MainActivity.kt` —— peripheral + 广播 + 收写 + 极简 UI（代码构建 View，无 AppCompat/Compose）。

## 待办（按序）
1. **补全 Gradle 工程**：`settings.gradle.kts`、root + `app/build.gradle.kts`、`gradle.properties`、
   `gradle/wrapper/gradle-wrapper.properties`、`gradlew`(+jar)、`AndroidManifest.xml`、`res/values/strings.xml`。
   - 选型建议：AGP 8.5.x + Gradle 8.7 + Kotlin 1.9.x + compileSdk 34 + minSdk 26。
   - 依赖用 `implementation`（验证 app 不上生产，避免 `debugImplementation` 导致 release 变体编译失败）。
2. **装工具链（二选一）**：
   - A.（推荐）装 Android Studio → 打开 `android/` → sync 自动下 gradle+SDK → 建 AVD(Pixel / API 34) → Run。
   - B. 命令行：`sdk` 装 JDK 21 + 下 cmdline-tools + `sdkmanager` 装 `platform-tools`、`platforms;android-34`、
     `build-tools`、`emulator`、system-image，再建 AVD。
3. **BLEForEmulator macOS 端**：装/起菜单栏 app，确认 `:7877` 监听、Mac 蓝牙 on（brew 或从仓库 build）。
4. 装对端 app 到模拟器并启动，确认显示「广播中…」。
5. **验证桥真的通**：用 nRF Connect（另一台设备/或 mac 上工具）扫到 `GARMIN-PEER` + service `6E400001`，
   证明 Mac 真实 radio 在广播 NUS。
6. **真机联调**：手表跑步活动加 `BLE RUN` datafield → 手表连上 → app 每秒刷新 HR/配速/步频/距离/时间 = 成功。
7. 更新根 `README.md`：新增「Android 模拟器对端」链路，把 `ios/` `macos/` 标注为旧/过时。

## 已知风险
- BLEForEmulator 多一跳 TCP，时序敏感流程略异于真机（库自述），当快速反馈用，最终仍以真机为准。
- 手表首次连上偶发 `service not found`（旧 iOS 也遇到），手表重连一次即可。
