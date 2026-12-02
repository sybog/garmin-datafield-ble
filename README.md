# garmin-datafield-ble —— 验证 CIQ DataField 能否 scan/connect/write 到手机 peripheral

**本阶段目标（聚焦前半部分）：** 只验证手表上的 CIQ DataField 作为 BLE **central**，能否
`scan → pairDevice → connect → requestWrite` 把跑步实时原始数据（心率/速度/步频/距离/时间）
写到手机端一个 BLE **peripheral**。手机怎么桥接到眼镜暂时不管。

## 角色与数据流

```
[Enduro 2: CIQ DataField]  --BLE central-->  [手机对端: BLE peripheral]
        每秒 requestWrite("RUN2" 原始帧, 18 字节)        收到写请求后解析并自行加工
```

为什么是这个方向：CIQ 的 `BluetoothLowEnergy` 模块**只有 central 角色**（官方文档原话
"functionality in the central role"），手表不能广播/当 peripheral，只能反过来——
手机当 peripheral 被手表连。手机侧对端现在走 Android 模拟器方案，见 `android/PLAN.md`
（早期的 iOS / macOS 验证程序已完成使命，仓库里已删除）。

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
  **格式串里不能带字面量**：实测 `"%d:"` 与 `"%02d:"` 都在 VM 里抛 `Invalid Value: Unexpected input to format`（
  尽管文档写的是 printf 风格、支持 flags/width），要补零或拼文字得自己 `n.format("%d") + ":"`。
- `compute()` 的返回类型**不能收窄**：写成 `as Lang.String` 编译报
  `Cannot override '$.Toybox.WatchUi.SimpleDataField.compute' with a different return type`，
  必须原样保留 `Lang.Numeric or Time.Duration or Lang.String or Null`。
- 非限定的 `String` / `Dictionary` 等类型名靠 `import Toybox.Lang` 解析；删 import 前先看全文有没有裸用这些名字。
- `getInitialView()` 的基类返回类型是两种数组形状的 PolyType 联合，给字面量加 `as Array<...>`（
  无论 `View` 依旧 `Views`）都编译不过——typed container 的写法在这一个签名上无法满足。
- `import` **不支持** `as` 别名；`Iterator.next()` 要 `as BluetoothLowEnergy.ScanResult`。

### SimpleDataField 事实（实测）

一手来源：SDK 9.3.0 `bin/api.mir`（类体与文档注释的镜像）；行为部分为模拟器实测 + 社区跨设备实测。

- **公开面只有 `label` / `compute()` / `initialize()`**；`onLayout()` / `onShow()` / `onUpdate()`
  **对 SimpleDataField 不调用**（`WatchUi.View` 文档原话）。布局与绘制全在固件里，用
  SimpleDataField 就插不进手；要自绘只能换 `WatchUi.DataField`。
- **`label` 只在 `initialize()` 里赋值有效**：`label` 是 `public var`，语言层面随时可改，但没有
  重绘钩子去重读它，改了不上屏（本项目两次实测 + 官方坛子 2016/2026 两次独立报告）。
  每秒可变的只有 `compute()` 的返回值。
- **拿不到 `Dc`，因此量不了宽**：量宽 API（`Dc.getTextWidthInPixels()` / `getTextDimensions()`）是
  `Dc` 实例方法，而 `Dc` 无公开构造器（mir 里 `class Dc` 无带参 `<init>`）——只有 `onUpdate(dc)` 会给你
  一个，而 SimpleDataField 永不收到。可用宽度还取决于用户选的布局（1/2/3/4 字段）与屏登曲率遮边。
  **结论：截断长度无法算出，只能经验定。**
- **超长字符串 = 固件单行裁切**（实测 99 字符只显了开头 ≈34 字符）：不换行（即使有 23 个空格断点）、
  无省略号、也不继续缩字号；不崩不乱码。模拟器里是单字段最宽情形，真机多字段布局会更早裁。
- **字体按返回类型选**：返回 `Number` 用大号数字字体，返回 `String` 用小号文本字体，与内容无关
  （实测开头是数字也没换）；label 比 String 值再大一号。社区报过真机某些多字段布局下 String 极小、
  而**模拟器里看不出差别**——字号类观感必须真机验。

## 文件

- `manifest.xml` / `monkey.jungle` / `resources/` / `source/*.mc`（`RunnerBleApp` / `TickField` / `BleCentralDelegate` / `BleProtocol` / `LinkStatus`）—— 手表端 DataField。
  分工：`TickField` 是把每秒 `compute()` 接到一个函数上的通用适配器（不含 BLE 知识，label 由外部灌入）；
  状态→文案的映射在 `BleCentralDelegate`（它才是跨状态存活的对象）；`LinkStatus` 只是 delegate 内部的状态常量。
- `test/BleProtocolTest.mc` —— 帧编码单测（`monkeyc -t` 构建）
- `tools/run-in-simulator.sh` —— 注入 Connect IQ 模拟器并截图
- `tools/device-limits.sh` —— 读本机设备 profile 的执行/内存上限
- `android/` —— 手机侧对端（BLE peripheral）与其实施计划
- `developer_key` —— 本地签名 key（命令行 build 与 VS Code 插件共用，两者必须一致）

## payload 帧编码：NUS RX + "RUN2" magic（手表 write，手机对端解析）

