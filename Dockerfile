FROM jlesage/baseimage-gui:ubuntu-26.04-v4.15.3

ARG TARGETARCH
ARG MB2_VERSION=1.0.20
# SHA-256 of the MegaBasterd2 release zips, pinned per arch.
# Refreshed automatically by .github/workflows/auto-update.yml.
ARG MB2_SHA256_AMD64=36af793bcf2af90e333da441be219e8b66b55a5186f15ac6314f16d1d7044707
ARG MB2_SHA256_ARM64=11f6c3b3a2052c15522f57b5955fd0395b698b21291fd267dfb43f9fd4a6b97b

# KasmVNC (browser VNC with password auth) replaces the old jlesage/baseimage-gui
# X11VNC stack. Same pinned deb + hashes as upstream megabasterd docker/Dockerfile.
ADD https://github.com/kasmtech/KasmVNC/releases/download/v1.5.2/kasmvncserver_ubuntu_noble_1.5.2_${TARGETARCH}.deb /tmp/kasm.deb
RUN case "$TARGETARCH" in \
      amd64) kasm_sha=89a5d1fbe9e032b122202be158a2b25f15c97e0a5b8dcf92a5e6835c7b7b2acd ;; \
      arm64) kasm_sha=4d680f3d1eb77fb155ae67af7f9fa25d7fbd38a7f69ae146784c7f738e2eed1a ;; \
      *) echo "Unsupported arch $TARGETARCH" >&2; exit 1 ;; esac \
 && echo "$kasm_sha  /tmp/kasm.deb" | sha256sum -c - \
 && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      /tmp/kasm.deb \
      openbox dbus-x11 gnome-keyring pcmanfm xdg-utils file x11-utils \
      libgtk-3-0t64 libopengl0 libegl1 libxkbcommon-x11-0 libxcb-cursor0 \
      libxcb-icccm4 libxcb-keysyms1 libxcb-xinerama0 libxcb-render-util0 \
      libglib2.0-bin adwaita-icon-theme shared-mime-info \
      libcrypto++8t64 libsodium23 libuv1t64 libicu74 libsecret-1-0 libsqlite3-0 \
      libva-drm2 libpulse0 libasound2t64 \
      tzdata fonts-dejavu-core unzip ca-certificates curl wget openssl sqlite3 procps \
 && rm -rf /var/lib/apt/lists/* /tmp/kasm.deb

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
 && mkdir -p /config /output \
 && chmod 0755 /opt/start.sh /opt/run.sh /opt/migrate-legacy.sh \
 && chmod 0644 /etc/mb2.xml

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
      org.opencontainers.image.description="Docker container for MegaBasterd2 (C++/Qt) with KasmVNC browser access" \
      org.opencontainers.image.version="${MB2_VERSION}" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

ENTRYPOINT ["/opt/start.sh"]
