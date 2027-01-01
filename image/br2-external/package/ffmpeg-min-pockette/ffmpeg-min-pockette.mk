################################################################################
# r3i6nos's ffmpeg-min (its tools/ffmpeg-min/build.sh, MIT; docs/NTTFILES.md): ffmpeg 5.1.6 with --disable-everything and only the demuxers,
# parsers, decoders, encoders, muxers and filters NTT-Files's Play and Picture tabs and Rec demo use, x264 (stable, build 164) linked in
# statically. The same pinned tarballs and the same component lists; cross-built here with Buildroot's toolchain for the Cortex-A35 (never
# -march=native), zlib from the image rather than static. GPL-2.0-or-later (--enable-gpl --enable-libx264; no --enable-nonfree): the GPL
# source offer covers it, as the kernel's does. ffprobe and ffplay are left out.
################################################################################

FFMPEG_MIN_POCKETTE_VERSION = 5.1.6
FFMPEG_MIN_POCKETTE_SOURCE = ffmpeg-$(FFMPEG_MIN_POCKETTE_VERSION).tar.xz
FFMPEG_MIN_POCKETTE_SITE = https://ffmpeg.org/releases
FFMPEG_MIN_POCKETTE_X264_COMMIT = baee400fa9ced6f5481a728138fed6e867b0ff7f
FFMPEG_MIN_POCKETTE_X264 = x264-$(FFMPEG_MIN_POCKETTE_X264_COMMIT).tar.bz2
FFMPEG_MIN_POCKETTE_EXTRA_DOWNLOADS = https://code.videolan.org/videolan/x264/-/archive/$(FFMPEG_MIN_POCKETTE_X264_COMMIT)/$(FFMPEG_MIN_POCKETTE_X264)
FFMPEG_MIN_POCKETTE_LICENSE = GPL-2.0+ (ffmpeg with x264), LGPL-2.1+ (the ffmpeg libraries)
FFMPEG_MIN_POCKETTE_LICENSE_FILES = COPYING.GPLv2 COPYING.LGPLv2.1 LICENSE.md
FFMPEG_MIN_POCKETTE_DEPENDENCIES = zlib host-pkgconf

FFMPEG_MIN_POCKETTE_DEMUXERS = mov,matroska,avi,asf,flv,mpegps,mpegts,mpegvideo,wav,mp3,ogg,flac,aiff,aac,wv,ac3,eac3,dts,rawvideo,image2,image2pipe,image_jpeg_pipe,image_webp_pipe,image_tiff_pipe,image_psd_pipe,image_png_pipe
FFMPEG_MIN_POCKETTE_PARSERS = png,webp,h264,hevc,aac,ac3,dca,mpegaudio,mpeg4video,mpegvideo,h263,mjpeg,vc1,vorbis,flac,opus,vp8,vp9
FFMPEG_MIN_POCKETTE_VIDEO = png,webp,tiff,psd,rawvideo,h264,hevc,mpeg4,mpeg2video,mpeg1video,vp8,vp9,wmv1,wmv2,wmv3,vc1,mjpeg,msmpeg4v1,msmpeg4v2,msmpeg4v3,h263,h263p,flv,vp6,vp6f,vp6a,cinepak,msvideo1,qtrle,svq1,svq3,prores
FFMPEG_MIN_POCKETTE_AUDIO = aac,aac_latm,mp1,mp1float,mp2,mp2float,mp3,mp3float,ac3,eac3,dca,flac,vorbis,opus,wavpack,alac,wmav1,wmav2,wmapro,pcm_s16le,pcm_s16be,pcm_u8,pcm_s24le,pcm_s32le,pcm_f32le,adpcm_ms,adpcm_ima_wav

define FFMPEG_MIN_POCKETTE_EXTRACT_X264
	mkdir -p $(@D)/pockette-x264
	$(call suitable-extractor,$(FFMPEG_MIN_POCKETTE_X264)) $(FFMPEG_MIN_POCKETTE_DL_DIR)/$(FFMPEG_MIN_POCKETTE_X264) | \
		$(TAR) --strip-components=1 -C $(@D)/pockette-x264 $(TAR_OPTIONS) -
