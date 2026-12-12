################################################################################
# Pyxel 2.2.8 built from source: kitao/pyxel at tag v2.2.8 (MIT), the Rust engine and its PyO3 module through maturin, as Buildroot's python-maturin
# infrastructure builds it. pyxel_wrapper is a stable-ABI (abi3-py38) module linking the image's SDL2 (the Linux build does not bundle SDL).
# The Rust crates are pinned by the Cargo.lock in this folder (resolved with Rust 1.88, Buildroot's) and vendored at build time with
# `cargo vendor --locked` (every crate's source is in VENDOR for the source offer; the crate list goes to NOTICE.pockette).
# bindgen needs libclang: the host clang the graphics image already builds for Panfrost's shader compilers.
# Built to /usr/lib/pockette-runtimes/pyxel/site-packages (pockette-run-pyxel's PYTHONPATH), not into the system Python.
################################################################################

PYXEL_POCKETTE_VERSION = 2.2.8
PYXEL_POCKETTE_SOURCE = pyxel-$(PYXEL_POCKETTE_VERSION).tar.gz
PYXEL_POCKETTE_SITE = https://github.com/kitao/pyxel/archive/refs/tags/v$(PYXEL_POCKETTE_VERSION)
PYXEL_POCKETTE_SETUP_TYPE = maturin
PYXEL_POCKETTE_SUBDIR = python
PYXEL_POCKETTE_LICENSE = MIT
PYXEL_POCKETTE_LICENSE_FILES = LICENSE
PYXEL_POCKETTE_DEPENDENCIES = sdl2 python3 host-clang host-rustc

PYXEL_POCKETTE_ENV = \
	LIBCLANG_PATH=$(HOST_DIR)/lib \
	BINDGENFLAGS="--sysroot=$(STAGING_DIR) -I$(STAGING_DIR)/usr/include/SDL2 -I$(STAGING_DIR)/usr/include"

# pin the crates (Cargo.lock) and vendor them, then let cargo use only the vendor folder
define PYXEL_POCKETTE_VENDOR_CRATES
	cp $(PYXEL_POCKETTE_PKGDIR)/Cargo.lock $(@D)/rust/Cargo.lock
	mkdir -p $(@D)/.cargo
	cd $(@D) && $(PKG_CARGO_ENV) CARGO_HTTP_MULTIPLEXING=false CARGO_NET_RETRY=6 CARGO_HTTP_TIMEOUT=120 $(HOST_DIR)/bin/cargo vendor --locked --manifest-path rust/Cargo.toml VENDOR > .cargo/config.toml
endef
PYXEL_POCKETTE_PRE_CONFIGURE_HOOKS += PYXEL_POCKETTE_VENDOR_CRATES

# the build script adds the build machine's /usr/include to bindgen's search path, whose glibc headers do not match the image's: drop it
# (BINDGENFLAGS above gives the image's SDL2 and C headers instead)
define PYXEL_POCKETTE_NO_HOST_INCLUDES
	sed -i '/include_flags.push("-I\/usr\/local\/include"/d; /include_flags.push("-I\/usr\/include"/d' $(@D)/rust/pyxel-platform/build.rs
	! grep -q 'push("-I/usr/' $(@D)/rust/pyxel-platform/build.rs
endef
PYXEL_POCKETTE_PRE_CONFIGURE_HOOKS += PYXEL_POCKETTE_NO_HOST_INCLUDES

define PYXEL_POCKETTE_RELOCATE
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel
	mkdir -p $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/site-packages
	mv $(TARGET_DIR)/usr/lib/python$(PYTHON3_VERSION_MAJOR)/site-packages/pyxel $(TARGET_DIR)/usr/lib/python$(PYTHON3_VERSION_MAJOR)/site-packages/pyxel-$(PYXEL_POCKETTE_VERSION).dist-info \
		$(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/site-packages/
	rm -f $(TARGET_DIR)/usr/bin/pyxel
	$(INSTALL) -m 0644 $(@D)/LICENSE $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/LICENSE.pyxel
	{ printf 'Pyxel 2.2.8: MIT (LICENSE.pyxel)\nsource: https://github.com/kitao/pyxel (tag v2.2.8), built here with maturin and Rust, SDL2 from the image\ncrates (Cargo.lock, vendored by cargo vendor --locked):\n'; \
	  grep -A1 '^name = ' $(@D)/rust/Cargo.lock | grep -v '^--' | paste - - | sed 's/name = "\(.*\)".*version = "\(.*\)"/  \1 \2/'; } \
		> $(TARGET_DIR)/usr/lib/pockette-runtimes/pyxel/NOTICE.pockette
endef
PYXEL_POCKETTE_POST_INSTALL_TARGET_HOOKS += PYXEL_POCKETTE_RELOCATE

# legal-info saves only the downloaded tarball, which has no crates: add the vendored ones, as built, to the source it keeps
define PYXEL_POCKETTE_LEGAL_CRATES
	test -d $(PYXEL_POCKETTE_DIR)/VENDOR
	mkdir -p $(PYXEL_POCKETTE_REDIST_SOURCES_DIR)
	tar czf $(PYXEL_POCKETTE_REDIST_SOURCES_DIR)/pyxel-$(PYXEL_POCKETTE_VERSION)-crates.tar.gz -C $(PYXEL_POCKETTE_DIR) VENDOR rust/Cargo.lock
endef
PYXEL_POCKETTE_POST_LEGAL_INFO_HOOKS += PYXEL_POCKETTE_LEGAL_CRATES

$(eval $(python-package))

# the infrastructure vendors crates at download time, which needs a Cargo.lock in the tarball (this one has none): done in the pre-configure hook above
PYXEL_POCKETTE_DOWNLOAD_POST_PROCESS =

