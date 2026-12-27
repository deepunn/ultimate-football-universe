# PC Handoff (OpenCode)

Bu dosya, projeyi PC’de klonlayıp devam etmek için bırakılan güncel durum özetidir.

## Kaldığım yer (güncel durum)

- **Repo:** `https://github.com/deepunn/ultimate-football-universe.git`
- **Branch:** `main`
- **Son pushlanan baseline (HEAD):** `18028b2` (`Test and document stoppage-time support`)
- **Önceki ilgili commit:** `a27dd76` (`Add deterministic stoppage time to match simulation`)
- **Local çalışma ağacı:** **temiz değil** — local uncommitted stoppage/polish work var; agent work in progress. `CURRENT_TASK.md` ve çok sayıda `godot/` dosyası değişik, ayrıca untracked: `godot/tests/_debug_red.gd`, `godot/tests/_debug_stats.gd`, `opencode.jsonc` (bunları commit’e karıştırma).
- **Son doğrulanan testler (2026-12-26, latest local değişikliklerden önce/civarında):** core **1041 passed, 0 failed**; UI **217 passed, 0 failed**. Bu docs-only pass içinde test tekrar çalıştırılmadı.

## PC’de klonlayıp devam etmek için

```bash
git clone https://github.com/deepunn/ultimate-football-universe.git
cd ultimate-football-universe/godot
# Godot 4.8 kurulu olmalı
```

Editörde açmak için: Godot 4.8 ile `godot/project.godot`.

Çalıştırma/test (headless):

```bash
cd godot
export GODOT_SILENCE_ROOT_WARNING=1
timeout 1800 godot --headless --path . --script res://tests/run_tests.gd
timeout 900  godot --headless --path . --script res://tests/test_ui.gd
```

## Son doğrulanan yeşil durum (lokal)

Son doğrulanan testler (headless, 2026-12-26, latest local değişikliklerden önce/civarında):
- **Core:** 1041 passed, 0 failed
- **UI:** 217 passed, 0 failed

Not: bu docs güncellemesi sırasında test tekrar koşulmadı; çalışma ağacında uncommitted stoppage/polish değişiklikleri var.

## Bu kapsamda yapılanlar (baseline + local context)

- Baseline `18028b2` / `a27dd76`: deterministik uzatma (stoppage) simülasyonu eklendi (her devre sonrası added minutes, 45+/90+ göstergesi, ekstra tick simülasyonu, timeline/display-minute mapping, devre arası/ikinci yarı akış düzeltmeleri). Testler/docs güncel.
- Local (uncommitted, agent work in progress): stoppage + 2.5D match-flow bugfix/polish değişiklikleri çalışma ağacında mevcut; commitlenmedi.
- Önceki baseline özellikleri hâlâ geçerli: canlı maç müdahaleleri gerçek simülasyona bağlı (`replay_first_half / apply_live_changes / start_second_half / replay_second_half / finalize_match`), 2.5D gerçek 90 dk 1x saat, touchline UI, HT/FT panelleri.
- Gerçek DB: **124 ülke / 166 lig / 2517 kulüp / 62915 oyuncu** (57889 gerçek + 5026 doldurma). Pipeline: `tools/build_realdata.py`, `tools/realdata_lib.py`, `tools/resolve_leagues.py`.

## Sonraki yapılacaklar (öncelik sırasıyla)

1. **Local değişiklikleri netleştir:** uncommitted stoppage/polish + debug dosyalarını gözden geçir; `_debug_*.gd` ve `opencode.jsonc` commit’e karışmasın. Yeşil batch halinde commit/push (kullanıcı isteğiyle).
2. **CI/Android doğrulaması:** push sonrası GitHub Actions “Android Build” workflow’unun yeşil olduğunu kontrol et; APK indirip gerçek cihazda açılış/yeni kariyer/maç akışı smoke test yap. (Bu ortamda cihaz yoktu, local export PRoot’ta sorunlu.)
3. **Kupa uzatma/penaltı:** temel 45+/90+ stoppage mevcut. Kalan: knockout maçlarda uzatma/penaltı atışları (positional flow) ve edge-case maç akışı testleri.
4. **Maç UX polish (cihazda bakarak):** dar ekranda scoreboard/XI okunabilirliği, kamera/zoom hissi, olay metinleri, TR lokalizasyon kalan yerler, touch target kontrolü.
5. **Gerçek veri genişletme (uydurmadan):** hedef 158 ülke / 298 lig / 4393 kulüp; mevcut 124/166/2517. Sadece gerçekten oynanabilir/verify edilebilir lig-kadro yapısı ekle; her eklemede count assertion + test güncelle.
6. **Lisanslı görseller:** daha fazla Commons CC BY/CC BY-SA portre/kaynak, her biri `docs/commons_photo_attribution.tsv`’ye kayıtlı; AI yüzlerle gerçek foto karıştırma yok.
7. **Performans:** özellikle `generate_real`/save/load büyüyen DB ile yavaş (local ölçüm `PERFORMANCE_REPORT.md`’de). Cihazda FPS/ısınma/bellek ölç.

## Dikkat edilecekler

- Testleri geçsin diye zayıflatma; büyük yeşil güncellemelerde commit at.
- `opencode.jsonc` ve `_debug_*.gd` gibi local debug dosyalarını commit’e karıştırma.
- Save uyumluluğunu bozma.
- “Tamamlandı” demeden önce ilgili testi gerçekten çalıştır.
- Secret/token dosyalarını asla commit’leme (`/root/.config/ufu/github_token`, `/root/.config/ufu/git-credentials`).
