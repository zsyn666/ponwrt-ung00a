#!/usr/bin/env bash
# PonWrt UNG00A — 构建产物 package 集合 vs 实机快照 差集报告
# 用法: bash scripts/ung00a-compare-manifest.sh <manifest 文件> [快照文件]
# 输出会同时写到 $GITHUB_STEP_SUMMARY（如果在 CI 里）。
set -euo pipefail

MANIFEST="${1:?需要 .manifest 文件路径}"
SNAPSHOT="${2:-configs/ung00a-device-packages.txt}"
OUT="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

[ -f "$MANIFEST" ] || { echo "ERROR: $MANIFEST 不存在"; exit 1; }
[ -f "$SNAPSHOT" ] || { echo "ERROR: $SNAPSHOT 不存在"; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

awk '{print $1}' "$MANIFEST" | sort -u > "$tmp/image.txt"
grep -vE '^\s*(#|$)' "$SNAPSHOT" | sort -u > "$tmp/device.txt"
comm -23 "$tmp/image.txt" "$tmp/device.txt" > "$tmp/only_image.txt"
comm -13 "$tmp/image.txt" "$tmp/device.txt" > "$tmp/only_device.txt"
comm -12 "$tmp/image.txt" "$tmp/device.txt" > "$tmp/common.txt"

img=$(wc -l < "$tmp/image.txt")
dev=$(wc -l < "$tmp/device.txt")
common=$(wc -l < "$tmp/common.txt")
oi=$(wc -l < "$tmp/only_image.txt")
od=$(wc -l < "$tmp/only_device.txt")

{
    echo "## UNG00A 软件包对齐报告"
    echo
    echo "| 项 | 数量 |"
    echo "|---|---|"
    echo "| 镜像 manifest | $img |"
    echo "| 实机快照 | $dev |"
    echo "| 交集 | $common |"
    echo "| 仅镜像有 | $oi |"
    echo "| 仅实机有 | $od |"
    echo
    if [ "$oi" -gt 0 ]; then
        echo "<details><summary>仅镜像有（$oi）</summary>"
        echo
        echo '```'
        cat "$tmp/only_image.txt"
        echo '```'
        echo "</details>"
        echo
    fi
    if [ "$od" -gt 0 ]; then
        echo "<details><summary>仅实机有（$od）</summary>"
        echo
        echo '```'
        cat "$tmp/only_device.txt"
        echo '```'
        echo "</details>"
        echo
    fi
} >> "$OUT"

echo "=== 对齐概览: 镜像 $img / 实机 $dev / 交集 $common / 仅镜像 $oi / 仅实机 $od ==="
echo "--- 仅镜像有 ---"; cat "$tmp/only_image.txt"
echo "--- 仅实机有 ---"; cat "$tmp/only_device.txt"
