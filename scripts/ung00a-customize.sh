#!/usr/bin/env bash
# PonWrt UNG00A — 引入树外软件包（对齐实机）
#
# 目前只有一个：luci-theme-7dollar（实机 LuCI 主题，来自 itsmaiGe/luci-theme-7dollar）。
# 固定 commit —— 实机装的是 1.0.20-r1，对应 commit 4c66e8e。
# 上游分支漂了不会影响我们；要升级主题时改这里的 THEME_COMMIT 并写进 commit message。
#
# 主题自带的 Makefile 会 include $(TOPDIR)/feeds/luci/luci.mk，而本树的 luci.mk 会用
# host ucode 预编译 .ut 模板（模板 import 了主题自带的 luci.7dollar 模块，预编译直接报错）。
# 所以这里用 packaging/luci-theme-7dollar/Makefile 覆盖它：同样的安装布局，不做预编译，
# 也不拖 lua/host、ucode/host 这些主机工具依赖。
set -euo pipefail

THEME_REPO=https://github.com/itsmaiGe/luci-theme-7dollar.git
THEME_COMMIT=4c66e8e6099cd2426cfd75e6878ece6c3362dab5
THEME_DIR=package/luci-theme-7dollar
OWN_MAKEFILE=packaging/luci-theme-7dollar/Makefile

[ -f "$OWN_MAKEFILE" ] || { echo "ERROR: $OWN_MAKEFILE 不存在"; exit 1; }

if [ -d "$THEME_DIR/.git" ] || [ -f "$THEME_DIR/Makefile" ]; then
    echo "[OK] $THEME_DIR 已存在"
else
    echo "--> 克隆 luci-theme-7dollar @ ${THEME_COMMIT:0:7}"
    tmp="$(mktemp -d)"
    git clone --quiet "$THEME_REPO" "$tmp/theme"
    git -C "$tmp/theme" checkout --quiet "$THEME_COMMIT"
    mv "$tmp/theme" "$THEME_DIR"
    rm -rf "$tmp"
fi

# 上游主题里的 .git/.github/dist 对打包没用，去掉省事（dist 里是作者预编译的 apk，容易误用）
rm -rf "$THEME_DIR/.git" "$THEME_DIR/.github" "$THEME_DIR/dist"

# 用我们自己的打包规则覆盖
cp -f "$OWN_MAKEFILE" "$THEME_DIR/Makefile"

# 断言载荷目录齐全（缺一个就会装出个空包）
for d in htdocs ucode root; do
    [ -d "$THEME_DIR/$d" ] || { echo "ERROR: 主题缺少 $d/ 目录"; exit 1; }
done
[ -f "$THEME_DIR/ucode/7dollar.uc" ] || { echo "ERROR: 主题缺少 ucode/7dollar.uc"; exit 1; }
[ -f "$THEME_DIR/htdocs/luci-static/7dollar/cascade.css" ] || { echo "ERROR: 主题缺少 cascade.css"; exit 1; }

echo "--- 载荷 ---"
find "$THEME_DIR" -path "$THEME_DIR/Makefile" -prune -o -type f -print | sed "s|$THEME_DIR/||" | sort
grep -E '^(PKG_NAME|PKG_VERSION|PKG_RELEASE):=' "$THEME_DIR/Makefile"

# --- fitblk 可安装化 ---------------------------------------------------------
# package/utils/fitblk 在树里是 HIDDEN:=1，kconfig 会把 CONFIG_PACKAGE_fitblk=y
# 静默降回 =m，于是包只编译不安装，镜像里缺 /usr/sbin/fitblk 与 /lib/upgrade/fit.sh。
# 实机镜像里有这个包（sysupgrade 会用到），所以这里把 HIDDEN 注掉。
FITBLK_MK=package/utils/fitblk/Makefile
if [ -f "$FITBLK_MK" ] && ! grep -q "ung00a build installs fitblk" "$FITBLK_MK"; then
    sed -i 's/^  HIDDEN:=1$/  # HIDDEN:=1  # ung00a build installs fitblk/' "$FITBLK_MK"
fi
grep -q "^  # HIDDEN:=1  # ung00a build installs fitblk" "$FITBLK_MK" \
    || { echo "ERROR: fitblk Makefile 补丁失败（上游可能改版）"; grep -n HIDDEN "$FITBLK_MK"; exit 1; }
echo "[OK] fitblk 已可被选入镜像"
echo "[OK] 主题就位（使用本仓库的打包规则，不做 ucode 模板预编译）"
