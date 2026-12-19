#!/bin/sh

# Unlock/create an empty-password login keyring so MB2's libsecret credential
# store works headless (best effort)
echo -n "" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1 || true

# Clear stale locks from a previous container instance (otherwise the app
# exits immediately); upstream's own docker setup does the same
profile="$HOME/.local/share/MegaBasterd/MegaBasterd 2"
rm -f -- "$profile/desktop.lock" "$profile/smartproxy.sqlite3.lock" "$profile/transfer-history.sqlite3.lock" 2>/dev/null || true

cd /config
exec /opt/app/bin/megabasterd2
