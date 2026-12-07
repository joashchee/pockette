################################################################################
# Pyxel 2.2.8: the same PortMaster-New file and hash as r3i6nos's tools/runtimes/pyxel/runtime.conf; only the wheel is kept (pyxel/ and its
# dist-info, 9 MB of 111 MB: the venv's own python3.11 links Debian 11 libraries). pyxel_wrapper.abi3.so is a stable-ABI module, so the
# image's Python 3 runs it. Links the image's SDL2. A prebuilt binary: building Pyxel from source (Rust, maturin) is a roadmap item.
################################################################################

PYXEL_POCKETTE_VERSION = 2.2.8
PYXEL_POCKETTE_SOURCE = pyxel_$(PYXEL_POCKETTE_VERSION)_python_3.11_aarch64.squashfs
PYXEL_POCKETTE_SITE = https://raw.githubusercontent.com/PortsMaster/PortMaster-New/16a1a4b7d3712ec59558d3281c0108abf370c24b/runtimes
PYXEL_POCKETTE_LICENSE = MIT
PYXEL_POCKETTE_LICENSE_FILES = LICENSE.pyxel
PYXEL_POCKETTE_EXTRACT_DEPENDENCIES = host-squashfs
PYXEL_POCKETTE_DEPENDENCIES = sdl2 python3

define PYXEL_POCKETTE_EXTRACT_CMDS
	$(HOST_DIR)/bin/unsquashfs -no-xattrs -f -d $(@D) $(PYXEL_POCKETTE_DL_DIR)/$(PYXEL_POCKETTE_SOURCE) \
		lib/python3.11/site-packages/pyxel lib/python3.11/site-packages/pyxel-2.2.8.dist-info LICENSE.pyxel
endef

define PYXEL_POCKETTE_INSTALL_TARGET_CMDS
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel
	mkdir -p $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/site-packages
	cp -a $(@D)/lib/python3.11/site-packages/pyxel $(@D)/lib/python3.11/site-packages/pyxel-2.2.8.dist-info $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/site-packages/
	$(INSTALL) -m 0644 $(@D)/LICENSE.pyxel $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/
	printf 'Pyxel 2.2.8: MIT (LICENSE.pyxel)\nsource: https://github.com/kitao/pyxel (tag v2.2.8)\nbinary: PortMaster-New 16a1a4b runtimes/pyxel_2.2.8_python_3.11_aarch64.squashfs (the wheel only)\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/NOTICE.pockette
endef

$(eval $(generic-package))
