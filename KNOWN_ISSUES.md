# KNOWN ISSUES

| # | Issue | Impact | Workaround |
|---|---|---|---|
| 1 | Low free RAM (~875 MiB) with heavy swap | Gradle/compiler may be slow or OOM | Limit Gradle/Kotlin daemon memory; use swap |
| 2 | No Java yet | Cannot build | Install JDK via apt (in progress) |
| 3 | Google's prebuilt aapt2 is x86_64 | AGP cannot use it on arm64 | Use arm64 aapt2 + `android.aapt2FromMavenOverride` |
| 4 | No Unity | 3D pipeline must be in-house | Phased 2D -> stylized 3D visualization |
