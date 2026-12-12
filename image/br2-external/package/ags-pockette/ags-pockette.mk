################################################################################
# The Adventure Game Studio engine 3.6.3.17, built from AGS's release source (decided 2026-12-08; docs/RUNTIMES.md). It replaces PortMaster's
# prebuilt "3.6.3.0" (r3i6nos's pin), a pre-release that refuses every game made with the released AGS 3.6.3 (data format 3060316); an AGS
# engine loads every older format, so older games still run. Built for the Cortex-A35 (Buildroot's flags, never -march=native), on the image's
# SDL2, Ogg, Vorbis and Theora, drawing with OpenGL ES 2 (the image has no desktop GL): 0001 lets a Linux build ask for it.
# AGS's CMake downloads SDL_sound at configure time; Buildroot builds offline, so it is a pinned extra download (the commit and the archive
# AGS's own CMake/FetchSDL_Sound.cmake names; its SHA-1 there matches). glm, miniz, tinyxml2, freetype 2.1.3, alfont, mojoAL, apeg and glad
# are AGS's own bundled copies (their licences in the source, Copyright.txt). Allegro's configure runs a test program, which a cross build cannot:
# its answer is given (GCC's constructor attribute works on aarch64; the native build in Docker found the same). AGS's bundled libraries are
# linked into the engine (BUILD_SHARED_LIBS off: Buildroot's default made libcda and the rest shared, and the engine did not start).
# AGS's own auto-test game (adventuregamestudio/ags-test-games v0.5.15, ags3-auto-test.zip, MIT, assets CC0) goes in beside the engine,
# for the Runtime check's correctness run: a pinned extra download, not a game in the Games list.
################################################################################

AGS_POCKETTE_VERSION = 3.6.3.17
AGS_POCKETTE_SOURCE = ags_$(AGS_POCKETTE_VERSION)_source.tar.xz
AGS_POCKETTE_SITE = https://github.com/adventuregamestudio/ags/releases/download/v$(AGS_POCKETTE_VERSION)
AGS_POCKETTE_SDLSOUND_COMMIT = 3a41c3de5b90355745333041b96e142ba8f5fbdf
AGS_POCKETTE_AUTOTEST = ags3-auto-test.zip
AGS_POCKETTE_EXTRA_DOWNLOADS = https://github.com/icculus/SDL_sound/archive/$(AGS_POCKETTE_SDLSOUND_COMMIT).tar.gz \
	https://github.com/adventuregamestudio/ags-test-games/releases/download/v0.5.15/$(AGS_POCKETTE_AUTOTEST)
AGS_POCKETTE_LICENSE = Artistic-2.0 (AGS), Zlib (SDL_sound), Artistic (TiMidity in SDL_sound), public domain or MIT-0 (decoders in SDL_sound), bundled libraries per Copyright.txt
AGS_POCKETTE_LICENSE_FILES = License.txt Copyright.txt
AGS_POCKETTE_DEPENDENCIES = sdl2 libogg libvorbis libtheora host-pkgconf
AGS_POCKETTE_SUPPORTS_IN_SOURCE_BUILD = NO

define AGS_POCKETTE_EXTRACT_SDLSOUND
	mkdir -p $(@D)/pockette-sdlsound
	$(call suitable-extractor,$(AGS_POCKETTE_SDLSOUND_COMMIT).tar.gz) $(AGS_POCKETTE_DL_DIR)/$(AGS_POCKETTE_SDLSOUND_COMMIT).tar.gz | \
		$(TAR) --strip-components=1 -C $(@D)/pockette-sdlsound $(TAR_OPTIONS) -
endef
AGS_POCKETTE_POST_EXTRACT_HOOKS += AGS_POCKETTE_EXTRACT_SDLSOUND

define AGS_POCKETTE_EXTRACT_AUTOTEST
	rm -rf $(@D)/pockette-autotest && mkdir -p $(@D)/pockette-autotest
	unzip -q -o $(AGS_POCKETTE_DL_DIR)/$(AGS_POCKETTE_AUTOTEST) -d $(@D)/pockette-autotest
endef
AGS_POCKETTE_POST_EXTRACT_HOOKS += AGS_POCKETTE_EXTRACT_AUTOTEST

AGS_POCKETTE_CONF_OPTS = \
	-DAGS_BUILD_ENGINE=ON -DAGS_BUILD_TOOLS=OFF -DAGS_BUILD_COMPILER=OFF -DAGS_TESTS=OFF \
	-DAGS_USE_LOCAL_SDL2=ON -DAGS_USE_LOCAL_OGG=ON -DAGS_USE_LOCAL_VORBIS=ON -DAGS_USE_LOCAL_THEORA=ON \
	-DFETCHCONTENT_FULLY_DISCONNECTED=ON -DFETCHCONTENT_SOURCE_DIR_SDLSOUND_CONTENT=$(@D)/pockette-sdlsound \
	-DAGS_OPENGLES2=ON \
	-DALLEGRO_USE_CONSTRUCTOR_EXITCODE=0 \
	-DBUILD_SHARED_LIBS=OFF \
	-DCMAKE_C_FLAGS="$(TARGET_CFLAGS) -DAGS_OPENGL_ES2=1" \
	-DCMAKE_CXX_FLAGS="$(TARGET_CXXFLAGS) -DAGS_OPENGL_ES2=1"

define AGS_POCKETTE_INSTALL_TARGET_CMDS
	rm -rf $(TARGET_DIR)/usr/lib/pockette-runtimes/ags
	$(INSTALL) -D -m 0755 $(AGS_POCKETTE_BUILDDIR)/ags $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/ags
	$(INSTALL) -m 0644 $(@D)/License.txt $(@D)/Copyright.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/
	$(INSTALL) -m 0644 $(@D)/pockette-sdlsound/LICENSE.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/LICENSE.SDL_sound.txt
	$(INSTALL) -D -m 0644 $(@D)/pockette-autotest/ags3-auto-test.ags $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/auto-test/ags3-auto-test.ags
	$(INSTALL) -m 0644 $(@D)/pockette-autotest/acsetup.cfg $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/auto-test/acsetup.cfg
	$(INSTALL) -m 0644 $(BR2_EXTERNAL_POCKETTE_PATH)/package/ags-pockette/auto-test-LICENSE.txt $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/auto-test/LICENSE.txt
	printf 'Adventure Game Studio engine 3.6.3.17: Artistic-2.0 (License.txt, Copyright.txt)\nsource: https://github.com/adventuregamestudio/ags/releases/tag/v3.6.3.17 (ags_3.6.3.17_source.tar.xz), with Pockette'"'"'s patch 0001 (OpenGL ES 2 on Linux)\nSDL_sound: Zlib (LICENSE.SDL_sound.txt), https://github.com/icculus/SDL_sound commit 3a41c3de5b90355745333041b96e142ba8f5fbdf\nauto-test/: AGS'"'"'s auto-test game, MIT (auto-test/LICENSE.txt), https://github.com/adventuregamestudio/ags-test-games/releases/tag/v0.5.15 (ags3-auto-test.zip)\n' > $(TARGET_DIR)/usr/lib/pockette-runtimes/ags/NOTICE.pockette
endef

$(eval $(cmake-package))
