# AGS's command-line game tools and engine, for building and testing Pockette_Bench for AGS (tools/runtimes/ags-bench/build.sh) without Windows.
# Debian 12 arm64. Everything is pinned by hash:
# - AGS 3.6.3.17's release source: the engine (with Pockette's 0001-opengl-es2-on-linux.patch, as in the image), the script compiler
#   (agscc) and the data tools (agf2dta, agfexport, agf2dlgasc, crmpak, agspak, trac). They write the data format the 3.6.3 engine reads.
# - agsbuild, the build driver that runs them, exists only in AGS's master branch (3.6.4 in development): built from a pinned commit, and
#   only it is taken from there.
# - SDL_sound at the commit AGS 3.6.3.17's CMake pins.
FROM debian:12
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates curl xz-utils patch build-essential cmake pkg-config \
      libsdl2-dev libogg-dev libvorbis-dev libtheora-dev xvfb xauth libgl1-mesa-dri libegl1 libgles2 libglx-mesa0 \
 && rm -rf /var/lib/apt/lists/*
ARG AGS_VER=3.6.3.17
ARG AGS_SHA=03d8b0d237ab00c618f3437213efed7f58f3e4dd64565c8112231ed4da4caaf3
ARG SDLSOUND=3a41c3de5b90355745333041b96e142ba8f5fbdf
ARG SDLSOUND_SHA=488329df00e493c35f47bf97e5ac655d86a3e53e2c4ed17c5a27d84923fd0599
ARG MASTER=cfb132e96d42eb4ed69fd9e081921b3d1b90f1fe
ARG MASTER_SHA=f41b296acd47c8876db8f65d4f4cf53af7609cc32f2a98b8d718423aa2862860
COPY 0001-opengl-es2-on-linux.patch /src/
WORKDIR /src
RUN curl -fsSL -o ags.tar.xz https://github.com/adventuregamestudio/ags/releases/download/v$AGS_VER/ags_${AGS_VER}_source.tar.xz \
 && echo "$AGS_SHA  ags.tar.xz" | sha256sum -c - \
 && curl -fsSL -o sdlsound.tgz https://github.com/icculus/SDL_sound/archive/$SDLSOUND.tar.gz \
 && echo "$SDLSOUND_SHA  sdlsound.tgz" | sha256sum -c - \
 && curl -fsSL -o master.tgz https://codeload.github.com/adventuregamestudio/ags/tar.gz/$MASTER \
 && echo "$MASTER_SHA  master.tgz" | sha256sum -c - \
 && mkdir ags sdlsound master && tar xJf ags.tar.xz --strip-components=1 -C ags && tar xzf sdlsound.tgz --strip-components=1 -C sdlsound \
 && tar xzf master.tgz --strip-components=1 -C master && rm -f *.tar.xz *.tgz \
 && cd ags && patch -p1 < /src/0001-opengl-es2-on-linux.patch
RUN cmake -S ags -B b363 -DCMAKE_BUILD_TYPE=Release -DAGS_BUILD_ENGINE=ON -DAGS_BUILD_TOOLS=ON -DAGS_BUILD_COMPILER=ON -DAGS_TESTS=OFF \
      -DAGS_USE_LOCAL_SDL2=ON -DAGS_USE_LOCAL_OGG=ON -DAGS_USE_LOCAL_VORBIS=ON -DAGS_USE_LOCAL_THEORA=ON -DAGS_OPENGLES2=ON \
      -DFETCHCONTENT_FULLY_DISCONNECTED=ON -DFETCHCONTENT_SOURCE_DIR_SDLSOUND_CONTENT=/src/sdlsound -DBUILD_SHARED_LIBS=OFF \
      -DCMAKE_C_FLAGS=-DAGS_OPENGL_ES2=1 -DCMAKE_CXX_FLAGS=-DAGS_OPENGL_ES2=1 >/dev/null \
 && cmake --build b363 -j"$(nproc)" >/dev/null \
 && cmake -S master -B bm -DCMAKE_BUILD_TYPE=Release -DAGS_BUILD_ENGINE=OFF -DAGS_BUILD_TOOLS=ON -DAGS_BUILD_COMPILER=OFF -DAGS_TESTS=OFF >/dev/null \
 && cmake --build bm --target agsbuild -j"$(nproc)" >/dev/null \
 && mkdir -p /ags/bin && find b363 -type f -perm -u+x \( -name ags -o -name agscc -o -name agf2dta -o -name agfexport -o -name agf2dlgasc \
      -o -name crmpak -o -name agspak -o -name trac -o -name spritepak \) -exec cp {} /ags/bin/ \; \
 && cp "$(find bm -type f -name agsbuild -perm -u+x)" /ags/bin/ && cp ags/Editor/AGS.Editor/Resources/agsdefns.sh /ags/agsdefns.sh \
 && ls /ags/bin && rm -rf b363 bm
ENV PATH=/ags/bin:$PATH
