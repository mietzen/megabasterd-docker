# Containerized MegaBasterd2

A containerized [MegaBasterd2](https://github.com/tonikelope/megabasterd) — the C++/Qt rewrite (no Java) — on [jlesage/docker-baseimage-gui](https://github.com/jlesage/docker-baseimage-gui) `ubuntu-26.04` (glibc; the alpine variant cannot run the glibc-built MB2 binary). Same UX as the old image: full noVNC web UI with sidebar on port 5800, no login.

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
      # Optional: match the container user to host uid/gid so volume files keep ownership
      # - USER_ID=1000
      # - GROUP_ID=1000
    volumes:
      - ./config:/config
      - ./output:/output
```

Run with: `docker compose up`. Then open `http://<host>:5800/` — the full noVNC UI with sidebar loads directly, no login (only reachable via internal DNS + caddy on the LAN). The desktop appears in the browser. Downloads default to `/output` (set in MB2 Settings).

## Volumes

- `/config` — the whole MB2 profile: `~/.local/share/MegaBasterd/MegaBasterd 2/` (sqlite: accounts, transfers, smartproxy) and `~/.config/MegaBasterd/MegaBasterd 2.conf` (settings).
- `/output` — default download destination.

## Migrating from the legacy Java MegaBasterd (8.x)

MB2 cannot read the old `megabasterd.db` sqlite file directly. On first start, if an old profile (`/config/MegaBasterd/.megabasterd*/megabasterd.db`) is found and no MB2 profile exists yet, the container exports to `/config/megabasterd2-import/`:

- `accounts.txt` — `email#password` per line → import via **MegaDoctor → Import accounts**
- `links.txt` — saved download links, one per line → paste into **New download** or use the TXT watch folder (Settings → Downloads)
- `old-settings.txt` — raw `key=value` dump for reference; MB2's settings schema differs, so reconfigure in Settings

The old profile is left untouched. Delete the import folder when done.
