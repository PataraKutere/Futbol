# FUTBOL — Sıfırdan Efsaneye
Android için çevrimdışı 3D futbolcu kariyer simülasyonu.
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
