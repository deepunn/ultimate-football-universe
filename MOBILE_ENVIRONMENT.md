# MOBILE ENVIRONMENT

Target device facts, as far as verified:

| Item | Value | Source |
|---|---|---|
| Model string | `25040RP0AG` | getprop ro.product.model |
| Android | 16 | getprop ro.build.version.release |
| ABI | arm64-v8a | getprop ro.product.cpu.abi |
| Cores | 8 | nproc |
| RAM | 3.7 GiB + 4 GiB swap | free -h |

## Implications for design

- Mid-range tablet class hardware: the game must target smooth 60 fps with a stylized look, not photorealistic rendering.
- Low free RAM: the database layer must stream/paginate, not load the whole world into memory.
- Management UI (Compose) is the primary experience and must be comfortable on a 16:10 tablet screen in both orientations.
- 3D match view is planned as a stylized renderer, phased in after the 2D match visualization works.

## To be verified later

- Exact screen resolution and refresh rate
- GPU model
- Android API level (ro.build.version.sdk)
- Thermal behavior under sustained load
