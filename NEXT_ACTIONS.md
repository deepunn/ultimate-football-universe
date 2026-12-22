# NEXT ACTIONS

1. **User:** provide GitHub repository + credentials (or authorize `gh` login) so the remote build pipeline can run
2. Verify GitHub Actions build produces an installable Godot APK
3. **User:** install the APK on the tablet (needs termux-setup-storage or wireless adb)
4. Build the Godot main menu / new career flow (port from Kotlin prototype)
5. Design system in Godot (UI theme resources)
6. Save system (SQLite or ResourceSaver)
7. World database generation (fictional football universe)
8. Match engine v0 (deterministic, 2D tactical view on a SubViewport)
9. Stylized 3D match presentation

## Blocked

- APK install verification on device: needs user action (shared storage not mounted in PRoot)
- Remote builds: needs GitHub access
