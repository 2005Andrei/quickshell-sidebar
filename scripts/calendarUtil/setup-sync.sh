#!/usr/bin/env bash
# Interactive setup for syncing iCloud / Google calendars into the sidebar.
#
# vdirsyncer copies remote calendars into ~/.local/share/khal/calendars/, which is
# where both khal and the sidebar's calendar tab read from. Events you add in the
# sidebar to a synced calendar get pushed back on the next sync.
#
# Run it yourself (it asks for credentials):  ~/.config/quickshell/scripts/calendarUtil/setup-sync.sh
set -euo pipefail

VDIR_CONF="$HOME/.config/vdirsyncer/config"
KHAL_CONF="$HOME/.config/khal/config"
CAL_ROOT="$HOME/.local/share/khal/calendars"
SECRET_DIR="$HOME/.config/vdirsyncer/secrets"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
ask() { local a; read -r -p "$1 [y/N] " a; [[ "$a" =~ ^[Yy] ]]; }

if ! command -v vdirsyncer >/dev/null; then
    bold "vdirsyncer isn't installed. Install it first:"
    echo "    sudo pacman -S vdirsyncer"
    exit 1
fi

# Store a secret and print the vdirsyncer `.fetch` expression that reads it back.
# Prefers pass, then the Secret Service (gnome-keyring/KeePassXC), then a 600 file.
store_secret() {
    local key="$1" value="$2"
    if command -v pass >/dev/null && [ -d "$HOME/.password-store" ]; then
        printf '%s\n' "$value" | pass insert -m -f "vdirsyncer/$key" >/dev/null
        echo "[\"command\", \"pass\", \"show\", \"vdirsyncer/$key\"]"
    elif command -v secret-tool >/dev/null && busctl --user status org.freedesktop.secrets >/dev/null 2>&1; then
        printf '%s' "$value" | secret-tool store --label="vdirsyncer $key" vdirsyncer "$key"
        echo "[\"command\", \"secret-tool\", \"lookup\", \"vdirsyncer\", \"$key\"]"
    else
        mkdir -p "$SECRET_DIR" && chmod 700 "$SECRET_DIR"
        (umask 077 && printf '%s' "$value" > "$SECRET_DIR/$key")
        echo "[\"command\", \"cat\", \"$SECRET_DIR/$key\"]"
    fi
}

if [ -f "$VDIR_CONF" ]; then
    bold "$VDIR_CONF already exists."
    ask "Back it up and write a new one?" || exit 0
    cp "$VDIR_CONF" "$VDIR_CONF.bak.$(date +%s)"
fi

config="[general]
status_path = \"~/.local/share/vdirsyncer/status/\"
"
khal_entries=()

# ------------------------------------------------------------------ iCloud
if ask "Sync iCloud calendars?"; then
    echo
    echo "iCloud needs an app-specific password (your normal password won't work):"
    echo "  account.apple.com -> Sign-In and Security -> App-Specific Passwords -> +"
    echo
    read -r -p "Apple ID email: " apple_id
    read -r -s -p "App-specific password (xxxx-xxxx-xxxx-xxxx): " apple_pw; echo
    fetch=$(store_secret icloud "$apple_pw")
    config+="
# iCloud: every calendar on the account, two-way
[pair icloud]
a = \"icloud_local\"
b = \"icloud_remote\"
collections = [\"from b\"]
metadata = [\"color\", \"displayname\"]
conflict_resolution = \"b wins\"

[storage icloud_local]
type = \"filesystem\"
path = \"$CAL_ROOT/icloud/\"
fileext = \".ics\"

[storage icloud_remote]
type = \"caldav\"
url = \"https://caldav.icloud.com/\"
username = \"$apple_id\"
password.fetch = $fetch
item_types = [\"VEVENT\"]
"
    khal_entries+=("[[icloud]]
path = $CAL_ROOT/icloud/*
type = discover")
fi

# ------------------------------------------------------------------ Google
if ask "Sync a Google calendar (read-only, via its secret iCal address)?"; then
    echo
    echo "Google Calendar (web) -> Settings -> your calendar -> Integrate calendar ->"
    echo "  'Secret address in iCal format'. (Two-way Google sync needs an OAuth client;"
    echo "  see vdirsyncer.config.example in this folder.)"
    echo
    read -r -s -p "Secret iCal address: " gurl; echo
    fetch=$(store_secret google_ical "$gurl")
    config+="
# Google: one calendar, read-only
[pair google]
a = \"google_local\"
b = \"google_remote\"
collections = null
conflict_resolution = \"b wins\"
partial_sync = \"revert\"

[storage google_local]
type = \"filesystem\"
path = \"$CAL_ROOT/google/\"
fileext = \".ics\"

[storage google_remote]
type = \"http\"
url.fetch = $fetch
"
    khal_entries+=("[[google]]
path = $CAL_ROOT/google
type = calendar
readonly = True")
fi

if [ ${#khal_entries[@]} -eq 0 ]; then
    echo "Nothing selected."
    exit 0
fi

mkdir -p "$(dirname "$VDIR_CONF")"
printf '%s' "$config" > "$VDIR_CONF"
bold "Wrote $VDIR_CONF"

# add the calendars to khal's config (the sidebar reads the same file)
if [ -f "$KHAL_CONF" ]; then
    cp "$KHAL_CONF" "$KHAL_CONF.bak.$(date +%s)"
    for entry in "${khal_entries[@]}"; do
        name=$(head -1 <<<"$entry")
        if grep -qF "$name" "$KHAL_CONF"; then
            echo "khal already has $name, leaving it"
            continue
        fi
        python3 - "$KHAL_CONF" "$entry" <<'PY'
import sys, re
path, entry = sys.argv[1], sys.argv[2]
text = open(path).read()
# insert at the end of the [calendars] section
m = re.search(r"^\[calendars\]\s*$", text, re.M)
if not m:
    text = "[calendars]\n" + entry + "\n\n" + text
else:
    nxt = re.search(r"^\[[^\[].*\]\s*$", text[m.end():], re.M)
    pos = m.end() + nxt.start() if nxt else len(text)
    text = text[:pos].rstrip("\n") + "\n\n" + entry + "\n\n" + text[pos:]
open(path, "w").write(text)
PY
        echo "Added $name to $KHAL_CONF"
    done
fi

bold "Discovering calendars..."
yes | vdirsyncer discover
vdirsyncer metasync || true
bold "First sync (can take a moment)..."
vdirsyncer sync

if ask "Sync automatically every 15 minutes (systemd user timer)?"; then
    systemctl --user enable --now vdirsyncer.timer
fi

bold "Done. The sidebar picks up new events within ~2 minutes, or press the sync button in the calendar header."
echo "To make new events go to iCloud by default, set default_calendar in $KHAL_CONF to one of:"
ls -1 "$CAL_ROOT/icloud" 2>/dev/null | while read -r d; do
    [ -f "$CAL_ROOT/icloud/$d/displayname" ] && echo "  $(cat "$CAL_ROOT/icloud/$d/displayname")"
done
