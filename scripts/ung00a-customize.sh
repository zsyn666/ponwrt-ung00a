#!/usr/bin/env bash
# PonWrt UNG00A — 引入树外软件包（对齐实机）
#
# 目前只有一个：luci-theme-7dollar（实机 LuCI 主题，来自 itsmaiGe/luci-theme-7dollar）。
# 固定 commit —— 实机装的是 1.0.20-r1，对应 commit 4c66e8e。
# 上游分支漂了不会影响我们；要升级主题时改这里的 THEME_COMMIT 并写进 commit message。
set -euo pipefail

THEME_REPO=https://github.com/itsmaiGe/luci-theme-7dollar.git
THEME_COMMIT=4c66e8e6099cd2426cfd75e6878ece6c3362dab5
THEME_DIR=package/luci-theme-7dollar

if [ -d "$THEME_DIR/.git" ] || [ -f "$THEME_DIR/Makefile" ]; then
    echo "[OK] $THEME_DIR 已存在"
    exit 0
fi

echo "--> 克隆 luci-theme-7dollar @ ${THEME_COMMIT:0:7}"
tmp="$(mktemp -d)"
git clone --quiet "$THEME_REPO" "$tmp/theme"
git -C "$tmp/theme" checkout --quiet "$THEME_COMMIT"
# 主题 Makefile include $(TOPDIR)/feeds/luci/luci.mk，所以必须挂在 package/ 下由 feeds 提供 luci.mk
mv "$tmp/theme" "$THEME_DIR"
rm -rf "$tmp"

grep -E '^(PKG_NAME|PKG_VERSION|PKG_RELEASE):=' "$THEME_DIR/Makefile"
echo "[OK] 主题就位"
