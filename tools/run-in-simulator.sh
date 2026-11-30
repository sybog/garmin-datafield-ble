#!/bin/bash
# 把 .prg 注入 Connect IQ 模拟器运行并截图（macOS）。供 agent 调用。
#
# 环境变量（必填，由调用方探测后注入；脚本不猜路径，便于跨机器复用）:
#   CIQ_SDK_BIN   Connect IQ SDK 的 bin 目录（判据：含 `monkeydo` 与模拟器 `ConnectIQ.app`）
#
# 用法: run-in-simulator.sh <prg> <device id> [out.png]   # device id 须与编译该 prg 时一致
#
# 注意: prg 的签名 key 必须与模拟器里已记账的同 id app 一致（项目里用 developer_key），
#       否则模拟器会因签名冲突拒绝覆盖、屏幕仍显示旧代码。

SDK="${CIQ_SDK_BIN:?需先 export CIQ_SDK_BIN=<SDK 的 bin 目录>（含 monkeydo 与 ConnectIQ.app）}"
PRG="${1:?用法: run-in-simulator.sh <prg> <device id> [out.png]}"
DEVICE="${2:?需指定 device id（须与编译该 prg 时的 device id 一致）}"
OUT="${3:-/tmp/ciq-run-$(basename "$PRG" .prg).png}"

[ -x "$SDK/monkeydo" ] || { echo "CIQ_SDK_BIN 下没有 monkeydo: $SDK" >&2; exit 1; }
[ -f "$PRG" ] || { echo "prg 不存在: $PRG" >&2; exit 1; }
PRG="$(cd "$(dirname "$PRG")" && pwd)/$(basename "$PRG")"

WORK="$(mktemp -d /tmp/ciq-run.XXXXXX)"
LOG="$WORK/monkeydo.log"
trap 'rm -rf "$WORK"' EXIT

# 1) 幂等地让模拟器就绪（反复执行不重复启动）：
#    - :1234 已监听 -> 直接复用
#    - simulator 进程在但 :1234 没监听（半死实例）-> 杀干净重开
#    - 没进程 -> open 新启；三者就绪都超时即 fail-fast 退出
is_ready() { lsof -nP -iTCP:1234 -sTCP:LISTEN 2>/dev/null | grep -q simulator; }
wait_ready() { local n="$1"; for _ in $(seq 1 "$n"); do is_ready && return 0; sleep 1; done; return 1; }
if is_ready; then
  echo "模拟器已就绪，复用"
elif pgrep -f 'ConnectIQ.app/Contents/MacOS/simulator' >/dev/null; then
  echo "模拟器进程在但未就绪（半死），杀干净重开..."
  pkill -9 -f 'ConnectIQ.app' 2>/dev/null; sleep 2
  open "$SDK/ConnectIQ.app"
  wait_ready 30 || { echo "模拟器重启后 30s 内仍未在 :1234 就绪，放弃" >&2; exit 1; }
else
  echo "启动模拟器..."
  open "$SDK/ConnectIQ.app"
  wait_ready 30 || { echo "模拟器 30s 内未在 :1234 就绪，放弃" >&2; exit 1; }
fi
PID="$(pgrep -f 'ConnectIQ.app/Contents/MacOS/simulator' | head -1)"

# 2) 注入运行：monkeydo 常驻不退出，后台跑、保留输出、注入成功后即可 kill（app 驻留 VM）
#    VM 设备日志基线（实测）：$TMPDIR/com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML
#    - 正常成功的部署：注入后该日志不新增任何行（基线 = 空增量）
#    - 失败（如签名不符）：追加 "Error: 'Signature check failed ...'" 块
#    判据：取注入前后的日志增量——为空=正常；出现新增（尤其含 Error）即异常线索
CIQLOG="$TMPDIR/com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML"
logmark=0; [ -f "$CIQLOG" ] && logmark=$(wc -c < "$CIQLOG")

echo "注入 $PRG ($DEVICE) ..."
"$SDK/monkeydo" "$PRG" "$DEVICE" >"$LOG" 2>&1 &
MD=$!
sleep 8
kill "$MD" 2>/dev/null
# monkeydo 自身错误（prg 不存在/连不上等）
if grep -qiE "doesn't exist|no such|unable|refused|exception" "$LOG"; then
  echo "注入失败, monkeydo 输出:" >&2; cat "$LOG" >&2; exit 1
fi
# VM 设备日志增量：偏离“正常=空”基线即异常线索
if [ -f "$CIQLOG" ]; then
  new="$(tail -c +"$((logmark+1))" "$CIQLOG")"
  if [ -n "$(printf '%s' "$new" | tr -d '[:space:]')" ]; then
    echo "注入后 VM 设备日志出现新增(正常成功部署此处应为空), 异常线索:" >&2
    printf '%s\n' "$new" >&2
    if printf '%s' "$new" | grep -qi "error"; then
      echo "VM 报错、部署未生效; 签名不符会报 Signature check failed -- 签名 key 必须用 developer_key(与 VS Code 一致)" >&2
      exit 1
    fi
  fi
fi

# 3) 置前台（确保模拟器窗口在当前空间、可被截到）
osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $PID) to true" 2>/dev/null
sleep 1

# 4) 截图：优先按模拟器窗口 id 精确截（避免被前台别的窗口抢），拿不到再退回全屏并告警
cat > "$WORK/ciqwin.swift" <<'SWIFT'
import CoreGraphics
import Foundation
let o = CGWindowListOption(arrayLiteral: .optionOnScreenOnly, .excludeDesktopElements)
if let l = CGWindowListCopyWindowInfo(o, kCGNullWindowID) as? [[String: Any]] {
  for w in l {
    let ow = (w[kCGWindowOwnerName as String] as? String) ?? ""
    if ow.contains("Connect IQ") { print(w[kCGWindowNumber as String] as? Int ?? 0); break }
  }
}
SWIFT
WID="$(swift "$WORK/ciqwin.swift" 2>/dev/null | tr -dc '0-9')"
WID="${WID:-0}"
if [ -n "$WID" ] && [ "$WID" != "0" ]; then
  screencapture -x -o -l "$WID" "$OUT"
  echo "截图(模拟器窗口 id=${WID}): $OUT"
else
  echo "警告: 没拿到模拟器窗口 id,退回全屏截图" >&2
  screencapture -x "$OUT"
  echo "截图(全屏): $OUT"
fi
