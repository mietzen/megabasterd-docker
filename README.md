# Containerized MegaBasterd2

A containerized [MegaBasterd2](https://github.com/tonikelope/megabasterd) — the C++/Qt rewrite (no Java) — running on `ubuntu:24.04` with [KasmVNC](https://github.com/kasmtech/KasmVNC) for browser access. The old `jlesage/docker-baseimage-gui` X11VNC base image is no longer used; a VNC server is still needed because MB2 is a desktop app, and KasmVNC provides it with built-in password auth on the same port (5800).

This repo has active CI/CD, updates are fully automatically build, tested, merged and released as mutli arch image.

Supported archichectures:
- amd64
- arm64

## Docker Compose

Create a `docker-compose.yaml`:

```yaml
version: '3'
services:
  megabasterd2:
    image: mietzen/megabasterd:latest
    container_name: megabasterd2
    restart: unless-stopped
    ports:
      - 5800:5800
    environment:
      - TZ=Europe/Berlin
      # Optional: set explicit passwords instead of the generated files in /config
      # - VNC_PASSWORD=...      (VNC session password shown in the noVNC login, >= 8 chars, only first 8 used)
      # - KEYRING_PASSWORD=...  (gnome-keyring unlock for saved account credentials)
      # Optional: match the container user to host uid/gid so volume files keep ownership
      # - USER_ID=1000
      # - GROUP_ID=1000
    volumes:
      - ./config:/config
      - ./output:/output
```

Run with: `docker compose up`. Then open `http://<host>:5800/` — the noVNC page loads directly (no browser auth popup) and asks for the VNC password in-page (`VNC_PASSWORD`, or the generated `/config/vnc_password` inside the volume). Downloads default to `/output`.

## Volumes

- `/config` — the whole MB2 profile: `~/.local/share/MegaBasterd/MegaBasterd 2/` (sqlite: accounts, transfers, smartproxy), `~/.config/MegaBasterd/MegaBasterd 2.conf` (settings), plus generated `vnc_password` / `keyring_password` if the env vars are not set.
- `/output` — default download destination.

## Migrating from the legacy Java MegaBasterd (8.x)

MB2 cannot read the old `megabasterd.db` sqlite file directly. On first start, if an old profile (`/config/MegaBasterd/.megabasterd*/megabasterd.db`) is found and no MB2 profile exists yet, the container exports to `/config/megabasterd2-import/`:

- `accounts.txt` — `email#password` per line → import via **MegaDoctor → Import accounts**
- `links.txt` — saved download links, one per line → paste into **New download** or use the TXT watch folder (Settings → Downloads)
- `old-settings.txt` — raw `key=value` dump for reference; MB2's settings schema differs, so reconfigure in Settings

The old profile is left untouched. Delete the import folder when done.
