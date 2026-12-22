# TEST STATUS

## 2026-12-22

| Test | Command | Result |
|---|---|---|
| GDScript smoke (SceneTree script runs) | `godot --headless --path . --script res://smoke.gd` | PASS (`SMOKE_OK`) |
| Main scene load + instantiate | `godot --headless --path godot --script res://tests/test_main_scene.gd` | PASS (`SCENE_OK: Main children=5`) |
| Godot APK build (CI) | GitHub Actions run 51114341990 | PASS (artifact 27 MB, arm64-v8a, debug-signed, `com.ufu.universe`) |
| Godot APK install/launch on device | - | PENDING (user action) |

Note: the Kotlin prototype has no automated tests yet (legacy).
Instrumented/UI tests require the APK on the device.
