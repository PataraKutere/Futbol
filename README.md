# FUTBOL — Sıfırdan Efsaneye
Android için çevrimdışı 3D futbolcu kariyer simülasyonu.
## 0.12.26 — Dar kapsamlı gerçek şut teması düzeltmesi
- Hızlı merkez şutlarında erken savunmacı kontrolünün yalnızca animasyonlu ayakla fiziksel temas öngörülürse en çok 75 ms ertelenmesi. Gerçek önceki→güncel 3D ayak kesişiminde momentumlu sekme; kesişim yoksa normal kontrol koşullarına dönülür. Kullanıcı, kaleci, pas, kenar blok sistemi ve kayıtlar değişmedi.
- Beş eşleştirilmiş maçta 9 bekleme, 8 gerçek ayak sekmesi; şut 54→56, pas %67,25→%68,36, kaleci oran vekili %59,38→%64,29; sahipsiz süre %28,36→%30,27. Taç 2→2, korner 4→4, faul 24→23, doğal ofsayt 0→0. Doğal olay hedefi hâlâ açık; sayaçlar değiştirilmedi. Ayrıntı `docs/central_shot_contact_01227.json`.
- 18/18 temas, 5 sabit + 3 rastgele MATCH_FLOW testleri geçti. Yorgun pres adayı zorunlu kapıda başarısız oldu ve ayrı dalda arşivlendi (`docs/press_fatigue_01226_rejected.json`); ana oyuna alınmadı.
- Cihaz ekranında maç bitince anlık FPS etiketi kaldırılır, iki maçlık RAM özeti kalır; 26/26 ölçüm testi. Gerçek POCO X6 Pro testinin yerine geçmez.
## 0.12.25 — İsteğe bağlı gerçek cihaz ölçümü
- Maç HUD'undaki Performans düğmesiyle ölçüm açılır; iki tamamlanan maç boyunca ortalama FPS, p95/p99 kare zamanı, 20 ms üzerinde kareler, örnek sayısı ve uygulamadaki gerçek dokunmatik aksiyon → fizik okuması süreleri izlenir. Sonuçlar RAM'de kalır, kariyer kayıtları değişmez.
- Bu ölçüm mobil GPU sunum zamanlaması, donanım girişten ekrana gecikme veya sıcaklık sensörü yerine geçmez. Gerçek POCO X6 Pro sonucunu kullanıcı cihazında alır; uygulama sıcaklık değeri uydurmaz. Ölçüm açık değilse veri biriktirmez.
- Motor ve denge referansı korunur. Kalıcı destek rolü adayının beş eşleştirilmiş tam maçta pas/kaleci ve çizgi olayları gerilediğinden ayrı dalda tutuldu (`docs/support_roles_01225_rejected.json`). 0.12.21 bulut headless referansı `docs/headless_budget_01221.json` telefon FPS ölçümü değildir.
## 0.12.24 — Üç oynanabilir antrenman modu
- Haftalık kariyer çalışmasında gerçek pas hedefi, gerçek top fiziği ile şut hedefleri, gerçek oyuncu hız/yön/duruş kontrollü depar ve denge parkuru. Her çalışma en çok 60 aktif saniye, daha erken tamamlanabilir.
- Tüm çalışmaların haftalık toplam XP tavanı 30; tamamlanmayan çalışma, zaman aşımı ve ödülsüz pratik tekrarları ek XP oluşturmaz. 0.12.23 kazanılmış hakları ve eski kariyer slotları korunur.
- 35/35 yeni çoklu antrenman testi, önceki 34/34 pas çalışması ve kariyer regresyonları. 10 maçlık gerçek sınır izi analizi `docs/boundary_trace10_01221.json`; kanat adayında toplam olay/kaleci dengesi iyileşmediği için ana oyun değiştirilmedi (`docs/wing_trace_01224_rejected.json`).
- Kayıt biçimi, maç fiziği/AI, mobil 60 FPS hedefi ve önceki imza korunur; fiziksel POCO X6 Pro henüz ölçülmedi.
## 0.12.23 — Kariyerde oynanabilir haftalık pas antrenmanı
- Kariyer menüsünden açılan ayrı fiziksel saha çalışmasında mevcut iskeletli oyuncu ve gerçek Football RigidBody3D ile altı yön/güç kontrollü pas hedefi. Ekranda isabet/deneme ve gerçek sonuç.
- Ödül yalnızca tamamlanan çalışmanın gerçek isabetine göre, haftada en fazla 30 XP; iptal/yarım veya aynı hafta tekrar ödül üretmez. Eski kayıt alanları ve kariyer slotu korunur.
- 34 uçtan uca kontrol, eski kariyer regresyonları ve maç motoru korunur. Fiziksel cihazda dokunmatik ve FPS henüz ölçülmedi.
## 0.12.22 — Motor: gerçek rakip mesafesi sorgu optimizasyonu
- En yakın rakibin kareli mesafeleri karşılaştırılıp yalnızca seçilen gerçek mesafe hesaplanır. 20m sınırı, güncel oyuncu pozisyonları ve sonuç birebir korunur; eski konum/karar cache'i yok.
- 22 gerçek oyuncuyla 30.000 sorgu ölçümünde 197,80 ms → 122,51 ms (bu yalnızca bulut GDScript sorgu mikrotestidir, telefon FPS artışı değildir); 5000 karşılaştırmada sıfır hata, 30.000 toplam sonuç birebir. Önceki 16×10 grid prototipi daha yavaş olduğu için oyuna eklenmedi. Uzak iskelet LOD adayı %27 daha az kemik yazsa bile bulut CPU mikrotestinde yaklaşık %14 daha yavaş kaldı; bu nedenle 60 Hz animasyon korunur.
- Aynı beş maçta tüm mevcut oyun ölçümleri aynı, 5 sabit maç testi geçti. `docs/engine_01222.json` ve `tests/clearance_performance.gd`.
- Derinlik/şut blok/ikili mücadele BALANCE adayı rastgele maç eşiklerinde başarısız olduğu için ana sürüme alınmadı; ayrı `balance-candidate-01222` dalında gerçek kaynak ve logları korunuyor.
## 0.12.21 — İsteğe bağlı maç süresi ve gerçek olay zinciri
- Ana menüde 4/6/8 gerçek dakika seçeneği. Varsayılan 4 dakika aynı; oyun saati 90 dakika gösterir. Devam eden kariyer maçı süreyi kilitler, eski kayıtlar dört dakika olarak açılır. Fizik/AI kararları değişmez.
- Gerçek oyun olaylarından üç saniyelik sınırlı çizgi yaklaşım gözlemi: kabul edilen pas/şut, gerçek kesilme, fiziksel blok/sekme, iç alana geri kontrol, ölçülmüş durma veya çözülmemiş olay. Taç/korner/aut sayaçları yalnızca gerçek sınır kurallarından gelir.
- `docs/match_duration_01221.json` 4/6/8 seçeneklerinde aynı üç tohumla yapılan dokuz tam maçı, `docs/boundary_trace.md` tanı verisi formatını açıklar. Uzun maç daha çok fırsat oluşturur; tek başına tüm futbol olaylarını gerçekçi sayılara getirdiği iddia edilmez.
- Fizik adımı 60 Hz, önceki animasyon/denge ve kariyer uyumu korunur. Fiziksel telefon FPS ölçümü değildir.
## 0.12.20 — Hız uyumlu iskelet animasyonu
- Fiziksel hızı ve adım uzunluğunu esas alan bağımsız görsel kadans, duruş/koşu fazı, gerçek ağırlıklı iskelette ayak desteği, yön değişimi ve 150 ms fren geçişi.
- Bağımsız üst gövde dengesi ve telafi edici uyluk rotasyonu; pas/şut/karşılama/kurtarış fiziksel olayının aynı karede gerçek kemik pozuna yansıması. Mevcut PlayerAnimBridge öncelikleri ve fiziksel oyun fazı aynen korunur.
- Yeni `tests/animation_locomotion.gd` gerçek iskelette tempo, adım hızı, dönme/frenleme, sonlu kemik dönüşümü, fiziksel vuruş ve temas anını kontrol eder. Fizik/AI ayarı ve kayıtlar değişmez; POCO X6 Pro'da görsel hissiyat ve FPS henüz ölçülmedi.
## 0.12.19 — Doğal taç ve korner BALANCE test sürümü
- Baskı altında gerçekten daha açık ve erişilebilir kanat pası seçimi, uygun derinliğe ulaşan açık orta koridoru, yakın bekten yatay destek ve güvenli kısa çıkış yoksa gerçek uzaklaştırma.
- Gerçek süpürülen temas geometrisinden glancing savunma bloğu, enerji kaybı ve fiziksel sekme; çizgi geçmeden duran top verilmez. Kalecinin yanal temasında fiziksel açı ve momentum korunur.
- Aynı 10 maç: taç 3→9, korner 0→6, ofsayt 0→1, kaleci oran vekili %68,33→%68,42. Pas isabeti %74,21→%68,56 ve sahipsiz süre %28,65→%29,46; bu nedenle nihai dengelenmiş sürüm değildir. Gerçek ham veriler `docs/boundary_01219.json`, eşleştirme aracı `tools/compare_boundary_quality.py`. Kontrollü senaryolar tam maç doğal istatistiklerine karıştırılmaz.
- 14 fizik senaryosu ve eski maç/regresyon eşikleri korunur, opt-in ilk dokunuş laboratuvarı değişmez. POCO X6 Pro fiziksel performansı doğrulanmadı.
## 0.12.18 — İlk dokunuş ve pası karşılama
- **Ana Menü → İlk Dokunuş Laboratuvarı** seçeneği bu deneysel profili kayıtsız test maçında açar; kariyer ve standart oynanışın 0.12.17 varsayılanı aynen korunur. Gerçek hava pası yörüngesinde sürüklenme ve alıcının ivme/momentumuna göre erişilebilir iniş noktası. Normal yerden pas alıcısı davranışı aynen korunur; top konumu yapay olarak taşınmaz.
- İlk temas yalnızca hızlı top ve yakın rakip baskısı birleştiğinde sınırlı gerçek fiziksel itkiyle karşılanır. Temiz temas, destek pozisyonları, mevcut kaleci ve kenar davranışı korunur. Beş deneysel maçın pas isabeti gerilediğinden ana oyuna uygulanmadı; `docs/first_touch_01218.json` bütün adayları ve gerçek ölçümleri içerir.
- `tests/first_touch.gd` gerçek temas, mesafe, rakip baskısı ve pas alıcısı koşusunu kontrol eder. `tools/compare_match_quality.py` sahipsiz sürenin bileşenlerini ayrı ölçer; eski sahipsiz tanımı ve maç regresyonu değiştirilmez.
- Uzun vadeli profesyonel plan: `docs/roadmap_to_1_0.md`. Mobil 60 FPS hedefi ve kayıt uyumluluğu değişmedi.
## 0.12.17 — Maç dengesi ve yayın/kariyer sunumu
- 0.12.16 sonrasında denge ve sunum, birbirinden ayrı commitlerde ele alınır. Çevrimdışı Godot Mobile Vulkan, ARM64, 60 FPS hedefi, kariyer ve eski APK test imzası korunur. Beş eşleşmiş maçın gerçek denge ölçümleri için `docs/balance_01217.json`.
- Kariyer mikro olayları, kritik son bölüm atmosferi, gerçek şut verisine bağlı kısa pozisyon kartı, düşük maliyetli forma değişimi ve seçilebilir kamera/hissiyat profilleri eklenir.
- Mobil hazırlık testi `tests/mobile_readiness.gd` gerçek ScreenTouch/ScreenDrag işleyicisine iki parmak gönderir; hareketin fizik adımıyla başlamasını, 22 futbolcuyu, iskelet ekleminin değişmesini ve giriş bırakma temizliğini kontrol eder. Performans menüsü gerçek cihaz FPS/p95 kare süresini gösterir. Headless fizik süresi ve software Vulkan görüntüsü fiziksel POCO X6 Pro FPS'si değildir.
## 0.12.16 — BALANCE (yalnızca maç dengesi)
- Kanat ve bekler daha geniş destek koşuları yapar. Açık kanat ortası gerçek top fiziğiyle, sıkışan savunmacı topu çizgiye doğru fiziksel vuruşla uzaklaştırır; çizgi geçilmeden taç/korner verilmez.
- Pas koridoru, topun seyahat süresine karşı savunmacının hızı/yönü ve alıcının varış süresiyle puanlanır. Baskı altında kısa güvenli seçeneğe ağırlık verilir. Topun hız/momentumu ve mevcut temas koşulları korunur; mıknatıslanma yoktur.
- Kaleci topu daha erken izler; gerçek temas mesafesi, köşe, hız, yükseklik ve el marjına bağlı tek denemeli kurtarış/kaçırma ve dışa çelme uygulanır. Kaçırma topun fiziksel yörüngesini değiştirmez.
- Arkadan orantısız çarpışma kontrolü göreli hız ve temas açısına bağlıdır; hareketli taşıyıcıyı karşılayan AI kontrollü topu bekler. AI koşu zamanlaması ve pas kararı ayrı, gerçek ofsayt anındaki 0.05 m koşulu aynıdır.
- Yeni denge katsayıları `scripts/match_balance.gd` ve `scripts/keeper_balance.gd` içinde; 0.12.14 top/şut/pas referans profili, kayıt biçimi ve mevcut test eşikleri değişmedi. Aynı beş 90 dakikalık maçın karşılaştırması `docs/balance_01216.json` içindedir. POCO X6 Pro fiziksel FPS doğrulaması değildir.
## 0.12.15 — Kutu içi yarış, görsel/ses katmanı ve sabit fizik profili
- Ön direk, penaltı noktası, arka direk ve yay gerisi: duran top nişanında hedef halkası değişir. Havadan vuruş gerçekten çıktıktan sonra ayrı hücum/savunma koşucuları kendi bölgelerine yönelir; yalnızca sıcak hedefte gerçek zıplama penceresi açılır. Baş/top temas koşulu değişmedi; otomatik gol yok. Aktif hava yarışının isteğe bağlı maç kaydı durum bilgisi eski kayıtlarla uyumludur.
- Saha çizgileri türev filtreli boya shader'ı, kale ağı dört filtreli yüzey, daha düşük kontrastlı sürekli çim ve Mobile FXAA. Fiziksel kale direkleri değişmedi. Yazılım Vulkan görüntüsü gerçek görsel kontroldür, telefon FPS ölçümü değildir.
- Kontrollü futbolcu ve en yakın iki takım/rakip futbolcu için en fazla üç ses kanalı; mesafe/hareket/zemin kontrolü. Düdük, direk ve gol sesleri diğer sesleri hafifçe kısar; duran oyunda tribün seviyesi yumuşakça azalır.
- Duran top giriş ve çıkışında basılı kalan parmaklar serbest bırakılana kadar kilitlenir. Ana ekranda %85–115 kalıcı tuş boyutu ayarı ve proje sürümünden otomatik sürüm etiketi. Yükleme gerçek kaynak ilerlemesi, lacivert/yeşil geçiş.
- 0.12.14 referans top, pas, şut ve kaleci katsayıları `scripts/match_tuning.gd` ve `tests/tuning_lock.gd` ile sabitlendi; yeni özellikler için katsayılar değiştirilmedi. Tuning ayrımı ayrı commit; gerçek denge değişikliği ayrı profil güncellemesi ister.
- Beş gerçek 90 dakika otomatik maçın ayrıntılı sınır/ofsayt/pas kanalı/kaleci ölçümü: `docs/match_diagnostics_01215.json`. Test botu bir futbolcuyu kontrol eder, 21 oyuncu AI. Tekrarlı kontrol: `FUTBOL_MATCH_SEED=1415 godot --headless --fixed-fps 60 --script res://tests/full_match_report.gd`; logları `tools/summarize_match_report.py` ile topla.
## 0.12.14 — Saha sesi, duran top, vektör HUD ve forma numarası
- Sekiz özgün, kısa çim ayak sesi; sadece kontrol edilen futbolcunun yerde katettiği mesafede, tek kanalda değişken örnek/perde/sesle çalar. Durma, havalanma, saha dışı ve duran top sırasında adım sesi durur. Tribün ambiyansı korunur, yorgun nefes aralığı değişken ve duruşta sessizdir.
- Takımının korner/frikik/ofsayt vuruşunda sahayı tek parmakla sürükleyip kamerayı ve hedef yönünü çevir; YERDEN, PLASE, GÜÇLÜ veya ORTA tipini seç. Top kesitinde alt/üst temas yükselişi, sağ/sol temas gerçek fiziksel falsoyu belirler. VUR'a basılı tut ve bırak. Nişan başlayınca açıkça vurmadan top otomatik kullanılmaz. Tek çizimlik noktalı yörünge önizlemesi aynı başlangıç hızı, yerçekimi, sürüklenme ve spin hesabını kullanır.
- Sağ aksiyonlar özgün 128×128 tek renk SVG ikonlu cam çerçeve; güç ve kavis barı, basılı durum, güvenli ekran alanı ve çoklu dokunmatik korunur. Forma numaraları 320×48 blok dokudan 2048×512 antialias vektör dokusuna geçer, ortak R8 mipmap atlas aynı iskeletli forma shader'ını kullanır.
- Önceki eşikler ve kariyer schema1/save_version3 korunur; duran top nişan verileri aktif maç kaydına isteğe bağlı eklenir. 1080p Vulkan yazılımsal ekran görüntüsü ayrı görsel kontrol, fiziksel POCO X6 Pro FPS/akustik doğrulaması değildir.
## 0.12.13 — Karar anları, hava topu ve yayın HUD
- Seçme ve profesyonel lig maçlarındaki gerçek performans, taktik hedefleri ve yorgunluk üzerinden yeni karar anları açar. Dinlenme seçmeleri erteler veya lig maçını oyuncusuz simüle eder; kişisel maç/XP yazmaz. Hafif sakatlıkla oynamak geçici fizik, hız ve dayanıklılık kaybı getirir. Schema 1 kayıt biçimi korunur; save_version 3 varsayılanlarıyla eski kariyerler açılır.
- Hava topunun inişi, gerçek top sürüklenmesi, yerçekimi ve falsoyla öngörülür. Sarı zemin halkası süre azaldıkça küçülür; duran top hedefi mavi gösterilir. Yakın hava topunda ŞUT/MÜDAHALE düğmesi KAFA olarak görünür. Zıplamanın fiziksel yayı ile topun başa temas mesafesi ve yüksekliği uyuşmadan vuruş gerçekleşmez.
- Yorgunluk depar ivmesini kademeli azaltır, çok hafif aralıklı nefes sesi ekler; AI enerjisini yakın pres ve hücum koşularına saklar. Boş ileri koridora pas ve şut kararı dengelenir.
- Gerçek ResourceLoader ilerlemesi, kart geçişleri, yayın skoru, kısa bildirimler, şut/orta güç yayı, basma tepkisi ve birbirinden ayrı analog deadzone/uzun kaydırma iptal yarıçapı. Safe area korunur; iptal edilen dokunuş vuruş yapmaz.
- Testler: mevcut smoke/live/career/visual/animation eşikleri, kariyer kararları, HUD, santra-pas zinciri, şut-kurtarış, kayma-faul, hava topu ve yorgunluk regresyonları. Android ARM64 Mobile Vulkan, önceki geliştirme imzası ve 60 FPS hedefi korunur; fiziksel POCO X6 Pro üzerinde FPS veya oynanabilirlik henüz doğrulanmadı.
## 0.12.12 — MATCH_FLOW ve animasyon köprüsü
Mesafeye göre pas hızı ve ilk kontrol, ileri koşu/alıcı takibi, açık dribling koridoru, AI taktikleri ve uzaktaki AI güncelleme aralığı; iskelet üzerinde ayrı pas/şut/karşılama/çalım/kayma animasyonları. Tek atlaslı reklam panoları, güvenli HUD ve performans göstergesi. Mevcut test eşikleri değiştirilmedi. Kariyer gelişimi ve eski kayıtlar korunur.
## 0.12.9
Üç kariyer yuvası, onaylı sıfırlama ve maçta geri tuşuyla duraklatma. Yedekken 1×, 2× ve 4× seçilebilir. Oyuna girince normal hıza dönülür. Duran toplarda yeni diziliş ve vuruş arkası kamera. Uzak planda daha küçük top ve kariyer ekranında başa dönüş.
## 0.12.8
Forma numarası artık ayrı Label3D yerine sırt yüzeyinde gölgelendiriciyle basılır. Yeni profilde top sektirmeden sonra beş hareketli pas ve beş şut hedefi gelir. Sarı işaretle zamanlama yap. Son pas puanı 42 + yuvarlanmış sektirme başarısı / 2 + isabet başına 4, şut 42 + isabet başına 4. Eski profiller yeniden sınanmaz.
## 0.12.7
Yeni profilde 10 top sektirme denemesi. Top inerken yeşil SEKTİR düğmesine dokun. Boy ve kilo hız ve fiziği, başarı sayısı teknik, pas ve şutu etkiler. Eski profiller sınava girmez. Her üç lig haftasında yeterli performansla ilgili beceri +1 alabilir. ŞUT çapraz yukarı aşırtma, alçalan topa zamanında şut vole. Ayrı aksiyon simgeleri, forma dokusu ve ışık ayarları.
## 0.12.6
ŞUT: joystick yönü, kale yönünde 25 derece içinde yüzde 30 yardım. Aşağı plase, yukarı güçlü, yana ayak dışı. Hücum kanadında ARA PAS yerine ORTA: dokun normal, aşağı sert, yukarı yüksek. Top sıkışması için çift taraflı yakınlık denetimi. Sound ile üretilen 32 saniyelik tribün ortamı, şut ve gol tepkileri çevrimdışı paketlenir.
## 0.12.5
Kaleci topun geleceği noktayı hesaplar ve son yaklaşmada el temasını fizik adımı boyunca sınar. Yönlü pas konisi, pası karşılama, beceriye bağlı ilk dokunuş, depar ve dönüş dengesi, ceza alanında kamera yakınlaşması. Maç puanında kilit pas, isabetli şut ve ofsayt, seçmelerde baraj göstergesi.
## 0.12.4
ŞUT düğmesine kısa dokunuş yerden, güç %40 ve üstünde havadan vurur. Yatay yön verilmezse kalecinin uzak köşesi seçilir. Top sendeyken LOB (klavyede L) havadan pas verir. Fizik yarıçapı 11 cm kalırken uzak çekimlerde topun görseli büyür. Sarı halka kaldırıldı. Yer direnci, ilk kontrol, şut tepkisi, çevrimdışı saha sesleri ve kamera güncellendi. Kariyer kayıtları değişmedi.
## 0.12.3
Koşu ritmine bağlı değişken top kontrol kuvveti ve ayak bileği hareketi, yakın mesafede açı kapatan kaleci, topun yüksekliğine göre kurtarış pozu ve hücumda takım arkadaşlarıyla mesafe koruma. Kariyer kayıt biçimi değişmedi.
## 0.12.2 — Pas hedefi ve top hızı
Yönlü pas ve ara pas seçilen futbolcuyu doğrudan top kontrol sistemine aktarır; hedef noktaya daha yakın başka futbolcu yüzünden alıcı değişmez. Pas hızı mesafeye ve pas becerisine göre hesaplanır, uzun paslar için hız üst sınırı 23 m/s, ara pas için 24 m/s. Alıcı takip süresi uzun mesafelerde artırıldı. Takım yapay zekâsı aynı hız hesabını kullanır. Eski kayıtlar ve CC0 iskeletli model korunur. Telefon üzerinde oynanabilirlik ve FPS henüz doğrulanmadı.
## 0.12.1 — İskeletli futbolcu ve hareket
Önceki parçalı oval/elbise gövdeleri kaldırıldı. [MakeHuman](https://github.com/makehumancommunity/makehuman) CC0 insan base mesh, yetişkin erkek morph ve ağırlık verilerinden türetilen 14 kemikli ağırlıklı gerçek 3B model; 4.779 vertex, 9.546 üçgen, 5 forma/ten/ayakkabı materyal yüzeyi. Kaynak SHA ve lisans `assets/athlete-source.json`; dönüştürme `tools/build_athlete.py`. Tüm 22 futbolcu, hakem ve karakter önizlemesi aynı mesh'i paylaşır, kendi iskeletleri hareket eder. Hızla uyumlu karşı adımlı koşu, diz/ayak IK, kalça salınımı, kol-dirsek döngüsü, dönüş eğimi, şut hazırlığı/teması/takip ve kayma gerçek kemiklere uygulanır. Pas alma, şut ve top temas mesafesi korundu; uzaktan ayak değmeden vuruş engellenir. Bunlar özgün prosedürel kemik animasyonlarıdır, motion-capture klipleri değildir. Nihai grafik veya fiziksel telefon oynanabilirlik onayı değildir.
## 0.12.0 — Oynanabilirlik düzeltmesi
Kariyer özellikleri durduruldu ve saha içi motoru önceliklendirildi. Top sürme ivmesi, topa yetişme, ilk dokunuş, pasın gerçek hedef alıcısı ve AI alıcı koşuları düzeltildi. Pas/şut kısa süreli tamponlanır; sprint sırasında top oyuncunun önünden vuruş yapabileceği mesafede tutulur. Yapay zekâ hücumda saha genişliğini ve destek hatlarını korur, hedef oyuncu pası takip eder, ceza alanına yaklaşınca şut dener. Top ekranda değilse yön işareti, yakınsa ince görünürlük halkası, 90 dakikaya ölçeklenen saat ve daha geniş takip kamerası vardır. Yeni kariyer özelliği yok. 90 saniyelik sabit-adımlı gerçek maç akışı, top kontrolü, pas tamamlama ve hücum ilerlemesi için CI kabul testi eklendi. Fiziksel Android performansı ve kullanıcı oynanabilirlik onayı bekleniyor; nihai 12. aşama olarak kabul edilmedi.
## 0.11.0
Kulüp kupası ve milli kupa gerçek 11'e 11 maç motoruyla çeyrek final, yarı final ve final olarak oynanır. Kulüp kupası 2, 6, 10. lig haftaları; milli kupa 4, 8, 12. haftalarda açılır. Milli davet için en az 64 GEN, 65 güven, 6,7 sezon formu ve geçerli milliyet gerekir. Milli takım seçildiğinde formalar ve rakip ülke değişir. Kupa maçları lig fikstürünü ilerletmez; milli maç, gol ve asistler ayrı kaydedilir. Berabere biten eleme maçlarında penaltılar açıkça deterministik simüle edilir (elle penaltı serisi henüz yok). Gerçek kazanılan lig/kupa şampiyonlukları ve 7,8+ sezon ortalamasıyla en az 10 maç performans ödülü kariyerde saklanır.
## 0.10.0
Sezon bitiminde transfer dönemi açılır. Form, genel puan, güven ve performans yeni kulüp tekliflerini belirler. Mevcut sözleşmeye devam edebilir veya yenileyebilir, yeni kulüp teklifini kabul/reddedebilir ve bir defa %10 maaş karşı teklifi yapabilirsin. Transfer mevcut kayıt, özellikler, kariyer toplamları ve geçmişi korur; yeni kulüpte güven başlangıcı ve fikstür değişir. Her dört lig haftasında oyun içi maaş, 14. haftada yarım aylık ücret ve başarılı galibiyette maç primi ödenir. İmza primi yalnız kabul edilen transferde bir kez eklenir. Tüm tutarlar tamamen oyun içidir; gerçek ödeme, reklam veya satın alma yok. Eski kayıtlar bakiye ve transfer alanları için varsayılanlarla açılır.
## 0.9.0
İlk profesyonel sözleşme sekiz kurgusal kulüpten oluşan 14 haftalık çift devreli ligi açar. Her takım her rakiple ev ve deplasmanda karşılaşır. Oynanan maçın sonucu doğrudan puan tablosuna yazılır; aynı haftanın diğer üç maçı deterministik simüle edilir. Rezerv maçları kıdemli lig haftasını ilerletmez, terk edilen maçın sonucu yazılmaz. Sıralama puan, gol farkı ve atılan gole göre belirlenir. Rakip formaları ve maç başlığında rakip kodu değişir. Sezon sonunda aynı kulüpte yeni sezon başlatabilir, önceki sezon sırasını görebilirsin. Transfer/sözleşme pazarlığı 10. aşama kapsamındadır. Eski kariyerler mevcut istatistiklerini koruyarak ilk lig sezonunu açar.
## 0.8.0
Kariyer maçlarında gerçek saha içi olayları, oynanan süre ve performans puanı XP kazandırır. Maça yeterince katılmadıysan veya maçı terk edersen XP yok. Seviye arttığında iki gelişim puanı kazanırsın; kariyer ekranındaki yedi özellikten birine harcayabilirsin. 75 ve 85 üzerindeki artışlar daha pahalıdır, azami özellik 99. Eğitim bonusları kariyer maçında hız, şut, pas, top sürme, savunma, dayanıklılık ve fiziği gerçekten etkiler; temel futbolcu profilini değiştirmez. Eski schema 1 kariyer kayıtları varsayılan ilerleme alanlarıyla açılır; sözleşme, istatistikler ve güven korunur. 9. aşama lig/puan durumu/fikstür henüz başlamadı.
## 0.7.1
Top rakipteyken PAS düğmesi basılı BASKI, ARA PAS düğmesi KAY, ŞUT düğmesi (kaleci hariç) MÜDAHALE olur; takım topu kazandığında hücum düğmeleri geri gelir. Baskı topu otomatik çalmaz, joystick oyuncunun kontrolündedir. Ayakta müdahale ve kayma için topa erişim, yön, dayanıklılık, toparlanma ve faul kontrolü vardır. Klavye: V basılı baskı, F ayakta müdahale, X kayma. Yönlü pas, ikinci savunmacının pas koridoru kapatması, fiziksel top teması, yeni tribün sıraları, koltuklar, saha çizgileri ve kale yan/üst ağı, daha doğal forma yüzey normalleri ve çim varyasyonu. Eski kariyer ve futbolcu kayıt biçimi değiştirilmedi. İnsan modelleri hâlâ özgün prosedürel rig; lisanslı iskeletli insan modeli ve gerçek telefon FPS doğrulaması sonraki aşamada.
## 0.7.0
Üç kurgusal akademi; her seçme iki oynanabilir 11’e 11 maçtan oluşur. İki maçta gerçekten topa dahil olmak ve kulübün ortalama puan eşiğini karşılamak gerekir. Başarısız seçme yeniden denenebilir. Başarı ilk bir sezonluk profesyonel sözleşmeyi açar (oyun içi maaş). Teknik direktör güveni 0–100: 65+ ilk 11, 30–64 yedek, 0–29 rezerv. Yedekte gerçek 11’e 11 devam eder; yaklaşık 58. veya 66. maç dakikasında oyuncu değişikliği yapılır. Rezerv maçları güven kazandırır, profesyonel istatistiklere eklenmez. Maç performansı gerçek gol, asist, pas, şut, kazanım, kayıp, kurtarış ve faul olayları ile mevkiye göre puanlanır. Tek kariyer yuvası user://career_v1.json; 0.6.0 profili korunur. Maçtan ayrılmada sonuç kaydedilmez, profesyonel güven 3 azalır. Tamamlanmamış maçın ortasından devam, maaş ödemesi ve sezon fikstürü bu sürüm kapsamında değildir.
## 0.6.0
Futbolcu oluşturma açılış ekranı: ad, soyad, 11 milliyet seçeneği (Diğer dahil), 16–19 yaş, boy, kilo, baskın ayak, 9 mevki, forma numarası, 3 yüz, 4 saç, 4 ten ve 3 saç rengi; 7 adet düzenlenebilir 35–75 başlangıç özelliği. Önizleme maçta kullanılan aynı eklemli modeli gösterir. Profil user://footballer_v1.json dosyasına atomik geçici dosya kullanılarak kaydedilir; Futbolcum butonuyla düzenlenir. Mevki ilk 11 konumuna, boy/kilo modele ve çarpışmaya, hız/dayanıklılık/fizik harekete, pas/şut vuruşa, top sürme/savunma sahipliğe etki eder. Kaleci için ŞUT düğmesi yakın şut kurtarışı da yapar. Kariyer ve lig sistemleri henüz yok.
## 0.5.0
Sağ üstten veya C ile Takip, Yayın ve Omuz arasında geçiş. Radar 22 oyuncuyu ve topu gösterir. Omuz kamerası hücum yönüne sabittir. Saha MultiMesh grupları ve uzak model ayrıntı sınırları kullanılır. 20:9 hedefi, 60 FPS cihaz ölçümü bekleniyor.
## 0.4.0
105 × 68 m, 11’e 11, 4-3-3 ve 4-4-2. İki devre. Ofsayt pas anında işaretlenir ve top kontrolünde çalınır. Arkadan hızlı temas faul sayılır. Duran toplarda kullanıcı PAS veya ŞUT seçebilir, süre bitince otomatik kullanılır. Taç ve kaleci hareketleri basitleştirilmiştir.
## 0.3.0
5’e 5 taktikler, kanat koşuları, pas koridoru ve kaleci müdahalesi. Takım arkadaşında top varken İSTE veya ARA PAS kullan. Riskli istekler reddedilebilir. Derleme 0.2.0 sertifikasını karşılaştırır.
## 0.2.0
Eklemli prosedürel futbolcular: ortak gövde/forma meshleri, iki eklemli diz/ayak hareketi, dirsekler, numaralar ve farklı cilt/saç görünümleri. Top 0.11 m yarıçap, 0.43 kg; yuvarlanma direnci, hava direnci, falso, kontrollü sahiplik ve fiziksel vuruş. PAS hedefi rakip hattı/koşu yönünü, ARA PAS hareketli hedefi dikkate alır. ŞUT basılı tut ve bırak; güç göstergesi ve yönlendirme. Oyuncu takip kamerası yakınlaştırıldı. Hâlâ küçük saha test prototipi, profesyonel rig/mocap ve 11'e 11 yok.
### Test imzası
0.1.0 her derlemede yeni debug anahtarı üretiyordu; 0.2.0 ilk kez kurulurken eski sürümün kaldırılması gerekebilir. Yeni test anahtarı Actions cache ile yeniden kullanılır (önbellek kalıcı garanti değildir). v0.2.0 yayınlandıktan sonra cache kaybolursa iş akışı yeni anahtar üretmek yerine durur. Sahip tarafından korunan aynı keystore için FUTBOL_TEST_KEYSTORE_B64 repository secret seçeneği var. Cache yalnızca geliştirme anahtarı içindir; public depo cache erişimleri nedeniyle üretim imzası olarak kullanılmamalıdır. Yayın kimliği için ayrı gizli anahtar gerekir.
## 0.1.0
Godot 4.8 Mobile Vulkan; ARM64, yatay dinamik ekran. 40 × 62 m küçük saha, 5'e 5 prototip, tek futbolcu kontrolü, geçici prosedürel insan modeli ve hareket animasyonu, rigid body top, pas/ara pas/şut, temel AI ve kaleciler, 4 dakikalık skor takibi. Saha dışına çıktığında basitleştirilmiş yeniden başlatma; henüz gerçek futbol kuralları yok.
Android: joystick, PAS, ARA PAS, ŞUT, DEPAR. Masaüstü: WASD/oklar, E, Q, Space, Shift; R yeniden başlatma.
Test: `godot --headless --editor --import --quit` ardından `godot --headless --script res://tests/smoke.gd`.
APK: GitHub Actions ile debug imzalı test paketi (üretim imzası değil). 60 FPS gerçek cihazda doğrulanmalıdır.
## 12 aşama
1. Futbol motoru (prototip)
2. Top fiziği ve doğal animasyonlar
3. Takım yapay zekâsı
4. 11'e 11 ve futbol kuralları
5. Mobil optimizasyon
6. Futbolcu oluşturma
7. Kariyer başlangıcı
8. Gelişim/maç puanı
9. Lig ve sezon
10. Transfer ve sözleşmeler
11. Milli takım/kupalar/ödüller
12. Nihai kalite
