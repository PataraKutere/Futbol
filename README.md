# FUTBOL — Sıfırdan Efsaneye
Android için çevrimdışı 3D futbolcu kariyer simülasyonu.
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