传输走事实标准 **Nordic UART Service**：Service `6E400001-…`、RX(写) `6E400002-…`（central 写→peripheral，
正好匹配「手表 central 写、手机 peripheral 收」的方向）。手表按**广播里的 Service UUID**发现手机（不再按设备名）。
帧首 4 字节 magic 为 ASCII `"RUN2"`(`52 55 4E 32`)——十六进制里直接读出 "RUN2"，末位 `2` 把 schema
版本焊进 magic：改布局就改末位，接收端不认即整帧丢弃，天然 Fail Fast。共 **18 字节**（≤20 硬上限，留 2B 给未来增补字段）。

设计原则：**原始直传**——帧里只有 `Activity.Info` 原值，零派生指标（不算配速、不换单位），语义解释全归手机侧。
两个 `Float` 字段（speed、distance）按其 **IEEE754 float32 位模式**逐字节大端直传（Monkey C 无 float→bits 原语，
`float32Bits()` 用纯精确运算拆解，无 log/pow）；手机侧一行 `Float.fromBits()` 无损还原。整数字段原值，null 落 0。
源单位已核官方 Activity.Info 文档：speed m/s、distance m、timerTime ms。

| 偏移 | 长度 | 含义 | 编码 | 源字段（Activity.Info） |
|---|---|---|---|---|
| 0-3 | 4 | magic `"RUN2"` (`52 55 4E 32`) | - | - |
| 4 | 1 | 心率 hr | u8 bpm | currentHeartRate (bpm) |
| 5 | 1 | 步频 cadence | u8 rpm | currentCadence (rpm) |
| 6-9 | 4 | 速度 speed | **IEEE754 float32 大端** | currentSpeed (m/s) |
| 10-13 | 4 | 距离 distance | **IEEE754 float32 大端** | elapsedDistance (m) |
| 14-17 | 4 | 活动时间 timerTime | u32 大端 ms | timerTime (ms) |

字段为 null 时该槽位写 0（float 即全零 = 0.0f）。u8 槽位超宽按低字节截断（单测锁定）。

### 写节奏与扫描策略（详见 `docs/research/`）

- **单写硬上限 20B**：CIQ API 层 `requestWrite()>20B` 直接抛 `InvalidRequestException`，与 MTU 协商无关，
  两侧都无法提升（`docs/research/ble-mtu-limits.md`）。
- **写不可连发**：上一个写的 `onCharacteristicWrite()` 回调未回来就再 `requestWrite()` 会抛异常；
  delegate 用 `_writePending` 标志串行化，忙时丢帧（下一秒的数据更值钱）。
- **扫描窗口**：一个 15s 窗口，超时即 TIMEOUT 终态（关无线电省电）；连接断开则静默重开同规则的一个
  窗口，UI 三态、四串文本：`scanning... / 设备名 / no device found`，连上了但对端一个名字也没报时显示
  `connected`。设备名不做截断：SimpleDataField 量不了宽、宽度由用户选的布局决定，超宽由固件单行裁掉
  （见上「SimpleDataField 事实（实测）」）。
- **profile 上限 3**：CIQ 无 `unregisterProfile()`，反复启动会耗尽配额；`registerProfile` 已捕获
  `ProfileRegistrationException` 降级（不崩，退化为“永不连上”）。
- **隐藏页推流**：`compute()` 官方措辞无条件"once per second"，社区与 QA 记录一致表明字段不在当前数据页
  也照跑（`docs/research/datafield-compute-lifecycle.md`）——**模拟器无法验证，需真机实测**（≥2 页翻页收包计数）。

## 手表端 build & 部署到 Enduro 2

手表 USB 连电脑，模式选 **Garmin**（Settings → System → USB Mode → Garmin）。

**首选：VS Code（已装 monkey-c 插件）**
打开本目录 → 命令面板 → **Connect IQ: Send to Device**。它自动选 device、签名、推送。
若推不动，先退出 Garmin Express（避免抢占 USB），再重试。

**命令行备选**（已验证可编译产出 `bin/runnerble.prg`）：
```sh
SDK="/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262"
"$SDK/bin/monkeyc" -f monkey.jungle -o bin/runnerble.prg -d fenix7x -w -y developer_key
```

手表上：开始一个**跑步（running）活动** → 添加本 DataField（`BLE RUN`）→ 它会开始 BLE 扫描。

## 手机端（对端）build & 运行

见 `android/PLAN.md`：Android 模拟器里的对端 app 当 peripheral，BLE 无线电走 Mac 上的
BLEForEmulator（监听 `:7877`）。要点：Mac 蓝牙打开、BLEForEmulator 在跑，模拟器里
的对端 app 广播 NUS Service UUID。

## 成功判据

手机对端屏幕上每秒刷新一行 `HR / 速度 / 步频 / 距离 / 时间`（RUN2 原始帧解析），且随你跑步变化
→ 证明「手表读得到 + 连得上 + 写得出去」，本阶段验证通过。**注意：手机侧解析器需同步升级到 RUN2（speed/distance 改 float32）。**

## 已知坑

1. **发现按 Service UUID，不按设备名**：手表只在广播的 Service UUID 列表里匹配 NUS `6E400001-…`；
   对端的 local name 只给人眼看，不参与寻址（对端必须把这个 Service UUID 放进广播）。
2. **别用模拟器验 BLE**：CIQ 模拟器做 BLE 要额外插 nRF52840 dongle，且 SDK 9.2 的模拟器 BLE 桥有已知 bug
   （`onConnectedStateChanged` 永不触发，CIQQA-4692）。BLE 一律真机验。
3. **步频**：无步频传感器/未计算时 `currentCadence` 可能为 null，代码已兜底为 0。
4. **首次连上偶发 `service not found`**：对端的 service 还没注册完就被连上；手表端重连一次即可
   （`retryDiscover()` 每秒会自己重试）。
