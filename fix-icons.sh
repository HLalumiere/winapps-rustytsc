#!/bin/bash
# Gives the windows of WinApps' programs their own icons with rustytsc: names each launcher's
# windows as rustytsc does. Each launcher is changed where it is, with sudo for the system's: the
# StartupWMClass it had stays above the new one, as a comment. No launcher is added or removed.
# Run it again after WinApps' setup.sh, which writes them anew.
#
#   fix-icons.sh          for rustytsc
#   fix-icons.sh --undo   as they were, for FreeRDP
set -euo pipefail
case ${1:-} in '' | --undo) ;; *) echo "usage: fix-icons.sh [--undo]" >&2; exit 2 ;; esac
undo=${1:-}
data=${XDG_DATA_HOME:-$HOME/.local/share}
system=${SYSTEM_APPLICATIONS:-/usr/share/applications}
ours=io.github.hlalumiere.rustytsc-
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

# save FILE: puts the new text in it, which keeps its owner and permissions.
save() {
    if [ -w "$1" ]; then cat "$tmp" > "$1"; else sudo cp --no-preserve=all -- "$tmp" "$1"; fi
}

n=0
for f in "$data"/applications/*.desktop "$system"/*.desktop; do
    [ -f "$f" ] && [ -r "$f" ] || continue
    app=$(sed -n 's/^Exec=\(.*\/\)\{0,1\}winapps \([^ ]*\).*/\2/p' "$f" | sed -n 1p)
    # The full desktop is no program.
    [ -n "$app" ] && [ "$app" != windows ] || continue

    if [ -n "$undo" ]; then
        OURS=$ours LC_ALL=C awk '
            index($0, "StartupWMClass=" ENVIRON["OURS"]) == 1 {
                if (held) print substr(before, 2)
                held = 0
                next
            }
            held { print before; held = 0 }
            /^#StartupWMClass=/ { before = $0; held = 1; next }
            { print }
            END { if (held) print before }' "$f" > "$tmp"
    else
        if [ "$app" = manual ]; then
            # One made by hand, for a program by its path: "winapps manual C:\...\x.exe".
            # WinApps takes the first argument only.
            program=$(sed -n 's/^Exec=.*winapps manual //p' "$f" | sed -n 1p |
                sed -e 's/^"\([^"]*\)".*/\1/' -e t -e 's/ .*//' | grep -ai '\.exe$' || true)
            # Without one it opens links, and has no windows of its own.
            [ -n "$program" ] || continue
        else
            info=
            for d in "$data" "${SYSTEM_WINAPPS:-/usr/local/share}"; do
                [ -f "$d/winapps/apps/$app/info" ] && { info=$d/winapps/apps/$app/info; break; }
            done
            [ -n "$info" ] || { echo "$f: skipped, WinApps doesn't know $app"; continue; }
            # Read, not run.
            program=$(sed -n 's/^WIN_EXECUTABLE="\(.*\)".*/\1/p' "$info" | sed -n 1p)
        fi
        # As rustytsc: the program's file name in lower case, its first 64 letters and digits,
        # without .exe.
        name=$(printf '%s\n' "$program" | tr '[:upper:]' '[:lower:]' | sed 's/.*[\\/]//; s/\.exe$//' | tr -cd 'a-z0-9' | cut -c 1-64)
        [ -n "$name" ] || { echo "$f: skipped, no program in it"; continue; }

        has=0
        grep -aq '^StartupWMClass=' "$f" && has=1
        OURS=$ours NEW=StartupWMClass=$ours$name HAS=$has LC_ALL=C awk '
            /^StartupWMClass=/ && !done {
                if (index($0, "StartupWMClass=" ENVIRON["OURS"]) != 1) print "#" $0
                print ENVIRON["NEW"]
                done = 1
                next
            }
            { print }
            /^\[Desktop Entry\]/ && ENVIRON["HAS"] == 0 && !done { print ENVIRON["NEW"]; done = 1 }' "$f" > "$tmp"
    fi
    # awk ends the last line, whether it was or not.
    [ -z "$(tail -c 1 "$f")" ] || truncate -s -1 "$tmp"
    if cmp -s "$tmp" "$f"; then
        echo "$f: nothing to change"
    else
        save "$f"
        echo "$f: changed"
        n=$((n + 1))
    fi
done
echo "$n launchers changed. Close the programs and open them again."
