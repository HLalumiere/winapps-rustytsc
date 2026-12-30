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
    info=
    for d in "$data" "${SYSTEM_WINAPPS:-/usr/local/share}"; do
        [ -f "$d/winapps/apps/$app/info" ] && { info=$d/winapps/apps/$app/info; break; }
    done
    [ -n "$info" ] || { echo "$app: skipped, WinApps doesn't know it"; continue; }
    if [ "${1:-}" = --undo ]; then
        class=$(value FULL_NAME "$info")
    else
        # As rustytsc: the program's file name in lower case, letters and digits, without .exe.
        name=$(value WIN_EXECUTABLE "$info" | tr '[:upper:]' '[:lower:]' | sed 's/.*[\\/]//; s/\.exe$//' | tr -cd 'a-z0-9')
        class=io.github.hlalumiere.rustytsc-$name
        [ -n "$name" ] || class=
    fi
    [ -n "$class" ] || { echo "$app: skipped, no program in $info"; continue; }
    tmp=$(mktemp "$mine/.fix-icons.XXXXXX")
    CLASS=$class awk '
        /^StartupWMClass=/ { next }
        { print }
        /^\[Desktop Entry\]/ { print "StartupWMClass=" ENVIRON["CLASS"] }' "$f" > "$tmp"
    chmod 644 "$tmp"
    mv "$tmp" "$to"
    echo "$app: $class"
    n=$((n + 1))
done
echo "$n launchers done. Close the programs and open them again."
