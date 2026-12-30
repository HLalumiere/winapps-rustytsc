#!/bin/bash
# Gives the windows of WinApps' programs their own icons with rustytsc: names each launcher's
# windows as rustytsc does (StartupWMClass). System launchers are left as they are: a copy in
# ~/.local/share/applications takes their place. Run it again after WinApps' setup.sh.
#
#   fix-icons.sh          for rustytsc
#   fix-icons.sh --undo   as WinApps had them, for FreeRDP
set -eu
case ${1:-} in '' | --undo) ;; *) echo "usage: fix-icons.sh [--undo]" >&2; exit 2 ;; esac
data=${XDG_DATA_HOME:-$HOME/.local/share}
mine=$data/applications system=${SYSTEM_APPLICATIONS:-/usr/share/applications}
mkdir -p "$mine"

# value KEY FILE: what an app's info file sets it to (read, not run).
value() { sed -n "s/^$1=\"\(.*\)\".*/\1/p" "$2" | head -n 1; }

n=0
for f in "$mine"/*.desktop "$system"/*.desktop; do
    [ -f "$f" ] || continue
    app=$(sed -n 's/^Exec=\(.*\/\)\{0,1\}winapps \([^ ]*\).*/\2/p' "$f" | head -n 1)
    # The full desktop is no program.
    [ -n "$app" ] && [ "$app" != windows ] || continue
    to=$mine/${f##*/}
    # The user's own goes before the system's.
    [ "$f" = "$to" ] || [ ! -e "$to" ] || continue
    info= label=$app
    if [ "$app" = manual ]; then
        # A launcher of the user's own, for a program by its path: "winapps manual C:\...\x.exe".
        program=$(sed -n 's/^Exec=.*winapps manual //p' "$f" | head -n 1 | grep -io '^.*\.exe' || true)
        # Without one it opens links, and has no windows of its own.
        [ -n "$program" ] || continue
        label=${f##*/}
    else
        for d in "$data" "${SYSTEM_WINAPPS:-/usr/local/share}"; do
            [ -f "$d/winapps/apps/$app/info" ] && { info=$d/winapps/apps/$app/info; break; }
        done
        [ -n "$info" ] || { echo "$app: skipped, WinApps doesn't know it"; continue; }
        program=$(value WIN_EXECUTABLE "$info")
    fi
    if [ "${1:-}" != --undo ]; then
        # As rustytsc: the program's file name in lower case, letters and digits, without .exe.
        name=$(printf '%s\n' "$program" | tr '[:upper:]' '[:lower:]' | sed 's/.*[\/]//; s/\.exe$//' | tr -cd 'a-z0-9')
        class=io.github.hlalumiere.rustytsc-$name
        [ -n "$name" ] || class=
    elif [ -n "$info" ]; then
        class=$(value FULL_NAME "$info")
    else
        # WinApps gives these no name. One of the user's own isn't ours to take away.
        grep -q '^StartupWMClass=io\.github\.hlalumiere\.rustytsc-' "$f" || continue
        class=none
    fi
    [ -n "$class" ] || { echo "$label: skipped, no program in it"; continue; }
    tmp=$(mktemp "$mine/.fix-icons.XXXXXX")
    CLASS=$class awk '
        /^StartupWMClass=/ { next }
        { print }
        /^\[Desktop Entry\]/ && ENVIRON["CLASS"] != "none" { print "StartupWMClass=" ENVIRON["CLASS"] }' "$f" > "$tmp"
    chmod 644 "$tmp"
    mv "$tmp" "$to"
    echo "$label: $class"
    n=$((n + 1))
done
echo "$n launchers done. Close the programs and open them again."
