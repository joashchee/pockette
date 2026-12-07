################################################################################
#
# pockette-pong: the pad test and performance log (docs/PONG.md); Pockette's own code, in this tree
#
################################################################################

POCKETTE_PONG_VERSION = 1
POCKETTE_PONG_SITE = $(BR2_EXTERNAL_POCKETTE_PATH)/package/pockette-pong/src
POCKETTE_PONG_SITE_METHOD = local
POCKETTE_PONG_LICENSE = MIT
POCKETTE_PONG_LICENSE_FILES = LICENSE

define POCKETTE_PONG_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D) CC="$(TARGET_CC)" CFLAGS="$(TARGET_CFLAGS)" LDFLAGS="$(TARGET_LDFLAGS)"
endef

define POCKETTE_PONG_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/pockette-pong $(TARGET_DIR)/usr/bin/pockette-pong
endef

$(eval $(generic-package))
