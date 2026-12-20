#!/bin/sh

set -e # Exit immediately if a command exits with a non-zero status.
set -u # Treat unset variables as an error.

# Make sure mandatory directories exist.
mkdir -p /config/logs

# One-time migration helper from the legacy Java MegaBasterd (8.x) profile.
# MB2 cannot read the old sqlite db directly, so export what it CAN import:
#   accounts.txt     email#password per line -> MegaDoctor -> Import accounts
#   links.txt        one MEGA link per line   -> paste into New download / watch folder
#   old-settings.txt key=value dump            -> manual reference (MB2 settings schema differs)
# The old profile itself is left untouched.
# The jlesage base sets XDG_DATA_HOME=/config/xdg/data, so the MB2 profile
# lives at /config/xdg/data/MegaBasterd/MegaBasterd 2 (not /config/.local/share).
# The marker lives OUTSIDE the import dir so that deleting /config/megabasterd2-import
# (as the README instructs) is final and does not resurrect plaintext credentials.
marker=/config/.megabasterd2-migration-done
if [ ! -e "$marker" ]; then
    newprofile="${XDG_DATA_HOME:-/config/xdg/data}/MegaBasterd/MegaBasterd 2"
    [ -d "$newprofile" ] || newprofile=/config/.local/share/MegaBasterd/MegaBasterd\ 2
    if [ ! -d "$newprofile" ]; then
        olddb=$(ls -d /config/MegaBasterd/.megabasterd*/megabasterd.db 2>/dev/null | sort -V | tail -1 || true)
        if [ -n "$olddb" ]; then
            outdir=/config/megabasterd2-import
            mkdir -p "$outdir"
            chmod 700 "$outdir"
            failed=0
            if sqlite3 "$olddb" "SELECT email || '#' || password FROM mega_accounts WHERE password IS NOT NULL AND password <> '';" > "$outdir/accounts.txt" 2>/tmp/mb2-export-err; then
                :
            else
                failed=1
                echo "WARNING: accounts export failed: $(cat /tmp/mb2-export-err)" >&2
            fi
            if sqlite3 "$olddb" "SELECT url FROM downloads WHERE url IS NOT NULL AND url <> '';" > "$outdir/links.txt" 2>/tmp/mb2-export-err; then
                :
            else
                failed=1
                echo "WARNING: links export failed: $(cat /tmp/mb2-export-err)" >&2
            fi
            if sqlite3 "$olddb" "SELECT key || '=' || value FROM settings;" > "$outdir/old-settings.txt" 2>/tmp/mb2-export-err; then
                :
            else
                failed=1
                echo "WARNING: settings export failed: $(cat /tmp/mb2-export-err)" >&2
            fi
            if [ -s "$outdir/accounts.txt" ]; then
                echo "Exported $(wc -l < "$outdir/accounts.txt") account(s) with plaintext passwords."
            else
                echo "NOTE: no accounts with a plaintext password were exported (all empty or AES-only via master password); re-add them manually in MB2." >&2
            fi
            cat > "$outdir/README.txt" <<'EOF'
Exported from the legacy Java MegaBasterd sqlite db (left untouched).
MegaBasterd2 cannot import that db directly. To migrate:
  1. accounts.txt  -> MegaDoctor -> Import accounts (pick the file; edit before confirming).
     Passwords containing '#' need manual fixing (separator is '#').
  2. links.txt     -> paste into "New download", or drop into a folder watched
                      via Settings -> Downloads -> "Watch a folder for TXT files"
  3. old-settings.txt -> reference only; MB2's settings schema differs, reconfigure in Settings.
Not exported: queued downloads, ELC accounts, uploads, proxy settings.
Delete this folder once the import is done.
EOF
            chmod 600 "$outdir"/*
            take-ownership --not-recursive "$outdir"
            if [ "$failed" -eq 0 ]; then
                touch "$marker"
                echo "Legacy MegaBasterd data exported to $outdir (accounts.txt, links.txt, old-settings.txt)"
            else
                # Do NOT spend the one-shot marker on a failed export: the next
                # start retries automatically (delete $marker to force a re-run).
                echo "WARNING: export had failures; $marker not set, will retry on next start" >&2
            fi
        fi
    fi
fi

# Take ownership of the output directory.
take-ownership --not-recursive /output
