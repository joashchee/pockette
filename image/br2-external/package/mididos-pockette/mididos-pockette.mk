################################################################################
# mididos: its host and DOSBox Pure, both downloaded at pinned commits and checked here (mididos-pockette.hash), so a release's source
# is exactly what was built. image/build.sh --mididos DIR builds the host from a local checkout instead (PK_MIDIDOS_DIR; read only),
# for trying work in progress: such an image is not for a release (image/release.sh refuses it).
# The DOSBox Pure commit and hash must be those of the host's core/PIN; the build stops when they differ.
################################################################################

MIDIDOS_POCKETTE_VERSION = 34362414999c5cf55e1481d93c3332d460df539d
MIDIDOS_POCKETTE_SITE = https://codeberg.org/schelling/dosbox-pure/archive
MIDIDOS_POCKETTE_SOURCE = $(MIDIDOS_POCKETTE_VERSION).tar.gz
# mididos's host (github.com/joashchee/mididos)
MIDIDOS_POCKETTE_HOST_VERSION = f5dde1c7d5e4c406bc3dd7830fc82cc5188c25a6
MIDIDOS_POCKETTE_EXTRA_DOWNLOADS = https://github.com/joashchee/mididos/archive/$(MIDIDOS_POCKETTE_HOST_VERSION).tar.gz
MIDIDOS_POCKETTE_LICENSE = GPL-2.0+
MIDIDOS_POCKETTE_LICENSE_FILES = LICENSE
MIDIDOS_POCKETTE_DEPENDENCIES = sdl2 alsa-lib host-pkgconf

ifneq ($(PK_MIDIDOS_DIR),)
PK_MIDIDOS_SRC = $(PK_MIDIDOS_DIR)
PK_MIDIDOS_FROM = local checkout, NOT FOR A RELEASE
else
PK_MIDIDOS_SRC = $(@D)/mididos-host
PK_MIDIDOS_FROM = github.com/joashchee/mididos commit $(MIDIDOS_POCKETTE_HOST_VERSION)
define MIDIDOS_POCKETTE_EXTRACT_HOST
	rm -rf $(@D)/mididos-host && mkdir -p $(@D)/mididos-host
	tar xzf $(MIDIDOS_POCKETTE_DL_DIR)/$(MIDIDOS_POCKETTE_HOST_VERSION).tar.gz --strip-components=1 -C $(@D)/mididos-host
endef
MIDIDOS_POCKETTE_POST_EXTRACT_HOOKS += MIDIDOS_POCKETTE_EXTRACT_HOST
endif

# never -march=native or -mcpu=native: the same cortex-a35 as the rest of the image
MIDIDOS_POCKETTE_MAKE = $(TARGET_MAKE_ENV) $(MAKE) -C $(PK_MIDIDOS_SRC) \
	CC="$(TARGET_CC)" CXX="$(TARGET_CXX)" STRIP="$(TARGET_STRIP)" PKG_CONFIG="$(PKG_CONFIG_HOST_BINARY)" \
	CPUFLAGS="-mcpu=cortex-a35" CORE_SRC=$(@D) OUT=$(@D)/mididos-out

define MIDIDOS_POCKETTE_BUILD_CMDS
	grep -qx 'DBP_COMMIT=$(MIDIDOS_POCKETTE_VERSION)' $(PK_MIDIDOS_SRC)/core/PIN || \
		{ echo "mididos-pockette: the checkout pins another DOSBox Pure commit; update this package's version and hash"; exit 1; }
	$(MIDIDOS_POCKETTE_MAKE) all
endef

define MIDIDOS_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/mididos $(TARGET_DIR)/usr/bin/mididos
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/dosbox_pure_libretro.so $(TARGET_DIR)/usr/lib/mididos/dosbox_pure_libretro.so
	$(INSTALL) -D -m 0644 $(@D)/LICENSE $(TARGET_DIR)/usr/share/pockette/licences/mididos/LICENSE
	$(INSTALL) -D -m 0644 $(@D)/mididos-out/LICENCES.txt $(TARGET_DIR)/usr/share/pockette/licences/mididos/LICENCES.txt
	printf 'mididos %s (%s), DOSBox Pure %s\n' "$$(cat $(PK_MIDIDOS_SRC)/VERSION)" "$(PK_MIDIDOS_FROM)" $(MIDIDOS_POCKETTE_VERSION) > $(TARGET_DIR)/usr/share/pockette/licences/mididos/SOURCE
endef

$(eval $(generic-package))
