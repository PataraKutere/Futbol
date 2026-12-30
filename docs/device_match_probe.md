# POCO X6 Pro — iki maç cihaz ölçümü

This optional on-device diagnostic is a measurement aid, not a claim that a
cloud/headless run verified the phone.

1. In a real match, tap **Performans** in the upper-right corner as early
   as possible. Opt-in remains active during this app session, including the
   next match; tap the button again to stop it. Normal play is unchanged when
   the feature is off (no match histograms, draw-counter reads or touch clocks).
2. Play two consecutive matches at the same selected match length/graphics
   settings. At the end of the second, the central **CİHAZ TESTİ • MAÇ SONU**
   card retains both completed results and the real scores. Take a screenshot
   before opening another match. The app does not write measurement history
   to career saves; the last two results live only in RAM.
3. Tell us whether the phone felt normal, warm, or uncomfortably hot,
   and whether input felt delayed. Temperature is **not** measured by this
   feature; do not infer a thermal reading from FPS. Stop the test if the
   phone becomes uncomfortable to hold.

## What the numbers mean

* **Average FPS** = observed process-frame count divided by the exact
  accumulated monotonic wall seconds. Process-frame intervals are engine-side
  loop intervals, not a measurement of the physical display's scanout or
  GPU presentation. The existing instantaneous FPS overlay remains available.
* **p95/p99 (ms)** are nearest-rank process-frame durations, rounded upward
  to 0.5 ms in a fixed 2001-bin histogram. Values in the open upper bin show
  ≥1000 ms. The exact sum/max and >20 ms count still include long frames.
  **>20 ms** is the percentage of observed frames slower than 50 FPS.
* **Frames / seconds / start / coverage**: sample count and observed wall
  seconds, active-play simulation clock at opt-in and fraction of match
  simulation covered. Midmatch opt-in is partial; stoppages inside the
  match are included. App focus loss and explicit pause break the
  observation; background/pause gaps are not counted as fake stalls.
* **Touch event -> physics p95**: only a normal accepted touchscreen action
  is timestamped at app input dispatch (pass/tackle tap, shot/cross release).
  Its exact index/name is matched when the existing gameplay physics action
  loop dispatches it. No timestamps from keyboard, rejected touches, camera,
  analog drags, set-piece UI, canceled or discarded actions are counted.
  Abandoned tokens are listed separately. This is an app-side action queue
  measurement, **not** touchscreen hardware-to-photon delay, foot-contact
  timing, or animation/visual response.
* **Draw calls**: renderer total-draw-call counter sampled at most once per
  wall second while measurement is active; mean/max of positive reported
  samples. Unavailable/headless counters display —. This is not GPU duration.

Completed history is limited to two records; each frame/touch histogram is
2001 integer bins; pending touchscreen action tokens are capped at 64. No
unbounded per-frame arrays or new rendering assets are introduced.

## 0.12.35 — 4/6/8 dakika karşılaştırması

- İlk kontrol: 6 dakikalık iki maç. Sonra süre ölçeğinin performans
  etkisini ölçmek için aynı pozisyon, görüntü/atmosfer ve ekran yenileme
  hızıyla 4 dakikalık çift ve 8 dakikalık çift oyna (her çift toplam iki
  ölçüm kaydı). Süre tercihi ana ekrandan değiştirilir; mevcut kariyer
  maçı veya kayıt geriye dönük değiştirilmez.
- Her çiftte ilk maçın başında **PERFORMANS** açılsın; ikinci maçın sonunda
  iki kartı ekran görüntüsüne al. Maç bitmeden oyunu arka plana alma.
  Farklı aygıt ayarı/pil modu, şarj durumu veya telefon ısısı olduysa not et.
- Hedef 60 FPS'tir (16,67 ms kare bütçesi). Ortalama FPS ile beraber p95/p99,
  >20 ms kare yüzdesi, çizim sayısı ve ölçülen kapsama bak. İkinci maçta
  düşüş olup olmadığını karşılaştır. Bu ölçüm gerçek GPU present zamanı
  veya donanım dokunmatik gecikmesi değildir. Isınma yalnızca hissedilen
  durum olarak not edilir; rahatsız edici sıcaklıkta testi durdur.
- 0.12.35 HUD CPU optimizasyonu için gerçek Godot helper mikrotesti
  `tests/hud_performance.gd` ve yöntem `docs/hud_performance_01235.md`
  içindedir. Fizik 60 Hz, oyun katsayıları, iki maçlık ölçüm ve kariyer
  kayıtları değiştirilmemiştir. POCO X6 Pro FPS/çizim sonucu yalnız cihaz
  testinden sonra doğrulanabilir.
