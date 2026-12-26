# PC Handoff (OpenCode)

Bu dosya, projeyi PC’de klonlayıp devam etmek için bırakılan güncel durum özetidir.

## Kaldığım yer (güncel durum)

- **Repo:** `https://github.com/deepunn/ultimate-football-universe.git`
- **Branch:** `main`
- **Son pushlanan commit:** `88ad6bc` (`Polish match HUD layout for narrow screens`)
- **Bir önceki büyük commit:** `a8d9133` (`v1.2.5: live match touchline, real-time 90-min 2.5D, DB expansion`)
- **Local çalışma ağacı notu:** bu handoff öncesi temizdi; sadece şu 3 untracked dosya bilerek commitlenmedi: `godot/tests/_debug_red.gd`, `godot/tests/_debug_stats.gd`, `opencode.jsonc`.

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

## Bu batch’te yapılanlar (yeşil)

Son doğrulanan testler (headless):
- **Core:** 967 passed, 0 failed
- **UI:** 216 passed, 0 failed

Yapılanlar:
- Canlı maç müdahaleleri gerçek simülasyona bağlandı: `Career/App` üzerinden `replay_first_half / apply_live_changes / start_second_half / replay_second_half / finalize_match`. İlk/ikinci yarı RNG snapshot ile yeniden simüle ediliyor; maç günü sadece full-time finalization’da commitleniyor.
- 2.5D maç (`godot/scripts/ui/match_2d.gd`): gerçek 90 dk 1x saat (`5400s`), 0.5x/1x/2x/4x + pause/resume/skip, `event_applied`/`refresh_result`, 6 kamera (broadcast/full/tactical/ball/free/important), wheel/pinch zoom, key-event/goal overlay’leri, Taso tarzı prosedürel oyuncu görünümleri + aksiyon animasyonları.
- Maç UI (`godot/scripts/ui/match_screen.gd`): sağ üst skorboard + yanında `CHANGE TACTICS` / `SHOUT AT PLAYERS`, altta kendi ilk 11 şeridi, oyuncuya tıklayınca aksiyon sheet’i (seslen/değiştir), taktik modalı, devre arası paneli, maç sonu paneli.
- Gerçek DB rebuild: **124 ülke / 166 lig / 2517 kulüp / 62915 oyuncu** (57889 gerçek + 5026 doldurma). Pipeline: `tools/build_realdata.py`, `tools/realdata_lib.py`, `tools/resolve_leagues.py`; `tools/leagues_extended.json` yenilendi.
- Flag/portrait attribution güncellendi (`docs/commons_photo_attribution.tsv`, `godot/assets/flags/`, portreler). Dokümanlar güncel.

## Sonraki yapılacaklar (öncelik sırasıyla)

1. **CI/Android doğrulaması (PC’de ilk iş):** GitHub Actions “Android Build” workflow’unun `88ad6bc` (ve bu handoff commit’i sonrası yeni commit) için yeşil olduğunu kontrol et; APK indirip gerçek cihazda açılış/yeni kariyer/maç akışı smoke test yap. (Bu ortamda cihaz yoktu, local export PRoot’ta sorunlu.)
2. **Stoppage time / uzatma:** şu an motor sabit 45:00 devre (2700 tick) çalışıyor; 45+/90+ uzatma dakikaları simüle edilmiyor. Bunu engine + timeline + UI saatine dikkatli şekilde ekle (testleri kırmadan).
3. **Maç UX polish (cihazda bakarak):** dar ekranda scoreboard/XI okunabilirliği, kamera/zoom hissi, olay metinleri, TR lokalizasyon kalan yerler (devre arası bazı metinler/ratings panel başlıkları vb.), touch target kontrolü.
4. **Gerçek veri genişletme (uydurmadan):** hedef 158 ülke / 298 lig / 4393 kulüp; mevcut 124/166/2517. Sadece gerçekten oynanabilir/verify edilebilir lig-kadro yapısı ekle; her eklemede count assertion + test güncelle.
5. **Lisanslı görseller:** daha fazla Commons CC BY/CC BY-SA portre/kaynak, her biri `docs/commons_photo_attribution.tsv`’ye kayıtlı; AI yüzlerle gerçek foto karıştırma yok.
6. **Performans:** özellikle `generate_real`/save/load büyüyen DB ile yavaş (local ölçüm `PERFORMANCE_REPORT.md`’de). Cihazda FPS/ısınma/bellek ölç.

## Dikkat edilecekler

- Testleri geçsin diye zayıflatma; büyük yeşil güncellemelerde commit at.
- `opencode.jsonc` ve `_debug_*.gd` gibi local debug dosyalarını commit’e karıştırma.
- Save uyumluluğunu bozma.
- “Tamamlandı” demeden önce ilgili testi gerçekten çalıştır.
- Secret/token dosyalarını asla commit’leme (`/root/.config/ufu/github_token`, `/root/.config/ufu/git-credentials`).
