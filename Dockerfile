FROM jlesage/baseimage-gui:ubuntu-26.04-v4.15.3

ARG TARGETARCH
ARG MB2_VERSION=1.0.20
# SHA-256 of the MegaBasterd2 release zips, pinned per arch.
# Refreshed automatically by .github/workflows/auto-update.yml.
ARG MB2_SHA256_AMD64=36af793bcf2af90e333da441be219e8b66b55a5186f15ac6314f16d1d7044707
ARG MB2_SHA256_ARM64=11f6c3b3a2052c15522f57b5955fd0395b698b21291fd267dfb43f9fd4a6b97b
# noVNC web client (the deb package is missing package.json and breaks module
# loading; use the pinned upstream source tarball instead)
ARG NOVNC_VERSION=1.7.0
ARG NOVNC_SHA256=b1003a11b6e6e8d8f7f5e5586daae7f8ca651d8aee0aa155ff9ac841c48f52c6

# Classic Xvnc + noVNC + websockify stack (same UX as the old jlesage/baseimage-gui
# image: open the URL, desktop appears, no login) on glibc Ubuntu, because the
# MB2 binary is a glibc build and does not run on alpine/musl (gcompat lacks
# __libc_single_threaded).
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      tigervnc-standalone-server websockify openbox \
      libgl1 libopengl0 libegl1 libxkbcommon0 libxkbcommon-x11-0 \
      libxcb-cursor0 libxcb-icccm4 libxcb-keysyms1 libxcb-xinerama0 libxcb-render-util0 \
      libgtk-3-0t64 libglib2.0-bin libsecret-1-0 libsqlite3-0 dbus-x11 gnome-keyring \
      fonts-dejavu-core tzdata ca-certificates curl wget unzip openssl sqlite3 procps x11-utils \
 && rm -rf /var/lib/apt/lists/*

# noVNC web client, pinned; vnc_lite.html auto-connects on load - serve it at /
# like the old jlesage image did
RUN curl -fsSL -o /tmp/novnc.tar.gz \
      "https://github.com/novnc/noVNC/archive/refs/tags/v${NOVNC_VERSION}.tar.gz" \
 && echo "$NOVNC_SHA256  /tmp/novnc.tar.gz" | sha256sum -c - \
 && mkdir -p /usr/share/novnc \
 && tar xzf /tmp/novnc.tar.gz -C /usr/share/novnc --strip-components=1 \
 && rm /tmp/novnc.tar.gz \
 && ln -sf vnc_lite.html /usr/share/novnc/index.html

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

RUN useradd -m -s /bin/bash mb2 \
 && mkdir -p /config /output /tmp/.X11-unix \
 && chmod 1777 /tmp/.X11-unix \
 && chmod 0755 /opt/start.sh /opt/run.sh /opt/migrate-legacy.sh

ENV APP_NAME="MegaBasterd2" \
    APP_VERSION="${MB2_VERSION}" \
    TZ=UTC \
    DISPLAY=:1 \
    QT_QUICK_BACKEND=software \
    LANG=C.UTF-8

VOLUME ["/config", "/output"]

EXPOSE 5800

LABEL \
      org.opencontainers.image.title="MegaBasterd2" \
      org.opencontainers.image.description="Docker container for MegaBasterd2 (C++/Qt) with Xvnc+noVNC web access" \
      org.opencontainers.image.version="${MB2_VERSION}" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

ENTRYPOINT ["/opt/start.sh"]
