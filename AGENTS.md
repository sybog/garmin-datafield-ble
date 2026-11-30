## Garmin Connect IQ：编译

- **device id 由目标表决定、按 SDK 探测**：在 SDK 的 device profile 目录（每个设备一个
  `<id>/compiler.json`）里按 `displayName` / `deviceId` / `deviceGroup` 找目标表，定出 device id；
  manifest 的 `<iq:product id>` 与 `monkeyc -d` 都用它。
- **编译**：`monkeyc -f monkey.jungle -o bin/<name>.prg -d <device id> -w -y <key.der>`；
  会同时产出 `<name>.prg.debug.xml`，调试/部署时与 prg 配套。

## Garmin Connect IQ：模拟器运行

- **一键运行**（脚本不猜 SDK 路径，由调用方探测后注入环境变量）：先探测本机 Connect IQ
  SDK 的 bin 目录（判据：该目录含 `monkeydo` 与模拟器 `ConnectIQ.app`），
  `export CIQ_SDK_BIN=<该目录>`，再跑 `tools/run-in-simulator.sh bin/<name>.prg <device id>`
  （`<device id>` 用编译该 prg 时同一个）。
  脚本自动起模拟器、注入运行、截图到 `/tmp/ciq-run-<name>.png`，读图判断 UI；
  缺 `CIQ_SDK_BIN` 即报错退出。
- **它背后的命令**（脚本已封装）：`open "<SDK>/bin/ConnectIQ.app"` 起模拟器（监听 `:1234`，
  VM 屏幕暗着也行、注入时会点亮）→ `monkeydo bin/<name>.prg <device id>` 注入运行 →
  `osascript` 置前台 + `screencapture` 截图。
- **monkeydo 行为**（实测）：成功也**零输出**、push 后**常驻不退出**——脚本已后台跑它、
  注入后 kill（app 驻留 VM、kill 不影响）。**成败看截图，别看输出。**
- **限制**：模拟器只跑 push 的 app / widget / 表盘。datafield 会以独立 app 形式跑
  （`onStart` / `getInitialView` / `compute` 都会执行，能渲染出字段），但没有宿主 activity、
  且 BLE 桥有 bug（`CIQQA-4692`，`onConnectedStateChanged` 不触发）——BLE 功能只能真机验。

## Garmin Connect IQ：真机运行

- **真机安装走 MTP 文件传输**：新款 Garmin 连电脑时走 MTP、不挂载磁盘；用 MTP 工具
  把 `.prg` 放进手表的 `Internal Storage/GARMIN/APPS/`（macOS 可用 **OpenMTP**）。
  操作前提：手表 USB 模式切到 **MTP**（或连电脑时批准弹出的数据连接提示），并先退出 Garmin Express。
- **真机验证 app 已装**：手表上 `Activities & Apps → 选活动 → 活动设置 → Data Screens → Layout → Data Fields`
  里出现该字段名即成功。
