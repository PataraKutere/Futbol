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

## 0.12.24 sonrası durum
- 0.12.20: iskelet hareketinde velocity–stride, yön/depar frenlemesi ve vuruş teması iyileştirildi; aynı beş maçın saha istatistiği değişmedi.
- 0.12.21: 4/6/8 dakika, referansa göre yorgunluk ve 10 tam maç çizgi sebep izi tamamlandı. Bu ölçümde 95 geniş alan kontrolü, 54 pas kesilmesi, 14 gerçek sınır geçişi, 3 ofsayt bayrağı ve 1 doğal ofsayt çağrısı görüldü. Geniş alanda çizgiden önce kontrol her zaman hata değildir.
- 0.12.22: en yakın rakip sorgusu optimize edildi ve maç çıktıları aynı kaldı. Izgara ve iskelet LOD deneyleri ölçümlerinde daha fazla CPU harcadığı için alınmadı. 0.12.21 bulut headless referansı `headless_budget_01221.json`; gerçek Vulkan/telefon FPS ölçümü değildir.
- 0.12.23/24: kariyerde gerçek sahada pas, şut ve depar/denge çalışmaları; tamamlanan haftalık antrenmanlarda toplam en çok 30 XP, eski kayıtlar korunur. Fizik ve taktik referansı değişmedi.
- Üç yeni ayrı BALANCE adayı: genişlik/koşu ve kalıcı destek rolleri küçük kontrollü testlerden geçse de çok maçlı sonuçları geriletti. Kararlı ana oyuna birleştirilmedi. `wing_trace_01224_rejected.json` ve `support_roles_01225_rejected.json` karşılaştırmaları saklanır. Olay sayılarının hedef aralığına doğal yaklaştırılması henüz açık bir kalite hedefidir.
- Gerçek cihaz doğrulaması açık: iki POCO X6 Pro maçında akıcılık, kare süresi, ısınma ve dokunmatik hissi; 1.0 kabulünden önce yapılmalıdır. Uygulama içi ölçüm, donanım girişten ekrana gecikmenin veya termal sensör ölçümünün yerine geçmez.

## 0.12.26
- Cihaz ölçüm ekranı 25/25 ile 0.12.25'te yayınlandı; maç sonu gösterimi ve sahne yenileme kontrolü eklendi. İki gerçek POCO maçı bekleniyor.
- Dinamik pres/yorgunluk adayı, bazı toplamları iyileştirse de sabit 505 MATCH_FLOW eşiğini geçmedi. Ana dal dışı `fatigue-press-candidate-01226`; rapor `press_fatigue_01226_rejected.json`.
- Gerçek merkez şutunda ayağa temas öncesi sahiplik sorununa dar fizik düzeltmesi yapıldı. Sekmeler yalnızca gerçek 3D süpürülen ayak kesişiminden; 8/8 maç kapısı ve 18/18 fizik senaryosu başarılı. Beş maçta taç/korner değişmedi, ofsayt 0; faul 24→23 ve sahipsiz süre +1,91 puan. Bu bir temas düzeltmesi, nihai denge veya 1.0 kabulü değildir.
