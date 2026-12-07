################################################################################
#
# pockette-rkbin: Rockchip's RK3326 boot binaries, pinned (Buildroot's own rockchip-rkbin pin has DDR v2.11; Pockette's decision is v2.12)
#
################################################################################

POCKETTE_RKBIN_VERSION = 3e288fe814e059dd06833495f845cab04ac20a5c
POCKETTE_RKBIN_SITE = $(call github,rockchip-linux,rkbin,$(POCKETTE_RKBIN_VERSION))
POCKETTE_RKBIN_LICENSE = PROPRIETARY (Rockchip rkbin LICENSE)
POCKETTE_RKBIN_LICENSE_FILES = LICENSE
# the archive holds every Rockchip chip's binaries: legal-info keeps the licence, not the archive
POCKETTE_RKBIN_REDISTRIBUTE = NO
POCKETTE_RKBIN_INSTALL_IMAGES = YES
POCKETTE_RKBIN_INSTALL_TARGET = NO
POCKETTE_RKBIN_TPL = bin/rk33/rk3326_ddr_333MHz_v2.12.bin
POCKETTE_RKBIN_BL31 = bin/rk33/rk3326_bl31_v1.37.elf

define POCKETTE_RKBIN_INSTALL_IMAGES_CMDS
	$(INSTALL) -D -m 0644 $(@D)/$(POCKETTE_RKBIN_TPL) $(BINARIES_DIR)/$(notdir $(POCKETTE_RKBIN_TPL))
	$(INSTALL) -D -m 0644 $(@D)/$(POCKETTE_RKBIN_BL31) $(BINARIES_DIR)/$(notdir $(POCKETTE_RKBIN_BL31))
	$(INSTALL) -D -m 0644 $(@D)/LICENSE $(BINARIES_DIR)/rkbin-LICENSE
endef

$(eval $(generic-package))
