################################################################################
#
# mali-kbase-pockette: Arm's Mali Bifrost kernel driver for the GPU switch (docs/GPU-SWITCH.md, pins in docs/PINS.md)
#
################################################################################

# ROCKNIX's mali_kbase (Arm's r54p2-02eac0 with ROCKNIX's fixes), the commit ROCKNIX pairs with libmali g29p1 on the RK3326
MALI_KBASE_POCKETTE_VERSION = 39da994bb6fc8819e5e8c1873907dd21d17e53c1
MALI_KBASE_POCKETTE_SITE = $(call github,rocknix,mali_kbase,$(MALI_KBASE_POCKETTE_VERSION))
MALI_KBASE_POCKETTE_LICENSE = GPL-2.0 WITH Linux-syscall-note
MALI_KBASE_POCKETTE_LICENSE_FILES = product/kernel/license.txt
MALI_KBASE_POCKETTE_DEPENDENCIES = linux

MALI_KBASE_POCKETTE_SRC = $(@D)/product/kernel/drivers/gpu/arm/midgard
# as ROCKNIX builds it for the RK3326: the devicetree platform (it follows the kernel's power domains), real hardware
MALI_KBASE_POCKETTE_OPTS = KDIR=$(LINUX_DIR) CONFIG_MALI_MIDGARD=m CONFIG_MALI_PLATFORM_NAME=devicetree CONFIG_MALI_REAL_HW=y

define MALI_KBASE_POCKETTE_BUILD_CMDS
	$(LINUX_MAKE_ENV) $(MAKE) $(LINUX_MAKE_FLAGS) -C $(MALI_KBASE_POCKETTE_SRC) $(MALI_KBASE_POCKETTE_OPTS)
endef

# into updates/, so the module list's cut (select-modules.py, which walks kernel/) keeps it; depmod runs after, in target-finalize
define MALI_KBASE_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0644 $(MALI_KBASE_POCKETTE_SRC)/mali_kbase.ko \
		$(TARGET_DIR)/lib/modules/$(LINUX_VERSION_PROBED)/updates/mali_kbase.ko
endef

$(eval $(generic-package))
