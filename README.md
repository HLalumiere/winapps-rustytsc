# WinApps with rustytsc

Use [rustytsc](https://github.com/HLalumiere/rustytsc), a native Wayland RDP client, in place of
FreeRDP in an unmodified [WinApps](https://github.com/winapps-org/winapps). WinApps speaks
FreeRDP's options; the script `freerdp-rustytsc` translates them.

This is not part of either project.

## Needs

- Wayland. On X11, stay with FreeRDP.
- rustytsc 1.10.0 or later, as a package from its [releases](https://github.com/HLalumiere/rustytsc/releases). The script doesn't find the Flatpak.
- WinApps set up as its own guide says, with FreeRDP: Windows first, then `setup.sh`.

## Set up

1. Get the script:
   ```bash
   mkdir -p ~/.local/bin
   rm -f ~/.local/bin/freerdp-rustytsc
   curl -fL -o ~/.local/bin/freerdp-rustytsc https://raw.githubusercontent.com/Scarpy19/winapps-rustytsc/main/freerdp-rustytsc
   chmod +x ~/.local/bin/freerdp-rustytsc
   ```
2. Close the Windows programs, and change two lines of `~/.config/winapps/winapps.conf`:
   ```bash
   FREERDP_COMMAND="$HOME/.local/bin/freerdp-rustytsc"
   RDP_PASS=""
   ```
3. Open a program. rustytsc asks for the password, and can remember it.

To go back, put the two lines as they were.

## Icons

If the programs show rustytsc's icon in the dock, run this once, and again after WinApps' `setup.sh`:

```bash
curl -fL -o /tmp/fix-icons.sh https://raw.githubusercontent.com/Scarpy19/winapps-rustytsc/main/fix-icons.sh
bash /tmp/fix-icons.sh
```

It changes the launchers of your user only. `bash /tmp/fix-icons.sh --undo` puts WinApps' names back, for FreeRDP.

## Good to know

- An option in `RDP_FLAGS` that the script doesn't know stops the launch, and a notification names it.
- Programs share one Windows session, so opening Excel doesn't disconnect Word.
- Used with Office on GNOME, with WinApps' Docker backend. Not tested: Podman, libvirt, and running `setup.sh` with rustytsc.

Written with the help of Claude Code. MIT license.
