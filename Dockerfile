FROM jlesage/baseimage-gui:ubuntu-24.04-v4.15.3
# ubuntu-24.04 (not 26.04): upstream's own MB2 docker image targets 24.04 and the
# MB2 binary links against its system sonames (libicu74, libsodium23, ...),
# which 26.04 no longer ships.

ARG TARGETARCH
ARG MB2_VERSION=1.0.23
# SHA-256 of the MegaBasterd2 release zips, pinned per arch.
# Refreshed automatically by .github/workflows/auto-update.yml.
ARG MB2_SHA256_AMD64=36426719e8ea275be35ffc4277a16289046d96273ed33fb75309d558a8e04b4d
ARG MB2_SHA256_ARM64=556f6ec56bbbb01d9055a6685108a2c2530fa8fb11d5c09bc3b8e95532e05632

ENV APP_ICON="https://raw.githubusercontent.com/tonikelope/megabasterd/master/src/ui/assets/about/mbasterd_logo_nuevo.png"

# Qt/GL runtime deps for the MB2 binary (the glibc ubuntu base runs it natively;
# the alpine variant cannot - gcompat lacks __libc_single_threaded).
# libsodium23/libcrypto++8t64/libuv1t64/libicu74/libpulse0/libasound2t64 are the
# system sonames the MB2 binary (and its bundled ffmpeg) link against on ubuntu
# 24.04 - same set as upstream's own Dockerfile. The amd64 zip bundles some of
# them, the arm64 zip does not, so install them for both arches.
RUN add-pkg \
    sqlite3 \
    libsodium23 libcrypto++8t64 libuv1t64 libicu74 libpulse0 libasound2t64 \
    libgl1 libopengl0 libegl1 libxkbcommon0 libxkbcommon-x11-0 \
    libxcb-cursor0 libxcb-icccm4 libxcb-keysyms1 libxcb-xinerama0 libxcb-render-util0 \
    libxcb-shape0 libxcb-randr0 libxcb-xfixes0 libxcb-image0 libxcb-sync1 \
    libxcb-render0 libxcb-shm0 libxcb-xkb1 libx11-xcb1 \
    libsm6 libice6 \
    libgtk-3-0t64 libglib2.0-0 libsecret-1-0 \
    dbus-x11 gnome-keyring \
    fonts-dejavu-core unzip curl wget ca-certificates

RUN install_app_icon.sh ${APP_ICON}

# MegaBasterd2 app package (C++/Qt rewrite, no Java). Zip is downloaded per arch,
# verified against the pinned SHA-256, and the ELF machine type is checked so a
# wrong-arch zip can never produce a broken image.
RUN case "$TARGETARCH" in \
      amd64) sha="$MB2_SHA256_AMD64"; zarch=x64 ;; \
      arm64) sha="$MB2_SHA256_ARM64"; zarch=arm64 ;; \
      *) echo "Unsupported arch $TARGETARCH" >&2; exit 1 ;; esac \
 && curl -fsSL -o /tmp/app.zip \
      "https://github.com/tonikelope/megabasterd/releases/download/${MB2_VERSION}/MegaBasterd2-${MB2_VERSION}-Linux-${zarch}.zip" \
 && echo "$sha  /tmp/app.zip" | sha256sum -c - \
 && unzip -q /tmp/app.zip -d /opt && mv /opt/MegaBasterd2-* /opt/app \
 && chmod +x /opt/app/bin/megabasterd2 /opt/app/bin/media/ff* \
 && case "$TARGETARCH:$(od -An -tu2 -j18 -N2 /opt/app/bin/megabasterd2 | tr -d ' ')" in \
      amd64:62|arm64:183) ;; *) echo "Wrong app.zip for $TARGETARCH" >&2; exit 1 ;; esac \
 && rm /tmp/app.zip

COPY rootfs/ /

# jlesage cont-init.d scripts and startapp.sh must be executable
RUN chmod 0755 /startapp.sh /etc/cont-init.d/*

RUN set-cont-env APP_NAME MegaBasterd2 && \
    set-cont-env DOCKER_IMAGE_VERSION ${MB2_VERSION} && \
    set-cont-env APP_VERSION ${MB2_VERSION} && \
    set-cont-env QT_QUICK_BACKEND software && \
    set-cont-env LANG C.UTF-8

VOLUME ["/output", "/config"]

EXPOSE 5800

LABEL \
      org.label-schema.name="MegaBasterd2" \
      org.label-schema.description="Docker container for MegaBasterd2 (C++/Qt)" \
      org.label-schema.version="${MB2_VERSION}" \
      org.label-schema.schema-version="1.0"
