# FUTBOL — Sıfırdan Efsaneye
Android için çevrimdışı 3D futbolcu kariyer simülasyonu.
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
