# SPDX-License-Identifier: Apache-2.0
#
# luci-app-airoha-npu 的打包规则（本仓库自带，替换上游 Makefile）
#
# 上游 Makefile 走 feeds/luci/luci.mk，会做三件对本仓库没好处的事：
#   - 把 lua/host、luci-base/host、ucode/host 拉成一串主机工具依赖；
#   - 用 jsmin 处理 status.js（该视图用的是现代 JS，jsmin 是给老 LuCI 写的）；
#   - 把 po/ 拆成 luci-i18n-* 子包，而这里只需要视图本体。
# 这个包只有 htdocs/、root/、po/ 三个目录，手写安装规则足够，装出来的文件与上游一致：
#   htdocs/*  -> /www/*
#   root/*    -> /*
#   po/zh_Hans/*.po -> /usr/lib/lua/luci/i18n/airoha-npu.zh-cn.lmo（po2lmo 编译，随主包走）
#
# 中文翻译直接进主包、不另立 luci-i18n-* 子包：本仓库只出一种中文固件，
# 多一个隐藏包只是多一个要跟着版本走的符号。po2lmo 由 luci-base/host 提供。
include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-airoha-npu
PKG_VERSION:=1.0.1
PKG_RELEASE:=3
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=Ryan Chen <rchen14b@gmail.com>

PKG_BUILD_DEPENDS:=luci-base/host

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-airoha-npu
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=LuCI Airoha SoC status (NPU, CPU, Frame Engine, PPE)
  DEPENDS:=+luci-base +rpcd
  PKGARCH:=all
  URL:=https://github.com/rchen14b/luci-app-airoha-npu
endef

define Package/luci-app-airoha-npu/description
Status page for Airoha AN7581/AN7583: NPU state and reserved memory, Frame Engine
port counters and PSE queues, PPE flow table, CPU frequency/governor and direct
PLL overclock. The Frame Engine and overclock sections need the busybox devmem
applet; the PPE table needs debugfs.
endef

define Package/luci-app-airoha-npu/postinst
[ -n "$${IPKG_INSTROOT}" ] || {
	rm -f /tmp/luci-indexcache.*
	rm -rf /tmp/luci-modulecache/
	/etc/init.d/rpcd reload 2>/dev/null
	exit 0
}
endef

define Build/Compile
endef

define Package/luci-app-airoha-npu/install
	$(INSTALL_DIR) $(1)/www
	cp -pR ./htdocs/. $(1)/www/
	$(INSTALL_DIR) $(1)/
	cp -pR ./root/. $(1)/
	chmod 0755 $(1)/usr/libexec/rpcd/luci.airoha_npu
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/i18n
	po2lmo ./po/zh_Hans/luci-app-airoha-npu.po $(1)/usr/lib/lua/luci/i18n/airoha-npu.zh-cn.lmo
endef

$(eval $(call BuildPackage,luci-app-airoha-npu))
