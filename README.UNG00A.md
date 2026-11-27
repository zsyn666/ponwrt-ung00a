# PonWrt for Unionman UNG00A

本仓库是 [pbs05/ponwrt](https://github.com/pbs05/ponwrt) 的 fork，只做一件事：
**用 GitHub Actions 给 Unionman UNG00A（Airoha AN7581）出 PonWrt 固件，且镜像里的软件包
对齐实机（192.168.1.1）上正在跑的固件。**

参考实现：[wuziwei/ponwrt-ZN504-HG5585F](https://github.com/wuziwei/ponwrt-ZN504-HG5585F)
（PonWrt 上游自带的 `release.yml` 是 an7581 + an7583 全设备出包，这里改成单设备 + 包对齐）。

---

## 1. 目录里跟本设备相关的文件

| 文件 | 作用 |
|---|---|
| `.github/workflows/build-ung00a.yml` | 唯一工作流：单设备编译 → 校验 → 对齐报告 → Release |
| `configs/an7581.config` | 上游 an7581 基线（原样保留，含全部 feed 包的 kconfig 符号） |
| `configs/ung00a.config` | **本设备种子**：只留 UNG00A + 补齐实机有的包 + 关掉实机没有的包 |
| `configs/ung00a-device-packages.txt` | 实机 `apk info` 快照（285 个包），对齐基准 |
| `scripts/ung00a-config.sh` | 生成 `.config`：叠加种子 → 设备隔离 → 两遍 `defconfig` → 硬校验 |
| `scripts/ung00a-customize.sh` | 引入树外包 `luci-theme-7dollar`（钉 commit `4c66e8e`，实机是 1.0.20-r1） |
| `packaging/luci-theme-7dollar/Makefile` | 该主题的打包规则（见下方“为什么不用 luci.mk”） |
| `scripts/ung00a-compare-manifest.sh` | 构建后把 manifest 与实机快照做差集，写 Step Summary |
| `scripts/snapshot-device-packages.sh` | 从实机重新抓快照，刷新对齐基准 |

## 2. 触发方式

- 手动：Actions → `Build PonWrt UNG00A` → Run workflow
  - `upload_release=true` 自动建 Release（tag 留空则用 `vYYYY.MM.DD-HHMM`）
  - `cache_mode` 控制是否复用 ccache（改 config 后建议 `不使用缓存`）
- 自动：往 `master` 推 `configs/ung00a*` / `scripts/ung00a-*` / workflow 本身

> fork 仓库首次使用要先在 **Actions 页点一次 “I understand my workflows, go ahead and enable them”**，
> 否则 push 不会触发任何 run。

## 3. 软件包是怎么"对齐"的

`configs/ung00a.config` 不是抄来的，是从实机倒推的：

1. 在实机执行 `apk info` 得到 285 个已装包 → 存为 `configs/ung00a-device-packages.txt`；
2. 与上游 `configs/an7581.config` 比：实机有、基线没选中的（`bash`/`curl`/`mwan3`/`udpxy`/`iptv`/
   `ruby`/`iptables-nft`/`luci-theme-7dollar`… 共 50 个）在种子里显式 `=y`；
   基线是 `=m`（模块，不落盘）而实机确实装了的（mt76/mt7915e 驱动栈、`hostapd-common`、
   `fitblk`、`airoha-en8811h-firmware`…）也提成 `=y`；
3. 基线选中但实机没有的（`luci-theme-argon`、`wpad-*`）在种子里标 `is not set`，
   由脚本用 sed 关掉 —— `./scripts/kconfig.pl +` 只能追加 `=y`，关不掉上游已有的 `=y`；
4. 构建完自动跑差集报告，Step Summary 里能看到「仅镜像有 / 仅实机有」——
   不用信"构建成功"，直接看差了多少包。

包的来源只信 feed + 一个树外主题，没有手工塞 ipk：

- 树内/feed：`package/`、`feeds/{base 由本仓库提供} `、`packages`、`luci`、`routing`、`telephony`、
  `video`、`pon_drivers`、`pon_userspace`（见 `feeds.conf.default`）
- 树外：`luci-theme-7dollar`（`itsmaiGe/luci-theme-7dollar`，实机 apk 记录里的 `U:` 字段就是这个地址）

### 为什么这个主题不用 `luci.mk`

本树 `feeds/luci/luci.mk` 在 `CONFIG_LUCI_UTMIN=y` 时用 host ucode 预编译模板：

```
ucode -T, -s -cno-interp,dynlink=luci.core,... -o x.o x.ut
```

主题的 `header.ut` / `footer.ut` / `sysauth.ut` 里 `import ... from 'luci.7dollar'`，
而这里加载的是主题自带的 `ucode/7dollar.uc`，不在默认 dynlink 白名单里 —— 预编译阶段很容易
`exit 1`，CI 上只会看到一句 `ERROR: package/luci-theme-7dollar failed to build`。
（这是对那次失败最可能的解释；不管它是否成立，下面的做法都绕开了整条预编译路径。）

所以 `packaging/luci-theme-7dollar/Makefile` 按 `luci.mk` 的安装布局手写了一份打包规则：
htdocs→`/www`、ucode→`/usr/share/ucode/luci`、root→`/`，`.ut` 以源码落盘由运行时编译。
装出来的文件与设备上 1.0.20-r1 一致，同时不再拖 `lua/host`、`ucode/host` 这些主机工具依赖。

## 4. 产物与刷机

只有 UNG00A 的产物，不会夹带别的设备：

```
PonWrt-<tag>-UNG00A-sysupgrade.itb         # 升级镜像
PonWrt-<tag>-UNG00A-recovery-initramfs.itb # 内存救援镜像
PonWrt-<tag>-UNG00A-manifest.txt           # 包清单
sha256sums
```

```sh
sha256sum -c sha256sums
sysupgrade -v PonWrt-<tag>-UNG00A-sysupgrade.itb   # 在已跑 OpenWrt/PonWrt 的设备上
```

`unionman_ung00a` 设备定义里 `IMAGES := sysupgrade.itb`、`KERNEL_IN_UBI := 1`，
**没有 factory 镜像**：从厂商原厂固件首次刷入要走 U-Boot / 串口 / recovery 那条路。

## 5. 想改软件包集合

1. 改 `configs/ung00a.config`（加 `CONFIG_PACKAGE_x=y` 或 `# CONFIG_PACKAGE_x is not set`）；
2. 如果新包在树外，加到 `scripts/ung00a-customize.sh`；
3. 推 `master` → 等 CI。配置校验步骤会先跑：**符号不存在 / 依赖不满足会立刻红**，
   不会等 3 小时后才报一句 timeout。

实机换了系统（比如你手动加了包），先刷新基线再对齐：

```sh
bash scripts/snapshot-device-packages.sh 192.168.1.1
```
