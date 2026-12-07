################################################################################
# AGS 3.6: the same PortMaster-New file and hash as r3i6nos's tools/runtimes/ags/runtime.conf, extracted. One aarch64 executable with
# SDL2 built in (needs only libc and libstdc++). The squashfs has no licence files: AGS's are kept beside this file (licences/, from tag v3.6.2.22).
# A prebuilt binary: building AGS from source (for the Cortex-A35 and the image's SDL2) is a roadmap item.
################################################################################

AGS_POCKETTE_VERSION = 3.6
AGS_POCKETTE_SOURCE = ags_$(AGS_POCKETTE_VERSION).aarch64.squashfs
AGS_POCKETTE_SITE = https://raw.githubusercontent.com/PortsMaster/PortMaster-New/16a1a4b7d3712ec59558d3281c0108abf370c24b/runtimes
AGS_POCKETTE_LICENSE = Artistic-2.0
AGS_POCKETTE_LICENSE_FILES = License.txt Copyright.txt
AGS_POCKETTE_EXTRACT_DEPENDENCIES = host-squashfs

define AGS_POCKETTE_EXTRACT_CMDS
	$(HOST_DIR)/bin/unsquashfs -no-xattrs -f -d $(@D) $(AGS_POCKETTE_DL_DIR)/$(AGS_POCKETTE_SOURCE)
	cp $(AGS_POCKETTE_PKGDIR)/licences/* $(@D)/
endef

define AGS_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/ags_3.6.aarch64 $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/ags_3.6.aarch64
	$(INSTALL) -m 0644 $(@D)/License.txt $(@D)/Copyright.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/
	printf 'Adventure Game Studio 3.6 engine: Artistic-2.0 (License.txt, Copyright.txt)\nsource: https://github.com/adventuregamestudio/ags\nbinary: PortMaster-New 16a1a4b runtimes/ags_3.6.aarch64.squashfs\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/NOTICE.pockette
endef

$(eval $(generic-package))
