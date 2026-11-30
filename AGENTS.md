## Garmin Connect IQ：设备识别与真机部署

- **device id 以 SDK 为准**：判断某款表用哪个 device id，读 SDK 里 device profile 的
  `~/Library/Application Support/Garmin/ConnectIQ/Devices/<id>/compiler.json`，看
  `deviceId` / `displayName` / `deviceGroup`。
- **Enduro 2 与 fēnix 7X 共用同一 device profile**，device id 是 `fenix7x`。
  manifest 的 `<iq:product id>` 与 `monkeyc -d` 都写 `fenix7x`；编出的 `.prg` 可直接装到 Enduro 2。
- **编译**：`monkeyc -f monkey.jungle -o bin/<name>.prg -d fenix7x -w -y <key.der>`；
  会同时产出 `<name>.prg.debug.xml`，调试/部署时与 prg 配套。
- **工具分工**：`monkeyc` 只编译；`monkeydo` / `mdd` 和 debug server（`DebugAdapterProtocol`）
  面向**模拟器**。
- **macOS 真机安装走 MTP 文件传输**：新款 Garmin（含 Enduro 2）连 Mac 时走 MTP、不挂载磁盘，
  用 **OpenMTP** 把 `.prg` 放进手表的 `Internal Storage/GARMIN/APPS/`。
  操作前提：手表 USB 模式切到 **MTP**（或连电脑时批准弹出的数据连接提示），并先退出 Garmin Express。
- **真机验证 app 已装**：手表上 `Activities & Apps → 选活动 → 活动设置 → Data Screens → Layout → Data Fields`
  里出现该字段名即成功。
