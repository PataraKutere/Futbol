# FUTBOL: 0.12.18 → 1.0 kalite planı
Temel: 0.12.17, `98bbf764ccf37493942741bd8cc41e3fb517f7c7`. Android ARM64, Godot 4.8 Mobile Vulkan, çevrimdışı ve ücretsiz; 60 FPS hedefi, kayıt uyumluluğu ve önceki test imzası korunur.

| Aşama | Uygulama | Kabul ölçümü |
|---|---|---|
| 0.12.18 | İlk dokunuş: geliş yönü, alıcı yaklaşması, gerçek temas ve güvenli destek pası | Aynı 5 tam maç, geçerli fizik teması, basit/temaslı karşılama senaryoları, mevcut MATCH_FLOW eşikleri |
| 0.12.19 | ÖNCELİK: doğal taç ve korner; kanat çizgi koşuları, gerçek savunma uzaklaştırması/sekme, destek üçgeni, markaj ve ofsayt | 10 tam maçta gerçek olaylar ve kurallara uygun kontrollü fizik senaryosu; zorla olay yok |
| 0.13 | Animasyon: ilk dokunuş, sprint-duruş-yön değiştirme, pas/şut ve müdahale geçişleri | İskelet hareketi, ayak-temas görüntüsü/mesafe tutarlılığı, oyun hissi; fiziksel telefon doğrulaması ayrı |
| 0.14 | Haftalık kariyer: sahada oynanabilir hedefli antrenman, teknik direktör geri bildirimi ve gelişim | Performansın kayıt/gelişime doğru ve yalnızca bir kez yansıması; eski kariyer ve slot testleri |
| 0.15–0.16 | Yayın görünümü: saha/stadyum/oyuncu materyal ve animasyon kalitesi, kamera, HUD | Aynı kamerada gerçek Vulkan görüntüleri, draw call ve primitive bütçesi, okunurluk |
| 1.0 adayı | Regresyon ve cihaz | 10 eşleşmiş tam maç; imzalı ARM64, fiziksel POCO X6 Pro'da uzun maç FPS/p95/ısınma ve kontrol testi |

## Sürüm disiplini
- BALANCE commitleri yeni özelliklerden ayrı tutulur; referans ball/shot/pass tuning değiştirilmez, değişiklik gerekirse gerekçe ve testler açıkça sürümlenir.
- Sahipsiz top ölçümü pasın normal seyir süresini de içerir; başarı uğruna bu süreyi sahiplikmiş gibi yeniden sınıflandırma. `tools/compare_match_quality.py` bu ayrımı raporda görünür kılar.
- Oyuncu ve AI pas isabeti, toplam pas hacmi, doğal olaylar, şut ve kurtarış, alıcı mesafesi/pozisyon kapanışı birlikte ölçülür. Bir istatistik iyileşirken diğerini bozmak başarı değildir.
- Topu ayağa çekme, mesafeyi yok sayan sahiplik, yapay gol veya zorlanan duran top yok. Gerçek temas, savunma baskısı ve momentum.
- Mobil donanım testini yazılımsal Vulkan/headless sonuç diye bildirme. Cihaz bağlı değilse bunu açıkça belirt.

## 30.12 ek mimari ve animasyon öncelikleri
- 0.12.19: açık pas koridoru, güvenli geri/yan destek, gerçek çizgi koşusu ve savunmacının koşula bağlı uzaklaştırması. Doğal taç/korner ve ofsayt ölçümü.
- 0.12.20: mevcut iskeletli futbolcuların velocity–stride ilişkisi, yön değiştirme/frenleme (120–180 ms hedefi), alt/üst gövde ayrımı, fiziksel vuruş anı ve takip hareketi. Gerçek klip olmadığı durumda AnimationTree varmış gibi gösterilmez; mevcut PlayerAnimBridge/iskelet üzerinden doğrulanır.
- 0.12.21: sabit 60 Hz fizik korunarak uzak AI karar LOD'u, CPU sorgu maliyetleri, animasyon görünürlük/mesafe LOD'u; taktik ve animasyon profilleri ayrı sürümlenir. Spatial grid ancak 22 oyunculu sorgu ölçümünde gerçekten daha hızlıysa kullanılır. MultiMesh çim/tribün/reklam için mevcut batching korunur ve sadece ölçülmüş çizim maliyeti varsa eklenir.
- Fatigue/press ve ofsayt savunma hattı zamanlaması ayrı BALANCE ölçümüne alınır; otomatik olay veya yapay top hareketi üretilmez.

## 0.12.21+ kullanıcı önceliği: olay zinciri ve maç temposu
- 4/6/8 gerçek dakikalık isteğe bağlı maç süresi; varsayılan 4 dakika, gösterilen 90 oyun dakikası, eski kayıt uyumu korunur. Olayları hem maç başına hem gerçek aktif dakika başına raporla.
- Önce çizgi yaklaşma/ihlali teşhisi: son üç gerçek saniyedeki kabul edilen pas/şut, gerçek kesilme, oyunun içeri dönmesi, ölçülmüş durma ve sınır geçişini kayda al. Gözlenmeyen sebebi kesinmiş gibi yazma.
- Sonraki BALANCE: forvet/kanadın savunma arkası koşusu ve ofsayt anı, ceza yayı ve ceza sahası gerçek şut/blok/sekme döngüsü, omuz/kayma temasında gerçek göreli hız ve gecikme. 90 oyun dakikası için kullanıcı hedef referansı: 18–22 şut, yaklaşık 8 korner, 20 taç, 2–3 ofsayt, 12–18 faul. Bunlar zorlanacak sayaç eşikleri değil, maç süresi ve gerçek davranışla değerlendirilecek uzun vadeli karşılaştırma bantlarıdır.
- Genel taktik/karar ve savunma hattı geliştirmelerini önce ölçülebilir, sonra ayrı commitlerde uygula. Denge kötüleşirse test adayını ana oyuna taşımadan düzelt.
