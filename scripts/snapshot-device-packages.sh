#!/usr/bin/env bash
# 从 UNG00A 实机重新抓软件包快照 → configs/ung00a-device-packages.txt
# 用法: bash scripts/snapshot-device-packages.sh [router-ip] [ssh-opts...]
#   例: bash scripts/snapshot-device-packages.sh 192.168.1.1
# 说明: 只读操作。改完快照后提交，下一次 CI 的对齐报告就会以新基线为准。
set -euo pipefail

IP="${1:-192.168.1.1}"
shift || true
OUT=configs/ung00a-device-packages.txt

names=$(ssh "$@" "root@${IP}" 'apk info' 2>/dev/null | sort -u)
count=$(printf '%s\n' "$names" | grep -c . || true)
[ "$count" -gt 100 ] || { echo "ERROR: 只抓到 $count 个包，检查 SSH/端口/账号"; exit 1; }

{
    echo "# PonWrt UNG00A 实机软件包快照（对齐基准）"
    echo "#"
    echo "# 来源：ssh root@${IP} 'apk info'"
    echo "# 时间：$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "# 数量：${count}"
    echo "#"
    echo "# 重新抓取：bash scripts/snapshot-device-packages.sh ${IP}"
    echo "# 用途：CI 构建完成后，把 bin/targets/airoha/an7581/*.manifest 与本清单做差集，"
    echo "#       报告「镜像多了什么/少了什么」，而不是只报一句构建成功。"
    echo "#"
    printf '%s\n' "$names"
} > "$OUT"

echo "已写入 $OUT ($count 个包)"
