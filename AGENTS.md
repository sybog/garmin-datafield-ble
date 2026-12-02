## Garmin Connect IQ：写代码与查 API

- **注释从简**：本仓库不是库，`.mc` 里不写 `//!` API 文档块。平台事实与踩坑只进 README 的两份
  事实清单（单一出处），代码里最多留一行 `//` 说清“为什么必须这样写”（删了会让人误删保护的那一类）。
- **写 / 改 `.mc` 先读 README 的「关键 API 事实」与「SimpleDataField 事实（实测）」**：那
  里是编译器与 VM 会直接拒的硬约束，照拄比试错便宜。
- **查 API 先翻本机 SDK，别上网搜**：`<SDK>/doc/Toybox/**/*.html` 是离线 API 文档；
  `<SDK>/bin/api.mir` 里有每个类的**真实成员表**（`public var`、构造器有无参数、方法全集）
  与未渲染的文档注释。判“这个 API 到底有没有 / 能不能”用它，比网页与社区答复可靠。
  例：`api.mir` 里 `class SimpleDataField` 只有 `label`/`compute`/`initialize`，`class Dc` 无带参构造器。

## Garmin Connect IQ：编译

- **device id 直接用设备名**：就是 manifest `<iq:product id>` 的值（本项目 `fenix7x`），
  `monkeyc -d` 与 `monkeydo` 都用它。
- **编译（签名 key 是关键）**：`monkeyc -f monkey.jungle -o bin/<name>.prg -d <device id> -w -y developer_key`；
  会同时产出 `<name>.prg.debug.xml`。**签名 key 必须用项目根目录的 `developer_key`、与 VS Code 插件一致**——
  用别的 key（如旧的 `dev.der`）签名，模拟器会按 `app id+签名` 记账、判签名冲突而拒绝覆盖，
  屏幕会一直显示旧代码。
- **`(:debug)` / `(:release)` 由 `-r` 切换**：不带 `-r` 就是 debug build，`(:debug)` 代码
  （本项目即 `debugLog()` / `logScanResult()`）会进产物；加 `-r` 编译才整段剥掉。
  实测判据：`strings bin/<name>.prg | grep 'ble: scan#'` 在 debug 产物里有、`-r` 产物里没有。

## Garmin Connect IQ：watchdog 与内存上限

设备 profile 目录 `~/Library/Application Support/Garmin/ConnectIQ/Devices/<device id>/`
（Windows `%APPDATA%\Garmin\ConnectIQ\Devices`，可用 `CIQ_DEVICES_DIR` 覆盖）。
`tools/device-limits.sh [-v] [device id...]` 一条命令列全本机的数、按 watchdog 预算升序：
最紧的那行就是该拿来当性能与内存基线的机型。

- **watchdog 数语句，不数时间**：VM 一次执行超预算即抛 `Watchdog Tripped Error - Code Executed
  Too Long`（该字符串在模拟器二进制 `ConnectIQ.app/Contents/MacOS/simulator` 里）。每机型一个
  数，读 `<id>/simulator.json` 的 `watchdogCount`。判它是计数不是墙钟的硬证据：同一段代码在
  D2 Bravo / Fenix 3 触发、在 Fenix 5 正常。单位 Garmin 官方未公布。跨机型量级（论坛统计、
  非官方）：老机型 80 000 → 近年机型 120 000–240 000 → Edge 大屏 2 500 000。
- **一份预算 = 一次 VM 入口**：从回调 `return` 才结清。把长活儿拆成 helper 函数在循环里调，
  语句照旧累计；切到下一个 timer tick 才是真缓解。
- **`watchdogCount` 是模拟器的数**：真机预算未公开，论坛有真机触发、模拟器放行的报告；
  用它比机型的相对宽严。
- **内存上限读 `<id>/compiler.json` 的 `appTypes[].memoryLimit`**（9.3.0 里该文件在），按 app
  type 分档。**编译后代码体积与已加载资源都计入这个数**，且老机型比本机低一个量级——
  卡住老机型支持的是内存。
- **算术够不着 watchdog**：一次 compute 级的编码是几百条语句量级，预算是它的百倍到千倍。
  真正触发它的是随活动时长增长的循环、大数组排序、深递归、`(:test)` 里跑大数据夹具。
- **剖析器量不到 watchdog**：`File → View Profiler`（真机 `monkeyc -k` 出 `<appname>.PRF`）
  报的是时间 us；语句数与时间跨机型不成正比，剖析器用来看卡顿与功耗。

## Garmin Connect IQ：模拟器运行

- **一键运行**（脚本不猜 SDK 路径，由调用方探测后注入环境变量）：先探测本机 Connect IQ
  SDK 的 bin 目录（判据：该目录含 `monkeydo` 与模拟器 `ConnectIQ.app`），
  `export CIQ_SDK_BIN=<该目录>`，再跑 `tools/run-in-simulator.sh bin/<name>.prg <device id>`
  （`<device id>` 用编译该 prg 时同一个）。
  脚本自动起模拟器、注入运行、截图到 `/tmp/ciq-run-<name>.png`，读图判断 UI；
  缺 `CIQ_SDK_BIN` 即报错退出。
