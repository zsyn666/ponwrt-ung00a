#!/usr/bin/env bash
# PonWrt UNG00A — 引入树外软件包 / 树内补丁
#
# 处理三件事：
#   1. luci-theme-7dollar（实机 LuCI 主题，钉 commit 4c66e8e = 1.0.20-r1）
#   2. luci-app-airoha-npu（SoC/NPU/PPE 状态页，钉 commit 561263e = 1.0.1-r2）
#   3. fitblk 在树里是 HIDDEN:=1，kconfig 会把 =y 降回 =m → 注掉 HIDDEN
#
# 两个 LuCI 包都用本仓库 packaging/ 下的打包规则覆盖上游 Makefile：
# 上游都走 feeds/luci/luci.mk，会拉 lua/host、luci-base/host、ucode/host 这些主机工具依赖，
# 并会用 jsmin/csstidy 处理现代 JS/CSS（7Dollar 主题和 NPU 视图都是），所以这里只做文件搬运。
set -euo pipefail

clone_pkg() { # <repo-url> <commit> <target-dir> <display-name>
    local repo=$1 commit=$2 dir=$3 name=$4
    if [ -d "$dir/.git" ] || [ -f "$dir/Makefile" ]; then
        echo "[OK] $name 已存在"
        return 0
    fi
    echo "--> 克隆 $name @ ${commit:0:7}"
    local tmp; tmp="$(mktemp -d)"
    local ok=0
    for i in 1 2 3; do
        if git clone --quiet "$repo" "$tmp/pkg" && git -C "$tmp/pkg" checkout --quiet "$commit"; then
            ok=1; break
        fi
        echo "    克隆失败，第 $i 次重试"
        rm -rf "$tmp/pkg"; sleep 5
    done
    [ "$ok" = 1 ] || { echo "ERROR: 克隆 $name 失败"; rm -rf "$tmp"; exit 1; }
    mv "$tmp/pkg" "$dir"
    rm -rf "$tmp"
}

# ---------------------------------------------------------------- 7Dollar 主题
THEME_DIR=package/luci-theme-7dollar
clone_pkg https://github.com/itsmaiGe/luci-theme-7dollar.git \
          4c66e8e6099cd2426cfd75e6878ece6c3362dab5 "$THEME_DIR" luci-theme-7dollar

# 上游主题里的 .git/.github/dist 对打包没用，去掉省事（dist 里是作者预编译的 apk，容易误用）
rm -rf "$THEME_DIR/.git" "$THEME_DIR/.github" "$THEME_DIR/dist"
cp -f packaging/luci-theme-7dollar/Makefile "$THEME_DIR/Makefile"

for d in htdocs ucode root; do
    [ -d "$THEME_DIR/$d" ] || { echo "ERROR: 主题缺少 $d/ 目录"; exit 1; }
done
[ -f "$THEME_DIR/ucode/7dollar.uc" ] || { echo "ERROR: 主题缺少 ucode/7dollar.uc"; exit 1; }
[ -f "$THEME_DIR/htdocs/luci-static/7dollar/cascade.css" ] || { echo "ERROR: 主题缺少 cascade.css"; exit 1; }
grep -E '^(PKG_NAME|PKG_VERSION|PKG_RELEASE):=' "$THEME_DIR/Makefile"
echo "[OK] 7Dollar 主题就位"

# ------------------------------------------------------------ NPU 状态页（LuCI）
NPU_DIR=package/luci-app-airoha-npu
clone_pkg https://github.com/rchen14b/luci-app-airoha-npu.git \
          561263eb624912cd427f3f4a09f3994a76f2ec6a "$NPU_DIR" luci-app-airoha-npu

# 上游仓库根目录和子目录各放了一份同样的内容，子目录那份不参与打包，删掉免得混淆
rm -rf "$NPU_DIR/.git" "$NPU_DIR/.github" "$NPU_DIR/screenshots" "$NPU_DIR/luci-app-airoha-npu"
cp -f packaging/luci-app-airoha-npu/Makefile "$NPU_DIR/Makefile"

[ -f "$NPU_DIR/htdocs/luci-static/resources/view/airoha_npu/status.js" ] \
    || { echo "ERROR: NPU 应用缺少 status.js"; exit 1; }
[ -f "$NPU_DIR/root/usr/libexec/rpcd/luci.airoha_npu" ] \
    || { echo "ERROR: NPU 应用缺少 rpcd 后端"; exit 1; }
[ -f "$NPU_DIR/root/usr/share/luci/menu.d/luci-app-airoha-npu.json" ] \
    || { echo "ERROR: NPU 应用缺少 menu.d"; exit 1; }
grep -E '^(PKG_NAME|PKG_VERSION|PKG_RELEASE):=' "$NPU_DIR/Makefile"
echo "[OK] NPU 状态页就位"

# ------------------------------------------------------------ fitblk 可安装化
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
