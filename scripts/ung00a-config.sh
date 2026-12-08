#!/usr/bin/env bash
# PonWrt UNG00A — 从基线 config 生成 .config，并硬校验设备与软件包
#
# 步骤：
#   1. cp configs/an7581.config .config（上游 an7581 基线，含全部 feed 包符号）
#   2. ./scripts/kconfig.pl + configs/ung00a.config > .config（追加 =y）
#   3. 手动处理「关闭项」：kconfig.pl + 关不掉上游已 =y 的项，只能 sed
#   4. 设备隔离：只留 unionman_ung00a，其余 an7581 设备全部 not set
#   5. make defconfig（两遍：第一遍解析依赖，第二遍补回被 kconfig 吞掉的 =y）
#   6. 校验：ung00a 已选 / 其它设备未选 / 种子里的 =y 全部落地
set -euo pipefail

SEED=configs/ung00a.config
BASE=configs/an7581.config
KEEP_DEVICE=unionman_ung00a

[ -f "$SEED" ] || { echo "ERROR: $SEED 不存在"; exit 1; }
[ -f "$BASE" ] || { echo "ERROR: $BASE 不存在"; exit 1; }

echo "=== [1/6] 基线: $BASE ==="
cp "$BASE" .config

echo "=== [2/6] 叠加种子: $SEED（=y 追加） ==="
./scripts/kconfig.pl + "$BASE" "$SEED" > .config

echo "=== [3/6] 关闭项（上游 =y 但实机没有） ==="
# 种子中以 "# CONFIG_X is not set" 声明的项，在合并结果里强制改为未选
grep -oE '^# CONFIG_[A-Za-z0-9_.+-]+ is not set' "$SEED" | sed 's/^# //; s/ is not set$//' | while read -r sym; do
    if grep -qE "^${sym}=" .config; then
        sed -i "/^${sym}=/d" .config
    fi
    grep -qxF "# ${sym} is not set" .config || echo "# ${sym} is not set" >> .config
    echo "    closed: $sym"
done

echo "=== [4/6] 设备隔离：只保留 ${KEEP_DEVICE} ==="
# 只允许 CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_<device>=y 这一族；
# 不带 DEVICE_ 的 TARGET_airoha_an7581_DEVICE_* 属于 "All profiles" choice，
# 打开它会触发 "override ... changes choice state" 并把 MULTI_PROFILE 一起吞掉。
awk -v keep="$KEEP_DEVICE" '
    /^CONFIG_TARGET_(DEVICE_)?airoha_an7581_DEVICE_/ {
        if ($0 ~ ("^CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_" keep "=")) {
            print
        } else {
            line = $0
            sub(/^CONFIG_/, "# CONFIG_", line)
            sub(/=.*$/, " is not set", line)
            print line
        }
        next
    }
    { print }
' .config > .config.tmp && mv .config.tmp .config
grep -E '^CONFIG_TARGET_(DEVICE_)?airoha_an7581_DEVICE_' .config | sort

echo "=== [5/6] make defconfig（第一遍） ==="
make defconfig

echo "=== [5/6] 第二遍：补回被吞掉的 =y ==="
added=0
# 追加前保证文件以换行结尾，否则新行会粘到上一行末尾，make 直接报 missing separator
[ -z "$(tail -c 1 .config)" ] || echo >> .config
while read -r sym; do
    if ! grep -qx "${sym}=y" .config; then
        echo "${sym}=y" >> .config
        echo "    re-add: $sym"
        added=$((added + 1))
    fi
done < <(grep -oE '^CONFIG_[A-Za-z0-9_.+-]+=y' "$SEED" | sed 's/=y$//')
if [ "$added" -gt 0 ]; then
    make defconfig
fi

echo "=== [6/6] 校验 ==="
fail=0

# 6a: 种子里的 =y 必须都在 .config 里以 =y 落地
missing=$(comm -23 \
    <(grep -oE '^CONFIG_[A-Za-z0-9_.+-]+=y' "$SEED" | sed 's/=y$//' | sort -u) \
    <(grep -oE '^CONFIG_[A-Za-z0-9_.+-]+=y' .config | sed 's/=y$//' | sort -u) | tr '\n' ' ')
if [ -n "$missing" ]; then
    echo "ERROR: 以下种子包没能在 .config 里选中（符号不存在/依赖不满足），构建会缺包："
    for s in $missing; do echo "    - $s"; done
    fail=1
else
    echo "OK: 种子中 $(grep -cE '^CONFIG_[A-Za-z0-9_.+-]+=y' "$SEED") 个 =y 符号全部落地"
fi

# 6b: 种子声明的关闭项必须未被选中
for sym in $(grep -oE '^# CONFIG_[A-Za-z0-9_.+-]+ is not set' "$SEED" | sed 's/^# //; s/ is not set$//'); do
    if grep -qE "^${sym}=[ym]$" .config; then
        echo "ERROR: 应关闭的 $sym 仍被选中"
        fail=1
    fi
done

# 6c: 只允许一台设备
enabled=$(grep -oE '^CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_[A-Za-z0-9_.+-]+=y' .config | sed 's/^CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_//; s/=y$//')
echo "已启用设备: ${enabled:-<none>}"
if [ "$enabled" != "$KEEP_DEVICE" ]; then
    echo "ERROR: 启用设备列表不是只有 ${KEEP_DEVICE}"
    fail=1
fi
if grep -qx "# CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_${KEEP_DEVICE} is not set" .config; then
    echo "ERROR: ${KEEP_DEVICE} 被关掉了"
    fail=1
fi
# 不带 DEVICE_ 的 "All profiles" 那一族必须是未选，否则 defconfig 会吞掉 MULTI_PROFILE
if grep -qx "CONFIG_TARGET_airoha_an7581_DEVICE_${KEEP_DEVICE}=y" .config; then
    echo "ERROR: CONFIG_TARGET_airoha_an7581_DEVICE_${KEEP_DEVICE}=y 不该出现（All profiles choice）"
    fail=1
fi

# 6d: 镜像里应出现的用户态包数量（粗体检，防"全空 config 也能过"）
n=$(grep -cE '^CONFIG_PACKAGE_[A-Za-z0-9_.+-]+=y' .config)
echo "选中包数(=y): $n"
[ "$n" -ge 150 ] || { echo "ERROR: 选中包数异常偏少($n)，怀疑 config 未正确加载"; fail=1; }

if [ "$fail" -ne 0 ]; then
    echo "=== 校验失败 ==="
    exit 1
fi
echo "=== 配置校验通过 ==="
