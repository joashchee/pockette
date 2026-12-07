################################################################################
# LuaJIT at the commit Buildroot 2026.02.3 pins (same tarball and hash), built as Buildroot's luajit.mk does. Buildroot's Config.in wants an
# x86 build machine (so -m32 works for 32-bit targets); our build runs on arm64 (Colima on Apple silicon) for an arm64 target, where the host
# compiler has the target's bitness and needs nothing else. GC64 is LuaJIT's default on arm64 (64-bit light userdata: the 48-bit address
# problem r3i6nos saw with PortMaster's old LuaJIT does not apply).
################################################################################

LUAJIT_POCKETTE_VERSION = 871db2c84ecefd70a850e03a6c340214a81739f0
LUAJIT_POCKETTE_SITE = $(call github,LuaJIT,LuaJIT,$(LUAJIT_POCKETTE_VERSION))
LUAJIT_POCKETTE_LICENSE = MIT
LUAJIT_POCKETTE_LICENSE_FILES = COPYRIGHT
LUAJIT_POCKETTE_INSTALL_STAGING = YES

define LUAJIT_POCKETTE_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) PREFIX="/usr" \
		STATIC_CC="$(TARGET_CC)" DYNAMIC_CC="$(TARGET_CC) -fPIC" TARGET_LD="$(TARGET_CC)" \
		TARGET_AR="$(TARGET_AR) rcus" TARGET_STRIP=true \
		TARGET_CFLAGS="$(TARGET_CFLAGS)" TARGET_LDFLAGS="$(TARGET_LDFLAGS)" \
		HOST_CC="$(HOSTCC)" HOST_CFLAGS="$(HOST_CFLAGS)" HOST_LDFLAGS="$(HOST_LDFLAGS)" \
		BUILDMODE=dynamic -C $(@D) amalg
endef

define LUAJIT_POCKETTE_INSTALL_STAGING_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) PREFIX="/usr" DESTDIR="$(STAGING_DIR)" LDCONFIG=true -C $(@D) install
endef

# the library only: no luajit command, no lua symlink (bare bones; nothing in the image runs Lua scripts by themselves)
define LUAJIT_POCKETTE_INSTALL_TARGET_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) PREFIX="/usr" DESTDIR="$(@D)/inst" LDCONFIG=true -C $(@D) install
	cp -a $(@D)/inst/usr/lib/libluajit-5.1.so* $(TARGET_DIR)/usr/lib/
endef

$(eval $(generic-package))
