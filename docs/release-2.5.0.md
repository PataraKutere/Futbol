# EDO 2.5.0 sürüm adayı

2.4.0 temelinden tek pakette: UI ortak kart/buton/istek durumu, 20:9 güvenli alan,
Android userLandscape (Godot sensor landscape, cihazın otomatik dönüş ayarını izler), gerçek Wi-Fi RTT/sürüm, mevcut menajer puanı,
haftalık beceri odağı ve oyuncu arketipi. Çim biçme şeritleri artık
ayrı kutu yüzeylerinden değil aynı kesintisiz sahadan filtrelenir.
Futbol fizik süresi, çarpışma düzlemi, kamera ve kariyer kayıt şeması korunur.

Gerçek test komutları:
* tests/ui_revision_250.gd (60 Hz ve Vulkan lobi örneği)
* tests/pitch_seams_250.gd (structural ve gündüz/alacakaranlık/gece,
  1.0/0.75 3B çözünürlük, gerçek çizgi piksel örnekleri)
* tests/home_hud_220.gd ve tests/career_ui_220.gd (gerçek beş ekran)
* tools/check_android_orientation.py (imzalı APK içindeki launcher manifesti)

Fiziksel POCO X6 Pro FPS, sensör yönü ve termal ölçüm olmadan kesin 60/120 iddiası yapılmaz.

## Oynanış ve kariyer paketi
- Fiziksel zayıf ayak kontrolü, baskı tarafına göre yönlü ilk dokunuş ve çalım;
  gerçek temas ve tempo, LAN el hareketi dahil.
- Ağırlıklı ayak teması, vuruş destek ayağı, gerçek omuz teması animasyonu,
  kalecinin topa göre dengeli hazırlanması.
- Aktif koşu güzergâhına göre pas hedeflemesi; skora ve enerjiye göre 85+
  dakika taktik seçimi.
- 8 yeni oynanabilir mevki (CAM 10 numara, SS, LCM, RCM, LM, RM, LWB, RWB),
  toplam 17 rol; gerçek saha pozisyonu, rol gelişim görevi, seçim ve kiralık
  transfer değerlendirmesi.
- Canlı saha sorguları aynı fizik sonucunu koruyarak daha az CPU süresi kullanır.
  Yerel ölçüm telefondaki gerçek FPS artışı olarak verilmez.
- Yeni zorunlu testler: ground_control_250, motion_weighted_250,
  tactical_run_endgame_250, mobile_performance_250, extended_roles_250.
