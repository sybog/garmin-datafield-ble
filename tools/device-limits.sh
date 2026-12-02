#!/bin/bash
# 列出本机已安装 Connect IQ 设备 profile 的 watchdog 语句预算与各 app type 内存上限。
# 用途：挑性能/内存基线机型（按预算升序，最紧的排最前），以及判断某机型能不能装下这个 app。
#
# 环境变量（可选）:
#   CIQ_DEVICES_DIR   设备 profile 目录。默认 macOS 的
#                     ~/Library/Application Support/Garmin/ConnectIQ/Devices
#                     （Windows 为 %APPDATA%\Garmin\ConnectIQ\Devices）
#
# 用法: device-limits.sh [-v] [device id...]     # 不给 device id = 全部已安装机型
#         -v  额外打印 app 存储容量与图形资源池
#
# 两个数的出处（脚本只是把它们读出来，别处不必抄录）:
#   <id>/simulator.json  watchdogCount               VM 一次入口可执行的语句预算
#   <id>/compiler.json   appTypes[].memoryLimit      每种 app type 的 RAM 上限（字节）
#
# 注意: watchdogCount 是模拟器 profile 里的数；真机的预算 Garmin 未公开，可能更严。

DEVICES="${CIQ_DEVICES_DIR:-$HOME/Library/Application Support/Garmin/ConnectIQ/Devices}"
[ -d "$DEVICES" ] || { echo "设备 profile 目录不存在: ${DEVICES}（可用 CIQ_DEVICES_DIR 指定）" >&2; exit 1; }
command -v python3 >/dev/null || { echo "需要 python3 解析 profile JSON" >&2; exit 1; }

VERBOSE=0
[ "${1:-}" = "-v" ] && { VERBOSE=1; shift; }

DEVICES="$DEVICES" VERBOSE="$VERBOSE" python3 - "$@" <<'PY'
import json, os, sys

root = os.environ["DEVICES"]
verbose = os.environ["VERBOSE"] == "1"
want = [a.lower() for a in sys.argv[1:]]
APP_TYPES = ["datafield", "watchFace", "watchApp", "background", "glance"]

installed = sorted(d for d in os.listdir(root) if os.path.isdir(os.path.join(root, d)))
if want:
    missing = [w for w in want if w not in installed]
    if missing:
        print("未安装的机型: " + ", ".join(missing), file=sys.stderr)
        print("已安装: " + ", ".join(installed), file=sys.stderr)
        sys.exit(2)
    installed = [d for d in installed if d.lower() in want]

if not installed:
    print("该目录下没有设备 profile: " + root, file=sys.stderr)
    print("先在 SDK Manager 里装一个设备 profile，或用 CIQ_DEVICES_DIR 指到正确目录", file=sys.stderr)
    sys.exit(1)

rows, skipped = [], []
for d in installed:
    sim, cmp_ = os.path.join(root, d, "simulator.json"), os.path.join(root, d, "compiler.json")
    try:
        sj = json.load(open(sim))
    except (OSError, ValueError):
        skipped.append(d)
        continue
    mem = {}
    storage = graphics = None
    if os.path.exists(cmp_):
        try:
            cj = json.load(open(cmp_))
            mem = {a.get("type"): a.get("memoryLimit") for a in cj.get("appTypes", [])}
        except (OSError, ValueError):
            pass
    storage = sj.get("appStorageCapacity")
    graphics = sj.get("graphicsResourcePoolSize")
    rows.append((sj.get("watchdogCount"), d, mem, storage, graphics))

# 预算升序 = 最紧的机型在最前；没有 watchdogCount 的排最后
rows.sort(key=lambda r: (r[0] is None, r[0] or 0, r[1]))

hdr = ["DEVICE", "WATCHDOG"] + [t.upper() for t in APP_TYPES]
if verbose:
    hdr += ["STORAGE", "GFXPOOL"]
kb = lambda v: "-" if v is None else "%dK" % (v // 1024)
cells = lambda r: [r[1], "-" if r[0] is None else str(r[0])] + [kb(r[2].get(t)) for t in APP_TYPES] \
    + ([kb(r[3]), kb(r[4])] if verbose else [])

table = [hdr] + [cells(r) for r in rows]
widths = [max(len(row[i]) for row in table) for i in range(len(hdr))]
for n, row in enumerate(table):
    print("  ".join(c.ljust(widths[i]) for i, c in enumerate(row)).rstrip())
    if n == 0:
        print("  ".join("-" * w for w in widths))

print("\nWATCHDOG = watchdogCount（VM 语句预算，非时间）；内存列 = memoryLimit，K = KB（含编译后代码与已加载资源）。")
print("WATCHDOG 取自 simulator.json，是模拟器的数；真机预算未公开，可能更严。")
if skipped:
    print("跳过（无 simulator.json）: " + ", ".join(skipped), file=sys.stderr)
PY
