# Containerized MegaBasterd2

A containerized [MegaBasterd2](https://github.com/tonikelope/megabasterd) — the C++/Qt rewrite (no Java) — on [jlesage/docker-baseimage-gui](https://github.com/jlesage/docker-baseimage-gui) `ubuntu-24.04`. Same UX as the old image: noVNC web UI on port 5800, no login.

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

Run with: `docker compose up`, then open `http://<host>:5800/`. Downloads default to `/output`.

## Volumes

- `/config` — the whole MB2 profile (XDG dirs are redirected: `/config/xdg/data/MegaBasterd/MegaBasterd 2/` for data, `/config/xdg/config/MegaBasterd/MegaBasterd 2.conf` for settings). Back up all of `/config`.
- `/output` — default download destination.

## Credential store (GNOME Keyring)

MB2 stores saved account passwords via libsecret/GNOME Keyring. The image unlocks the login keyring (`/config/xdg/data/keyrings/login.keyring`) on start with a password taken from, in order: `/run/secrets/keyring_password` (mount a docker secret — must exist, be readable by the app user, and be non-empty/non-whitespace, otherwise it is ignored with a warning), or `/config/.keyring-password` — generated randomly on first start (mode 0600) and persisted in the `/config` volume. Example compose snippet: `secrets: [keyring_password]` + `secrets: keyring_password: {file: ./keyring_password.txt}`. If the keyring cannot be unlocked (e.g. the password source changed), a WARNING is logged and the app still starts. **A `/config` backup is equivalent to the stored MEGA account passwords** (keyring + unlock password) — protect `/config` and its backups, and always back up/restore dotfiles: `.keyring-password` and `xdg/data/keyrings/` must come from the same snapshot. Recovery after a password-source change: restore the matching password file, or delete `login.keyring`/`user.keystore` and re-enter accounts in MegaDoctor.

## Migrating from the legacy Java MegaBasterd (8.x)

MB2 cannot read the old `megabasterd.db` sqlite file directly. On first start, if an old profile (`/config/MegaBasterd/.megabasterd*/megabasterd.db`) is found and no MB2 profile exists yet, the container exports to `/config/megabasterd2-import/`:

- `accounts.txt` — `email#password` per line → **MegaDoctor → Import accounts** (passwords containing `#` need manual fixing; AES-only accounts are not exported)
- `links.txt` — saved download links, one per line → **New download** or the TXT watch folder
- `old-settings.txt` — `key=value` dump for reference; MB2's settings schema differs

The old profile is left untouched and the export runs once (marker: `/config/.megabasterd2-migration-done`). Delete the import folder when done — it contains plaintext credentials.
