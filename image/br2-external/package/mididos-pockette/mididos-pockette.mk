################################################################################
# mididos: its host and DOSBox Pure, both downloaded at pinned commits and checked here (mididos-pockette.hash), so a release's source
# is exactly what was built. image/build.sh --mididos DIR builds the host from a local checkout instead (PK_MIDIDOS_DIR; read only),
# for trying work in progress: such an image is not for a release (image/release.sh refuses it).
# The DOSBox Pure commit and hash must be those of the host's core/PIN; the build stops when they differ.
# Built with its General MIDI synthesizer (SYNTH=1: Rust from Buildroot's host toolchain, offline, no crate from outside the host's
# tree) and its one sound bank, Fluid (R3) GM (MIT, 148 MB), taken from Debian's source package at the hash of the host's
# soundfont/PIN (asked by mididos 2026-12-14, on the maintainer's decisions there); the build stops when the pins differ.
################################################################################

MIDIDOS_POCKETTE_VERSION = 34362414999c5cf55e1481d93c3332d460df539d
MIDIDOS_POCKETTE_SITE = https://codeberg.org/schelling/dosbox-pure/archive
MIDIDOS_POCKETTE_SOURCE = $(MIDIDOS_POCKETTE_VERSION).tar.gz
# mididos's host (github.com/joashchee/mididos), v0.7.0 and one commit after it (the eighth blocks)
MIDIDOS_POCKETTE_HOST_VERSION = ddb277e461d5b0bf73717621b16ef0e5d084870c
# the synthesizer's bank: Debian's fluid-soundfont source (the URL and hash of the host's soundfont/PIN)
MIDIDOS_POCKETTE_BANK_SOURCE = fluid-soundfont_3.1.orig.tar.gz
MIDIDOS_POCKETTE_BANK_DIR = fluid-soundfont-3.1
MIDIDOS_POCKETTE_EXTRA_DOWNLOADS = https://github.com/joashchee/mididos/archive/$(MIDIDOS_POCKETTE_HOST_VERSION).tar.gz \
	https://deb.debian.org/debian/pool/main/f/fluid-soundfont/$(MIDIDOS_POCKETTE_BANK_SOURCE)
MIDIDOS_POCKETTE_LICENSE = GPL-2.0+, MIT (Fluid R3 GM sound bank)
MIDIDOS_POCKETTE_LICENSE_FILES = LICENSE
MIDIDOS_POCKETTE_DEPENDENCIES = sdl2 alsa-lib host-pkgconf host-rustc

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

# the bank with its licence and readme, out of Debian's tarball
define MIDIDOS_POCKETTE_EXTRACT_BANK
	rm -rf $(@D)/bank && mkdir -p $(@D)/bank
	tar xzf $(MIDIDOS_POCKETTE_DL_DIR)/$(MIDIDOS_POCKETTE_BANK_SOURCE) --strip-components=1 -C $(@D)/bank \
		$(MIDIDOS_POCKETTE_BANK_DIR)/FluidR3_GM.sf2 $(MIDIDOS_POCKETTE_BANK_DIR)/COPYING $(MIDIDOS_POCKETTE_BANK_DIR)/README
endef
MIDIDOS_POCKETTE_POST_EXTRACT_HOOKS += MIDIDOS_POCKETTE_EXTRACT_BANK

# never -march=native or -mcpu=native: the same cortex-a35 as the rest of the image (the Rust part too, by the host's RUSTFLAGS_CPU)
MIDIDOS_POCKETTE_MAKE = $(TARGET_MAKE_ENV) $(PKG_CARGO_ENV) $(MAKE) -C $(PK_MIDIDOS_SRC) \
	CC="$(TARGET_CC)" CXX="$(TARGET_CXX)" STRIP="$(TARGET_STRIP)" PKG_CONFIG="$(PKG_CONFIG_HOST_BINARY)" \
	CPUFLAGS="-mcpu=cortex-a35" CORE_SRC=$(@D) OUT=$(@D)/mididos-out \
	SYNTH=1 CARGO=$(HOST_DIR)/bin/cargo RUST_TARGET=$(RUSTC_TARGET_NAME)

# The bank goes where the host's Makefile would fetch it to, newer than its rule's inputs, so the build fetches nothing.
define MIDIDOS_POCKETTE_BUILD_CMDS
	grep -qx 'DBP_COMMIT=$(MIDIDOS_POCKETTE_VERSION)' $(PK_MIDIDOS_SRC)/core/PIN || \
		{ echo "mididos-pockette: the checkout pins another DOSBox Pure commit; update this package's version and hash"; exit 1; }
	grep -q '^SF_URL=.*/$(MIDIDOS_POCKETTE_BANK_SOURCE)$$' $(PK_MIDIDOS_SRC)/soundfont/PIN || \
		{ echo "mididos-pockette: the checkout pins another sound bank; update this package's bank and hash"; exit 1; }
	[ "$$(sha256sum $(@D)/bank/FluidR3_GM.sf2 | cut -d' ' -f1)" = "$$(sed -n 's/^SF2_SHA256=//p' $(PK_MIDIDOS_SRC)/soundfont/PIN)" ] || \
		{ echo "mididos-pockette: FluidR3_GM.sf2 is not the one the checkout pins"; exit 1; }
	mkdir -p $(@D)/mididos-out
	cp $(@D)/bank/FluidR3_GM.sf2 $(@D)/mididos-out/FluidR3_GM.sf2
	touch $(@D)/mididos-out/FluidR3_GM.sf2
	$(MIDIDOS_POCKETTE_MAKE) all
endef

define MIDIDOS_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/mididos $(TARGET_DIR)/usr/bin/mididos
	$(INSTALL) -D -m 0755 $(@D)/mididos-out/dosbox_pure_libretro.so $(TARGET_DIR)/usr/lib/mididos/dosbox_pure_libretro.so
	$(INSTALL) -D -m 0644 $(@D)/mididos-out/FluidR3_GM.sf2 $(TARGET_DIR)/usr/share/mididos/FluidR3_GM.sf2
	$(INSTALL) -D -m 0644 $(@D)/LICENSE $(TARGET_DIR)/usr/share/pockette/licences/mididos/LICENSE
	$(INSTALL) -D -m 0644 $(@D)/mididos-out/LICENCES.txt $(TARGET_DIR)/usr/share/pockette/licences/mididos/LICENCES.txt
	$(INSTALL) -D -m 0644 $(@D)/bank/COPYING $(TARGET_DIR)/usr/share/pockette/licences/mididos/FluidR3_GM-COPYING
	$(INSTALL) -D -m 0644 $(@D)/bank/README $(TARGET_DIR)/usr/share/pockette/licences/mididos/FluidR3_GM-README
	printf 'mididos %s (%s), DOSBox Pure %s, its synthesizer with Fluid (R3) GM from Debian %s\n' "$$(cat $(PK_MIDIDOS_SRC)/VERSION)" "$(PK_MIDIDOS_FROM)" $(MIDIDOS_POCKETTE_VERSION) $(MIDIDOS_POCKETTE_BANK_SOURCE) > $(TARGET_DIR)/usr/share/pockette/licences/mididos/SOURCE
endef

$(eval $(generic-package))
