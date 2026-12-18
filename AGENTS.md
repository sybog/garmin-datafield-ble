# Connect IQ 命令行

## 环境准备

不要假定任何环境变量或 `.env` 已存在。先检测是否就绪：`command -v monkeyc monkeydo connectiq >/dev/null` 全部命中则直接跳到「编译」；否则按下面两步发现并配置 SDK。

1. 自动发现 SDK。ConnectIQ 把当前 SDK 路径写入配置目录下的 `current-sdk.cfg`；配置目录按平台为 macOS `~/Library/Application Support/Garmin/ConnectIQ`、Linux 为 `~/.Garmin/ConnectIQ`：

   ```bash
   case "$(uname)" in
     Darwin) cfg="$HOME/Library/Application Support/Garmin/ConnectIQ" ;;
     Linux)  cfg="$HOME/.Garmin/ConnectIQ" ;;
   esac
   sdk="$(cat "$cfg/current-sdk.cfg" 2>/dev/null)"
   [ -d "$sdk/bin" ] || sdk="$(ls -d "$cfg"/Sdks/connectiq-sdk-*/ 2>/dev/null | sort -V | tail -1)"
   export CONNECTIQ_SDK="$sdk" PATH="$sdk/bin:$PATH" DEV_KEY="$PWD/developer_key"
   ```

   完成标准：`command -v monkeyc` 成功。仍失败则说明 SDK 未安装，让用户用 Connect IQ SDK Manager 安装后重试。

2. 发现成功后，询问用户是否把这几行 `export`（`CONNECTIQ_SDK`、`PATH`、`DEV_KEY`）写入仓库根的 `.env` 以便下次复用；用户同意才写，并在 `.gitignore` 确认 `.env` 被忽略。

`DEV_KEY` 指向仓库根的 `developer_key`（RSA 私钥，PKCS#8 DER，`-y` 签名用）。缺失时生成：`openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -outform DER -out developer_key`（须 PKCS#8 DER，GUI 走 VS Code 命令 `Monkey C: Generate a Developer Key`）。设备 id 见 `manifest.xml` 的 `<iq:product id="...">`。

## 编译

```bash
monkeyc -o bin/<name>.prg -f monkey.jungle -y "$DEV_KEY" -d <device> -l 3 -w
```

- `-f monkey.jungle`：jungle 入口，`base.sourcePath` 已含 `domain` 与 `test`。
- `-o` 输出 `.prg`，`-y` 签名，`-d` 目标设备。
- `-l 3`（strict 类型检查）与 `-w` 是本项目约定，取自 `.vscode/settings.json`。
- `-g`（关键调试选项）：编译时把内部表示（权限、模块/符号表、字节码 `DATA` 段）打到 stderr，用于分析编译产物与调优，不改变 `.prg`；输出较长，重定向后查看，如 `monkeyc ... -g 2> dump.txt`。

> 其余参数见 `monkeyc -h`。

## 测试

应用内单元测试（manifest `type=datafield`），两步。先 `connectiq` 启动模拟器，`monkeydo` 才能连上。

1. 编译测试固件：加 `--unit-test`（≡ `-t`），输出名约定 `test_<device>_<name>`：

   ```bash
   monkeyc -o bin/test_<device>_<name>.prg -f monkey.jungle -y "$DEV_KEY" -d <device> -l 3 --unit-test
   ```

2. 在模拟器上运行：

   ```bash
   monkeydo bin/test_<device>_<name>.prg <device> -t          # 全部测试
   monkeydo bin/test_<device>_<name>.prg <device> -t <test>   # 指定单个测试
   ```

> `monkeydo` 其余选项见无参运行。
