#!/bin/bash
# 把 .prg 注入 Connect IQ 模拟器运行并截图（macOS）。供 agent 调用。
#
# 环境变量（必填，由调用方探测后注入；脚本不猜路径，便于跨机器复用）:
#   CIQ_SDK_BIN   Connect IQ SDK 的 bin 目录（判据：含 `monkeydo` 与模拟器 `ConnectIQ.app`），
#                 由调用方按本机实际情况探测后注入；脚本不预设任何平台路径。
#
# 用法: run-in-simulator.sh <prg> <device id> [out.png]   # device id 须与编译该 prg 时一致

SDK="${CIQ_SDK_BIN:?需先 export CIQ_SDK_BIN=<SDK 的 bin 目录>（含 monkeydo 与 ConnectIQ.app）}"
PRG="${1:?用法: run-in-simulator.sh <prg> [device] [out.png]}"
DEVICE="${2:?需指定 device id（须与编译该 prg 时的 device id 一致）}"
OUT="${3:-/tmp/ciq-run-$(basename "$PRG" .prg).png}"

[ -x "$SDK/monkeydo" ] || { echo "CIQ_SDK_BIN 下没有 monkeydo: $SDK"; exit 1; }
PRG="$(cd "$(dirname "$PRG")" && pwd)/$(basename "$PRG")"

# 1) 起模拟器（未运行则 open，等它监听 :1234）
if ! pgrep -f 'ConnectIQ.app/Contents/MacOS/simulator' >/dev/null; then
  echo "启动模拟器..."
  open "$SDK/ConnectIQ.app"
  for _ in $(seq 1 30); do
    lsof -nP -iTCP:1234 -sTCP:LISTEN 2>/dev/null | grep -q simulator && break
    sleep 1
  done
fi
PID="$(pgrep -f 'ConnectIQ.app/Contents/MacOS/simulator' | head -1)"

# 2) 注入运行：monkeydo 常驻不退出，故后台跑、注入成功后即可 kill（app 驻留 VM）
echo "注入 $PRG ($DEVICE) ..."
"$SDK/monkeydo" "$PRG" "$DEVICE" >/dev/null 2>&1 &
MD=$!
sleep 8
kill "$MD" 2>/dev/null

# 3) 置前台 + 截图
osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $PID) to true" 2>/dev/null
sleep 1
screencapture -x "$OUT"
echo "截图: $OUT"
