# PonWrt for 联通 UNG00A (Airoha AN7581)

简体中文 | [上游 PonWrt 说明](README.PonWrt.md)

[![GitHub Actions Build Status](https://img.shields.io/github/actions/workflow/status/zsyn666/ponwrt-ung00a/build-ung00a.yml?branch=master&style=flat-square&logo=github)](https://github.com/zsyn666/ponwrt-ung00a/actions)
[![Latest Release](https://img.shields.io/github/v/release/zsyn666/ponwrt-ung00a?style=flat-square&logo=github)](https://github.com/zsyn666/ponwrt-ung00a/releases)
[![Target](https://img.shields.io/badge/SoC-Airoha%20AN7581-blue?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a)
[![Device](https://img.shields.io/badge/Device-Unionman%20UNG00A-green?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a)
[![Kernel](https://img.shields.io/badge/Kernel-Linux%206.18-informational?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange?style=flat-square)](COPYING)

本项目基于 [pbs05/ponwrt](https://github.com/pbs05/ponwrt)（ImmortalWrt 衍生，Linux `6.18`），
只做一件事：**用 GitHub Actions 给中国联通定制光猫 Unionman UNG00A 出 PonWrt 固件，且镜像里的软件包集合与实机正在跑的固件对齐。**

工程结构参考了 [wuziwei/ponwrt-ZN504-HG5585F](https://github.com/wuziwei/ponwrt-ZN504-HG5585F) 的 CI 组织方式，
但把"多机型全量出包"改成了"单机型 + 软件包对齐 + 硬校验"。

---

## 📟 目标设备

| 项 | 值 |
| :--- | :--- |
| 型号 | Unionman UNG00A（联通定制 GPON 光猫） |
| 设备树 profile | `unionman_ung00a`（`target/linux/airoha`，subtarget `an7581`） |
| SoC | 达发 Airoha AN7581，4× Cortex-A53 @ 1.2GHz + 独立 NPU |
| 架构 | `aarch64_cortex-a53`（musl，GCC 14.4） |
| 内存 / 存储 | 428 MiB RAM / 256 MiB NAND UBI（`mtd0` bl2 128K + `mtd1` ubi 256M），overlay 195 MiB |
| 内核 | Linux `6.18.x`（实机当前 `6.18.52`，PonWrt `r41419-18d7b41026`） |
| 网络 | PON(XGPON) + 4×LAN（lan1 为 EN8811H 2.5G PHY）+ PPPoE |
| 包管理 | `apk`（apk-tools 3，**不是** opkg） |

实机探测记录（只读）：NPU 驱动 `airoha-npu` 已加载，固件版本 `1456.62`，NPU 时钟 800 MHz，
nftables 两个 `flowtable ... flags offload`，conntrack 里持续有 `OFFLOAD` 标记 —— 硬件转发在真实工作。

---

## 💡 一、与上游 / 参考项目的差异

| 维度 | 上游 `pbs05/ponwrt` | 参考 `wuziwei/ponwrt-ZN504` | 本项目 |
| :--- | :--- | :--- | :--- |
| 出包范围 | `an7581` + `an7583` 两套 config，目标内多机型全量编译 | ZN504XG-D / HG5585F 三机型 | **只有 `unionman_ung00a` 一台**，其余 17 个 an7581 设备在 config 里显式关闭并断言 |
| 软件包集合 | 上游默认（`configs/an7581.config` + `release.config`） | 自家增强包（honk/tailscale/rtp2httpd 等） | **对齐实机**：以实机 `apk info` 的 285 个包为基线，种子只补"实机有、基线没选"的 50 个包，并关掉实机没有的 `luci-theme-argon` / `wpad-*` |
| 树外软件包 | 无 | 多个 `git clone` 集成 | 只有一个 LuCI 主题 `luci-theme-7dollar`，钉死 commit `4c66e8e`（= 实机 `1.0.20-r1`），**并自带打包规则** |
| 配置校验 | 无（错了也要等两小时才知道） | 无 | `defconfig` 后**硬校验**：种子 64/64 个 `=y` 必须落地、只许一台设备、关闭项必须真关；不满足立刻红 |
| 打包前快速失败 | 无 | 无 | 先 `make tools/install toolchain/install`（正式构建复用，不额外耗时），再单独打包树外主题并校验载荷 |
| 失败可观测性 | 只有日志 | 只有日志 | 失败时自动用 `V=s` 重编失败包并 dump `logs/`；另有 `ci-log-dump` 旁路工作流把关键日志提交到 `ci-logs` 分支（无 token 也能看） |
| 编译缓存 | 无 | ccache（`CCACHE_COMPILERCHECK` 指纹） | `CONFIG_CCACHE=y` + ccache 缓存恢复/保存 + `dl/` 缓存 |
| 产物验收 | 无 | 收集 itb + manifest | 只收 UNG00A 产物、改名、`sha256sums`、尺寸/FIT magic/manifest 关键包三重校验，并把"镜像 vs 实机"的包差集写进 Step Summary |

---

## 🚀 二、关键实现拆解

### 1. 设备收敛：为什么不能两族设备符号都开

OpenWrt 的 an7581 目标里，设备选择有两族 kconfig 符号：

```
CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_unionman_ung00a        ← 真正的选择器
CONFIG_TARGET_airoha_an7581_DEVICE_unionman_ung00a               ← 属于 "All profiles" choice
```

两族同时 `=y` 时，`defconfig` 会打印 `override ... changes choice state`，然后
**把 `CONFIG_TARGET_MULTI_PROFILE`、`CONFIG_TARGET_PER_DEVICE_ROOTFS` 和整个设备符号一起丢掉** ——
构建看起来正常，实际一台设备都没选中。所以种子只写 `CONFIG_TARGET_DEVICE_*`，
另一族由脚本显式转成 `is not set`，并在校验步骤断言。

### 2. 软件包对齐：从实机倒推，不靠猜

1. 实机 `apk info` → 285 个已装包 → 存成 `configs/ung00a-device-packages.txt`（对齐基线）；
2. 与上游 `configs/an7581.config` 求差：实机有、基线没选中的 50 个（`bash`/`curl`/`mwan3`/`udpxy`/
   `luci-app-iptv`/`ruby`/`iptables-nft`/`luci-theme-7dollar`…）显式 `=y`；
3. 基线是 `=m`（不落盘）但实机确实装了的（mt76/mt7915e 驱动栈、`hostapd-common`、`fitblk`、
   `airoha-en8811h-firmware`…）提成 `=y`；
4. 基线选中但实机没有的（`luci-theme-argon`、`wpad-openssl`）关掉 ——
   `./scripts/kconfig.pl +` 只能追加 `=y`，关不掉上游已有的项，得靠 sed 改合并后的 `.config`；
5. 构建完自动做差集：`scripts/ung00a-compare-manifest.sh` 把镜像 manifest 与实机快照比对，
   明细写进 Actions 的 Step Summary。

结果：config 里选中 **303 个包**，实机 285 个，差集只剩内核/自动依赖这类噪声。

### 3. 树外主题：为什么不走 `luci.mk`

本树 `feeds/luci/luci.mk` 在 `CONFIG_LUCI_UTMIN=y` 时会用 host ucode 预编译模板：

```
ucode -T, -s -cno-interp,dynlink=luci.core,... -o x.o x.ut
```

而 7Dollar 主题的 `header.ut` / `footer.ut` / `sysauth.ut` 里 `import ... from 'luci.7dollar'`，
加载的是主题自带的 `ucode/7dollar.uc`，不在默认 dynlink 白名单里 —— 预编译阶段直接失败，
CI 上只能看到一句 `ERROR: package/luci-theme-7dollar failed to build`。

所以 `packaging/luci-theme-7dollar/Makefile` 按 `luci.mk` 的安装布局手写了一份打包规则：

```
htdocs/*  -> /www/*
ucode/*   -> /usr/share/ucode/luci/*
root/*    -> /*
```

`.ut` 以源码落盘、由 LuCI 运行时编译，同时不再拖 `lua/host`、`ucode/host` 这些主机工具依赖。
装出来的文件与实机 `1.0.20-r1` 一致。

### 4. 失败要快、要可读

- **quick-fail**：`make tools/install toolchain/install` → `make package/luci-theme-7dollar/compile V=s`
  → 校验 apk 载荷（`www/luci-static/7dollar/cascade.css` 等 4 个路径必须在
  构建系统生成的 `.../lib/apk/packages/<pkg>.list` 里）。
  注意 apk v3 不是 tar.gz，`tar tzf` 读不出内容 —— 别用它对 apk 做断言。
- **全量构建失败**：解析 `ERROR: <pkg> failed to build`，对失败包单独 `make <pkg>/compile V=s`
  重编并打印尾部，同时 dump `logs/`。不再只有一句"构建失败"。
- **旁路日志**：`.github/workflows/ci-log-dump.yml` 在每次构建结束后，用仓库自带 token
  把日志按关键字（配置校验/对齐报告/报错）摘录提交到 `ci-logs` 分支。

---

## 📦 三、固件下载与产物

从 [Releases](../../releases) 取最新一版的四个文件：

| 文件 | 说明 |
| :--- | :--- |
| `PonWrt-<tag>-UNG00A-sysupgrade.itb` | 系统升级镜像（约 19 MB，FIT 格式，`KERNEL_IN_UBI`） |
| `PonWrt-<tag>-UNG00A-recovery-initramfs.itb` | 内存救援镜像（约 16 MB，不写 flash，可先跑起来试） |
| `PonWrt-<tag>-UNG00A-manifest.txt` | 镜像内软件包清单 |
| `PonWrt-<tag>-UNG00A-config.buildinfo` | 本次构建的 kconfig 摘要 |
| `sha256sums` | 校验和 |

> 设备定义为 `IMAGES := sysupgrade.itb`，**没有 factory 镜像**。
> 从联通原厂固件首次刷入要走 U-Boot / 串口 / recovery initramfs 那条路，不能直接刷这个 itb。

---

## 🛠️ 四、刷机与升级

### 方式一：SSH 命令行（保留配置，推荐）

```sh
# 1) 传到光猫 /tmp
scp PonWrt-<tag>-UNG00A-sysupgrade.itb root@192.168.1.1:/tmp/
scp sha256sums root@192.168.1.1:/tmp/

# 2) 校验
ssh root@192.168.1.1 'cd /tmp && sha256sum -c sha256sums'

# 3) 刷入（不要加 -n，-n 会清掉 PON 认证参数）
ssh root@192.168.1.1 'sysupgrade -v /tmp/PonWrt-<tag>-UNG00A-sysupgrade.itb'
```

刷之前至少备份 `/etc/config/` 与 PON 认证相关参数（LOID/SN/MAC/宽带账号）。
`sysupgrade` 保留配置时，`/etc/config/pon` 之类是否保留取决于 `/etc/sysupgrade.conf`，别赌。

### 方式二：LuCI Web

系统 → 备份/升级 → 刷写新固件 → 选择 `sysupgrade.itb`，**取消勾选**"保留配置"以外的选项前先备份。

### 方式三：recovery initramfs（救砖 / 试跑）

`recovery-initramfs.itb` 只跑在内存里，不动 flash：先用 U-Boot/串口把它引导起来，
确认能进 LuCI、能拨号，再决定要不要写 flash。

---

## 🔍 五、对齐核对（不用信"构建成功"）

```sh
# 从实机重新抓基线（换过系统/手动装过包之后）
bash scripts/snapshot-device-packages.sh 192.168.1.1

# 本地对比某个 manifest 与基线
bash scripts/ung00a-compare-manifest.sh PonWrt-<tag>-UNG00A-manifest.txt
```

CI 里同一份报告会写进 Step Summary：`仅镜像有` / `仅实机有` 两张明细表。

---

## 🏗️ 六、编译

### CI（主路径）

推 `master`，或手动 `Actions → Build PonWrt UNG00A → Run workflow`：

| 输入 | 说明 |
| :--- | :--- |
| `upload_release` | 是否自动建 Release（默认 true） |
| `release_tag` | 留空则用 `vYYYY.MM.DD-HHMM` |
| `cache_mode` | 是否复用 ccache。改过 `configs/ung00a.config` 建议选「不使用缓存」 |

> fork 仓库首次使用要在 Actions 页面点一次 **"I understand my workflows, go ahead and enable them"**，
> 否则 push 不会触发。

### 本地

```bash
# 依赖（Ubuntu 22.04/24.04）
sudo bash -c 'bash <(curl -s https://build-scripts.immortalwrt.org/init_build_environment.sh)'

git clone https://github.com/zsyn666/ponwrt-ung00a.git && cd ponwrt-ung00a
./scripts/feeds update -a && ./scripts/feeds install -a
bash scripts/ung00a-customize.sh          # 引入 7Dollar 主题（钉 commit）
bash scripts/ung00a-config.sh             # 生成 .config + 设备隔离 + 硬校验
make download -j"$(nproc)"
make -j"$(nproc)"

ls -lh bin/targets/airoha/an7581/
```

`scripts/ung00a-config.sh` 自己会跑两遍 `defconfig` 并校验；
校验不过就直接退出，不会让你白编两小时。

---

## ❓ 七、常见问题

**Q：为什么镜像里没有 `wpad`，Wi-Fi 能开吗？**
实机固件本身就没有 `wpad`/`hostapd` 守护进程（只有 `hostapd-common` 与 mt76 驱动）。
本项目是"对齐实机"，不是"增强"。要开 AP，自己在 `configs/ung00a.config` 加
`CONFIG_PACKAGE_wpad-openssl=y`（或 `wpad-basic-mbedtls`）再跑一次 CI。

**Q：为什么主题不做 `ucode` 模板预编译？**
见上文「树外主题」一节：预编译路径会因为这个主题的模块布局失败。运行时编译模板功能上等价。

**Q：为什么没有 factory 镜像？**
`Device/unionman_ung00a` 只定义 `IMAGES := sysupgrade.itb` + `KERNEL_IN_UBI := 1`。

**Q：`fitblk` 为什么不在种子里？**
本树把它钉成 `=m`，`defconfig` 会把 `=y` 降回去；它已经在设备的 `DEVICE_PACKAGES` 里，
一定会进镜像。

**Q：改了 `.config` 后构建变慢？**
ccache 的 key 含 `configs/*.config` 的哈希；配置变了就只能部分命中。可以选「不使用缓存」跑一次，
之后缓存会重新变热。

---

## ⚠️ 八、免责声明

1. 本项目为开源固件构建工程，用于技术交流与设备研究。
2. 刷写第三方固件有风险：可能变砖、丢失配置、无法在运营商网络注册。操作前请备份原厂固件与
   PON 认证数据（LOID/SN/MAC/Vendor ID）、宽带账号。
3. 请遵守当地运营商的管理规定与法律法规，不要用于任何未授权网络接入、设备身份克隆或干扰运营商网络的行为。
4. 作者不对因刷写、配置或使用本项目导致的设备损坏、业务中断或其它后果负责。

---

## 🙏 九、引用致谢

- **[pbs05/ponwrt](https://github.com/pbs05/ponwrt)**：本仓库的上游，AN7581/AN7583 PON 光猫的开源底座。
- **[wuziwei/ponwrt-ZN504-HG5585F](https://github.com/wuziwei/ponwrt-ZN504-HG5585F)**：CI 组织方式、
  单机型出包与树外包集成的参考实现。
- **[itsmaiGe/luci-theme-7dollar](https://github.com/itsmaiGe/luci-theme-7dollar)**：实机所用的 LuCI 主题（1.0.20-r1）。
- **[ImmortalWrt](https://github.com/immortalwrt/immortalwrt) / [OpenWrt](https://github.com/openwrt/openwrt)**：
  固件与构建系统的底座。