- **反复执行要幂等**：脚本会先判 `:1234` 是否已监听——已就绪直接复用、**不重复 `open`**；
  若 simulator 进程在但 `:1234` 没监听（半死实例），先杀干净再重开。杀模拟器要用
  `pkill -9 -f 'ConnectIQ.app'` 杀整个 app；只 `pkill -f 'MacOS/simulator'` 只杀子进程、
  易残留半死实例，导致 `open` 又复用它、`:1234` 迟迟不就绪。
- **部署成败看 VM 设备日志**：`$TMPDIR/com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML`（Spotlight 不索引的隐藏路径）。
  实测基线：**正常成功的部署不会新增任何行**；失败会追加 `Error: '...'` 块（签名不符就是 `Signature check failed on file: <NAME>`）。
  脚本已据此 fail-fast：注入前后取该日志增量，为空=正常，出现新增（尤其含 `Error`）即报错并贴出原文。
  排查时先 `tail` 这个文件，比看 `monkeydo` 输出可靠得多（签名冲突不回传给 `monkeydo`、也不弹 UI，只写这里）。
- **它背后的命令**（脚本已封装）：`open "<SDK>/bin/ConnectIQ.app"` 起模拟器（监听 `:1234`，
  VM 屏幕暗着也行、注入时会点亮）→ `monkeydo bin/<name>.prg <device id>` 注入运行 →
  `osascript` 置前台 + `screencapture` 截图。
- **改了代码模拟器却还显示旧值 = 签名 key 不对**：模拟器按 `app id + 签名` 记账安装，
  同 id 即使 bump version 也不覆盖；必须用 `developer_key`（同 VS Code）签名再 push 才会刷新。
  临时排查可临时换全新 app id 强制加载，但日常就用 `developer_key`。
- **monkeydo 行为**（实测）：成功通常**零输出**、push 后**常驻不退出**——脚本已后台跑它、
  注入后 kill（app 驻留 VM、kill 不影响）；脚本会把输出落日志、遇错误关键字即 fail-fast 退出。
  **最终成败仍以截图为准。**
- **限制**：模拟器只跑 push 的 app / widget / 表盘。datafield 会以独立 app 形式跑
  （`onStart` / `getInitialView` / `compute` 都会执行，能渲染出字段），但没有宿主 activity、
  且 BLE 桥有 bug（`CIQQA-4692`，`onConnectedStateChanged` 不触发）——BLE 功能只能真机验。

## Garmin Connect IQ：真机运行

- **真机安装走 MTP 文件传输**：新款 Garmin 连电脑时走 MTP、不挂载磁盘；用 MTP 工具
  把 `.prg` 放进手表的 `Internal Storage/GARMIN/APPS/`（macOS 可用 **OpenMTP** 或 `libmtp` 命令行）。
  操作前提：手表 USB 模式切到 **MTP**（或连电脑时批准弹出的数据连接提示），并先退出 Garmin Express。
- **真机验证 app 已装**：手表上 `Activities & Apps → 选活动 → 活动设置 → Data Screens → Layout → Data Fields`
  里出现该字段名即成功。

## Garmin Connect IQ：MTP 命令行操作（libmtp）

前置：`brew install libmtp`，手表 USB 模式为 MTP，**OpenMTP 必须关闭**（否则设备被占用报 `libusb_claim_interface() = -3`）。

### 列出文件（找 CIQ_LOG.YML 等）

```bash
mtp-filetree 2>&1 | grep -i "CIQ_LOG\|Apps"
# 输出示例：
#   16777229 Apps
#     16778048 CIQ_LOG.YML
```

### 读取手表日志

```bash
# 用 mtp-filetree 拿到的 file_id
mtp-getfile <file_id> /tmp/CIQ_LOG.YML
```

日志内容：只记录**崩溃/异常**（`Error: ...`），`System.println` 不写入此文件。
正常运行的 app 不会新增日志行。

### 部署 PRG 到手表

```bash
# 第二个参数是目标目录（带前导斜杠，不带文件名），文件名自动取本地 basename
cd <project_root> && mtp-sendfile bin/<name>.prg /GARMIN/Apps
# 成功输出：New file ID: <id>
```

注意：
- 路径必须是 `/GARMIN/Apps`，不能写成 `/GARMIN/Apps/runnerble.prg`（否则报 `Parent folder could not be found`）
- 同 app id + 同签名 key = 自动覆盖；签名不同 = 静默失败（手表日志会出现 `Signature check failed`）
- 手表开始活动后会断开 MTP，需重新插拔 USB 才能再操作
- `mtp-detect` 可确认设备连接：`mtp-detect 2>&1 | grep -i "Model\|Found"`
