# ENVIRONMENT REPORT

Verified on 2026-12-22 by direct inspection (read-only commands).

## Host

| Item | Verified value |
|---|---|
| Platform | Android tablet (model string `25040RP0AG`) |
| Android version | 16 |
| CPU ABI | arm64-v8a (aarch64), 8 cores |
| RAM | 3.7 GiB total, ~875 MiB available at probe time |
| Swap | 4.0 GiB (1.5 GiB in use at probe time) |
| Storage | 107 GB total, 70 GB available |
| Shell environment | PRoot-Distro running Debian GNU/Linux 13 (trixie), kernel 6.17.0-PRoot-Distro |
| Working directory | /root/projeler/ilk-proje (was empty at start) |

## Available tooling (verified)

- `git` - /usr/bin/git
- `apt` / `apt-get` - Debian package manager
- `curl` - /usr/bin/curl
- `python3` - Termux package (visible through PRoot)
- `node` - Termux package (visible through PRoot)
- `unzip` - Termux package
- Network - reachable (HTTP 200 from deb.debian.org)

## Missing tooling (verified)

- Java / JDK - not installed
- Gradle - not installed
- Android SDK / build-tools - not installed

## Constraints

- No Unity Editor is available and it cannot run in this environment.
- 875 MiB free RAM means compilers and Gradle must be configured for low memory and rely on swap.
- PRoot is a user-space container: no kernel feature access beyond what Android allows.
