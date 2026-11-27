# SPDX-License-Identifier: Apache-2.0
#
# luci-theme-7dollar 的打包规则（本仓库自带，替换上游主题自带的 Makefile）
#
# 为什么不用 feeds/luci/luci.mk：
#   1. 本树的 luci.mk 在 CONFIG_LUCI_UTMIN=y 时用 host ucode 预编译 .ut：
#        ucode -T, -s -c<LUCI_UT_CFLAGS> -o x.o x.ut
#      主题模板 import 了主题自带模块 luci.7dollar，默认 dynlink 列表里没有它，
#      预编译阶段直接 exit 1（实测 CI 里表现为 "luci-theme-7dollar failed to build"）。
#   2. luci.mk 还会把 lua/host、luci-base/host、ucode/host 拉成一串主机工具依赖，
#      对一个"只搬文件"的主题来说是纯负担。
#
# 这里按 luci.mk 的安装布局手写，装出来的文件与设备上 1.0.20-r1 完全一致：
#   htdocs/*  -> /www/*
#   ucode/*   -> /usr/share/ucode/luci/*
#   root/*    -> /*
# .ut 模板以源码形式落盘（LuCI 运行时自己编译），不做预编译。

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-7dollar
PKG_VERSION:=1.0.20
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=itsmaiGe <https://github.com/itsmaiGe>

include $(INCLUDE_DIR)/package.mk

define Package/luci-theme-7dollar
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=4. Themes
  TITLE:=7Dollar — an elegant, lightweight LuCI theme
  DEPENDS:=+luci-base
  PKGARCH:=all
  URL:=https://github.com/itsmaiGe/luci-theme-7dollar
endef

define Package/luci-theme-7dollar/description
  A calm, card based LuCI theme with five palettes, light/dark mode,
  a friendly home dashboard and grouped navigation.
endef

define Package/luci-theme-7dollar/conffiles
/etc/config/7dollar
endef

define Package/luci-theme-7dollar/postinst
[ -n "$${IPKG_INSTROOT}" ] || {
	rm -f /tmp/luci-indexcache.*
	rm -rf /tmp/luci-modulecache/
	/etc/init.d/rpcd reload 2>/dev/null
	exit 0
}
endef

define Package/luci-theme-7dollar/postrm
#!/bin/sh
[ "$$1" = upgrade ] && exit 0
[ -n "$${IPKG_INSTROOT}" ] || {
	uci -q delete luci.themes.7Dollar
	[ "$$(uci -q get luci.main.mediaurlbase)" = "/luci-static/7dollar" ] && \
		uci -q set luci.main.mediaurlbase=/luci-static/bootstrap
	uci commit luci
	rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache/
}
endef

define Build/Compile
endef

define Package/luci-theme-7dollar/install
	$(INSTALL_DIR) $(1)/www
	cp -pR ./htdocs/. $(1)/www/
	$(INSTALL_DIR) $(1)/usr/share/ucode/luci
	cp -pR ./ucode/. $(1)/usr/share/ucode/luci/
	$(INSTALL_DIR) $(1)/
	cp -pR ./root/. $(1)/
endef

$(eval $(call BuildPackage,luci-theme-7dollar))
