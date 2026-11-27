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

# --- 适配本树的 luci.mk -------------------------------------------------------
# 本树的 feeds/luci/luci.mk 会用 host ucode 预编译 .ut 模板：
#     ucode -T, -s -c<LUCI_UT_CFLAGS> -o x.o x.ut
# 默认 LUCI_UT_CFLAGS 只 dynlink 了 luci.core/digest/log/nl80211/... ，
# 主题的模板 import 了 luci.7dollar（主题自带 ucode/7dollar.uc），
# 编译器解析不到这个模块就会 exit 1 → "package/luci-theme-7dollar failed to build"。
# 把该模块也标成 dynlink（运行时解析），并对该行做断言，防止上游改版后静默失效。
if ! grep -q 'dynlink=luci.7dollar' "$THEME_DIR/Makefile"; then
    cat >> "$THEME_DIR/Makefile" <<'EOF'

# --- 本仓库（PonWrt/immortalwrt 树）适配 -------------------------------------
# 本树的 feeds/luci/luci.mk 会用 host ucode 预编译 .ut 模板：
#     ucode -T, -s -c<LUCI_UT_CFLAGS> -o x.o x.ut
# 默认 LUCI_UT_CFLAGS 只 dynlink luci.core/digest/log/nl80211/resolv/rtnl/ubus/uci/uloop，
# 而主题模板 import 了 luci.7dollar（主题自带 ucode/7dollar.uc）。编译器解析不到就 exit 1，
# 表现为 "package/luci-theme-7dollar failed to build"。
# 放在 include 之后，才能拿到 luci.mk 的默认值再追加。
LUCI_UT_CFLAGS:=$(LUCI_UT_CFLAGS),dynlink=luci.7dollar
EOF
fi
grep -q 'dynlink=luci.7dollar' "$THEME_DIR/Makefile" || { echo "ERROR: 主题 Makefile 打补丁失败"; exit 1; }
grep -n 'LUCI_UT_CFLAGS\|LUCI_MINIFY' "$THEME_DIR/Makefile"
echo "[OK] 主题就位"
