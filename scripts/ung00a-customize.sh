#!/usr/bin/env bash
# PonWrt UNG00A — 引入树外软件包 / 树内补丁
#
# 处理四件事：
#   1. luci-theme-7dollar（实机 LuCI 主题，钉 commit 4c66e8e = 1.0.20-r1）
#   2. luci-app-airoha-npu（SoC/NPU/PPE 状态页，钉 commit 561263e = 1.0.1-r3，
#      外加本仓库的 7Dollar 深色适配 + 中文翻译补丁）
#   3. fitblk 在树里是 HIDDEN:=1，kconfig 会把 =y 降回 =m → 注掉 HIDDEN
#   4. libwebsockets 5.1.0 把 ttyd 1.7.7 打挂（起 context 后立即 destroy、procd 重试
#      22 次放弃）→ 把该库钉回实机在跑的 4.5.8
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
# 深色适配 + 中文翻译：上游没有，本仓库补。幂等性靠 marker 判断，
# 因为 clone_pkg 在本目录已存在时会直接返回，补丁不能重复打。
NPU_JS="$NPU_DIR/htdocs/luci-static/resources/view/airoha_npu/status.js"
if ! grep -q "7Dollar 主题适配" "$NPU_JS"; then
    echo "--> 应用 NPU 页主题/翻译补丁"
    patch -p1 -d "$NPU_DIR" -i "$PWD/packaging/luci-app-airoha-npu/0001-7dollar-dark-mode-and-i18n.patch"
fi
grep -q "7Dollar 主题适配" "$NPU_JS" || { echo "ERROR: 主题补丁未生效"; exit 1; }
grep -q "data-theme" "$NPU_JS" || { echo "ERROR: 深色适配缺失"; exit 1; }
[ -f "$NPU_DIR/po/zh_Hans/luci-app-airoha-npu.po" ] || { echo "ERROR: 中文翻译缺失"; exit 1; }
grep -c '^msgid' "$NPU_DIR/po/zh_Hans/luci-app-airoha-npu.po" | xargs echo "    中文字符串:"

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

# --------------------------------------------------- libwebsockets 降级到 4.5.8
# 树里的 libwebsockets 5.1.0 与 ttyd 1.7.7 不兼容：ttyd 起 context 后立刻
# "lws_context_destroy: initiated" 并 exit 1，procd 重试 22 次后放弃，
# 结果只有 LuCI 终端页挂掉。实机（旧固件）跑的是 ttyd 1.7.7 + libwebsockets 4.5.8，
# 所以这里把库钉回 4.5.8，并把 ABI_VERSION 去掉（4.5.8 时代包名没有 ABI 后缀，
# 实机上的包名就是 libwebsockets-full）。
LWS_MK=feeds/packages/libs/libwebsockets/Makefile
LWS_VER=4.5.8
LWS_HASH=b6ade658f4af3a823d0dc806ae5ef0623f0f4f5e2aeb895a0f77c4783840c30e
if [ -f "$LWS_MK" ]; then
    cur=$(sed -n 's/^PKG_VERSION:=//p' "$LWS_MK" | head -1)
    if [ "$cur" != "$LWS_VER" ]; then
        echo "--> libwebsockets $cur -> $LWS_VER（ttyd 兼容）"
        sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=$LWS_VER/" "$LWS_MK"
        sed -i "s/^PKG_HASH:=.*/PKG_HASH:=$LWS_HASH/" "$LWS_MK"
        sed -i '/^  *ABI_VERSION:=/d' "$LWS_MK"
        # 5.x 才有的 QUIC/HTTP3 开关，4.5.8 的 CMake 不认识，留着只会刷 warning
        sed -i '/LWS_ROLE_QUIC/d; /LWS_WITH_HTTP3/d' "$LWS_MK"
    fi
    grep -q "^PKG_VERSION:=$LWS_VER" "$LWS_MK" || { echo "ERROR: libwebsockets 降级失败"; exit 1; }
    if grep -q "ABI_VERSION" "$LWS_MK"; then echo "ERROR: ABI_VERSION 未清掉"; exit 1; fi
    echo "[OK] libwebsockets 已钉在 $LWS_VER"
fi
