# SPDX-License-Identifier: Apache-2.0
#
# luci-app-airoha-npu 的打包规则（本仓库自带，替换上游 Makefile）
#
# 安装视图源码和 RPC 文件，用 LuCI 的 po2lmo 编译随应用安装的简中词条。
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
	$(STAGING_DIR_HOSTPKG)/bin/po2lmo ./po/zh_Hans/airoha-npu.po $(PKG_BUILD_DIR)/airoha-npu.zh-cn.lmo
endef

define Package/luci-app-airoha-npu/install
	$(INSTALL_DIR) $(1)/www
	cp -pR ./htdocs/. $(1)/www/
	$(INSTALL_DIR) $(1)/
	cp -pR ./root/. $(1)/
	chmod 0755 $(1)/usr/libexec/rpcd/luci.airoha_npu
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/i18n
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/airoha-npu.zh-cn.lmo $(1)/usr/lib/lua/luci/i18n/
endef

$(eval $(call BuildPackage,luci-app-airoha-npu))
