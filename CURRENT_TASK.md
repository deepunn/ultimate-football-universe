# CURRENT TASK

**Task:** User installs the first Godot APK (`~/ufu-godot-debug.apk` in Termux); then start the
Godot gameplay migration (main menu + new career + dashboard) and the Godot design system.

**Commands for the user (Termux, outside proot):**
```
termux-open ~/ufu-godot-debug.apk
```
If the installer does not open: `termux-setup-storage && cp ~/ufu-godot-debug.apk ~/storage/downloads/`
then open it from the Files app. Allow "install unknown apps" for Termux when asked.

**Then (agent):**
- Godot UI theme + main menu
- New career flow (manager name + club selection) ported from prototype
- Dashboard
- Save system