endef
FFMPEG_MIN_POCKETTE_POST_EXTRACT_HOOKS += FFMPEG_MIN_POCKETTE_EXTRACT_X264

# x264 first: static, 8-bit 4:2:0 only, no command line (as r3i6nos's build.sh)
define FFMPEG_MIN_POCKETTE_CONFIGURE_CMDS
	cd $(@D)/pockette-x264 && $(TARGET_CONFIGURE_OPTS) AS="$(TARGET_CC)" ./configure --host=aarch64-linux --cross-prefix=$(TARGET_CROSS) \
		--prefix=$(@D)/pockette-x264-out --enable-static --enable-strip --disable-cli --disable-opencl --disable-avs \
		--disable-swscale --disable-lavf --disable-ffms --disable-gpac --disable-lsmash --bit-depth=8 --chroma-format=420 --enable-pic
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)/pockette-x264
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)/pockette-x264 install-lib-static install-lib-dev
	cd $(@D) && PKG_CONFIG_PATH=$(@D)/pockette-x264-out/lib/pkgconfig PKG_CONFIG_LIBDIR=$(STAGING_DIR)/usr/lib/pkgconfig \
		PKG_CONFIG_SYSROOT_DIR=$(STAGING_DIR) ./configure \
		--enable-cross-compile --cross-prefix=$(TARGET_CROSS) --arch=aarch64 --target-os=linux \
		--cc="$(TARGET_CC)" --cxx="$(TARGET_CXX)" --pkg-config="$(PKG_CONFIG_HOST_BINARY)" --sysroot=$(STAGING_DIR) \
		--extra-cflags="$(TARGET_CFLAGS) -I$(@D)/pockette-x264-out/include" --extra-ldflags="$(TARGET_LDFLAGS) -L$(@D)/pockette-x264-out/lib" \
		--prefix=/usr --disable-everything --disable-autodetect --disable-doc --disable-network --disable-debug --enable-small \
		--disable-ffplay --disable-ffprobe --enable-ffmpeg --disable-stripping \
		--enable-protocol=file,pipe --enable-demuxer=$(FFMPEG_MIN_POCKETTE_DEMUXERS) --enable-parser=$(FFMPEG_MIN_POCKETTE_PARSERS) \
		--enable-decoder=$(FFMPEG_MIN_POCKETTE_VIDEO),$(FFMPEG_MIN_POCKETTE_AUDIO) \
		--enable-gpl --enable-libx264 --enable-zlib --pkg-config-flags=--static \
		--enable-encoder=rawvideo,pcm_s16le,libx264,aac --enable-muxer=rawvideo,pcm_s16le,mp4,matroska,webm,ipod \
		--enable-filter=scale,fps,pad,format,aresample,aformat,null,anull,setpts \
		--enable-swscale --enable-swresample
endef

define FFMPEG_MIN_POCKETTE_BUILD_CMDS
	$(TARGET_MAKE_ENV) $(MAKE) -C $(@D)
endef

define FFMPEG_MIN_POCKETTE_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/ffmpeg $(TARGET_DIR)/usr/bin/ffmpeg
	$(INSTALL) -D -m 0644 $(@D)/COPYING.GPLv2 $(TARGET_DIR)/usr/share/pockette/licences/ffmpeg-min/COPYING.GPLv2
	printf 'ffmpeg %s (ffmpeg.org, ffmpeg-%s.tar.xz) with x264 %s (code.videolan.org), GPL-2.0-or-later.\nBuilt by Pockette with r3i6nos'"'"'s ffmpeg-min flags (image/br2-external/package/ffmpeg-min-pockette); the source is offered with every release.\n' \
		$(FFMPEG_MIN_POCKETTE_VERSION) $(FFMPEG_MIN_POCKETTE_VERSION) $(FFMPEG_MIN_POCKETTE_X264_COMMIT) > $(TARGET_DIR)/usr/share/pockette/licences/ffmpeg-min/NOTICE
endef

$(eval $(generic-package))
