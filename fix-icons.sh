#!/bin/bash
# Gives the windows of WinApps' programs their own icons with rustytsc: names each launcher's
# windows as rustytsc does (StartupWMClass). System launchers are left as they are: a copy in
# ~/.local/share/applications takes their place. Run it again after WinApps' setup.sh.
#
#   fix-icons.sh          for rustytsc
#   fix-icons.sh --undo   as WinApps had them, for FreeRDP
set -eu
case ${1:-} in '' | --undo) ;; *) echo "usage: fix-icons.sh [--undo]" >&2; exit 2 ;; esac
undo=${1:-}
data=${XDG_DATA_HOME:-$HOME/.local/share}
mine=$data/applications system=${SYSTEM_APPLICATIONS:-/usr/share/applications}
ours=io.github.hlalumiere.rustytsc-
# What this script notes in a launcher: in a copy of a system one, its checksum; in the user's
# own, the StartupWMClass it had.
copy_key=X-WinApps-Rustytsc-Copy class_key=X-WinApps-Rustytsc-Class
mkdir -p "$mine"

# value KEY FILE: what an app's info file sets it to (read, not run).
value() { sed -n "s/^$1=\"\(.*\)\".*/\1/p" "$2" | head -n 1; }

# key KEY FILE: a launcher's.
key() { sed -n "s/^$1=//p" "$2" | head -n 1; }

# body FILE: the checksum of a launcher without the lines this script writes.
body() { { grep -avE '^(StartupWMClass|X-WinApps-Rustytsc-[A-Za-z]*)=' "$1" || true; } | cksum | tr ' ' -; }

# write FROM TO CLASS NOTE: a launcher with that StartupWMClass and note, either may be empty.
write() {
    local tmp
    tmp=$(mktemp "$mine/.fix-icons.XXXXXX")
    CLASS=$3 NOTE=$4 awk '
        /^(StartupWMClass|X-WinApps-Rustytsc-[A-Za-z]*)=/ { next }
        { print }
        /^\[Desktop Entry\]/ {
            if (ENVIRON["CLASS"] != "") print "StartupWMClass=" ENVIRON["CLASS"]
            if (ENVIRON["NOTE"] != "") print ENVIRON["NOTE"]
        }' "$1" > "$tmp"
    chmod 644 "$tmp"
    mv "$tmp" "$2"
}

n=0
for f in "$mine"/*.desktop "$system"/*.desktop; do
    [ -f "$f" ] || continue
    app=$(sed -n 's/^Exec=\(.*\/\)\{0,1\}winapps \([^ ]*\).*/\2/p' "$f" | head -n 1)
    # The full desktop is no program.
    [ -n "$app" ] && [ "$app" != windows ] || continue
    to=$mine/${f##*/} original=$system/${f##*/} from=$f copy=
    if [ "$f" = "$to" ]; then
        # A copy made here, and not changed since: made anew from the system's, or not needed.
        # (Before there were notes, it was the same as the system's but for the class.)
        # With a class of the user's own, it is the user's.
        sum=$(body "$f") unchanged=
        case $(key StartupWMClass "$f") in
            "$ours"* | "$(key StartupWMClass "$original" 2> /dev/null)") unchanged=1 ;;
        esac
        [ -z "$(key "$class_key" "$f")" ] || unchanged=
        if [ -n "$unchanged" ] && {
            [ "$(key "$copy_key" "$f")" = "$sum" ] || { [ -f "$original" ] && [ "$(body "$original")" = "$sum" ]; }; }; then
            if [ -n "$undo" ] || [ ! -f "$original" ]; then
                rm -f "$f"
                echo "$app: copy removed"
                n=$((n + 1))
                continue
            fi
            from=$original copy=1
        fi
    else
        # The user's own goes before the system's, which is as WinApps had it.
        [ -z "$undo" ] && [ ! -e "$to" ] || continue
        copy=1
    fi

    info='' label=$app
    if [ "$app" = manual ]; then
        # A launcher of the user's own, for a program by its path: "winapps manual C:\...\x.exe".
        # WinApps takes the first argument only.
        program=$(sed -n 's/^Exec=.*winapps manual //p' "$from" | head -n 1 |
            sed -e 's/^"\([^"]*\)".*/\1/' -e t -e 's/ .*//' | grep -ai '\.exe$' || true)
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

    had=$(key StartupWMClass "$from")
    case $had in "$ours"*) had=$(key "$class_key" "$from") ;; esac
    if [ -n "$undo" ]; then
        [ -n "$had" ] || [ -z "$info" ] || had=$(value FULL_NAME "$info")
        write "$from" "$to" "$had" ''
        echo "$label: ${had:-no name}"
    else
        # As rustytsc: the program's file name in lower case, its first 64 letters and digits,
        # without .exe.
        name=$(printf '%s\n' "$program" | tr '[:upper:]' '[:lower:]' | sed 's/.*[\\/]//; s/\.exe$//' | tr -cd 'a-z0-9' | cut -c 1-64)
        [ -n "$name" ] || { echo "$label: skipped, no program in it"; continue; }
        if [ -n "$copy" ]; then note=$copy_key=$(body "$from"); else note=${had:+$class_key=$had}; fi
        write "$from" "$to" "$ours$name" "$note"
        echo "$label: $ours$name"
    fi
    n=$((n + 1))
done
echo "$n launchers done. Close the programs and open them again."
