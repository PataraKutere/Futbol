# 0.12.35 — Faz 8: HUD CPU maliyeti

0.12.34 (`6bc880e`) kaynak kodunda her `hud_text` çağrısında Inter
font ölçümleri yeniden çalıştırılıyordu; sınıra sığdırırken son ölçüm de
tekrarlanıyordu. Maç minimap'i aynı sabit pitch rect'ini her 22 futbolcu,
top ve seçili oyuncu işareti için yeniden oluşturuyordu. Bu pakette:

- `scripts/controls.gd`: gerçek font, metin, kalınlık, istenen piksel ve
  **tam** genişlik limiti ile anahtarlanan, HUD örneğine özgü en fazla 512
  ölçümlük önbellek. Metin ve ekran boyutu değişimleri eski konumu
  yanlışlıkla kullanmaz. Önceden çizilen font, boyut, merkezleme ve
  renk değişmez.
- Minimap: tek aynı iç dikdörtgen, bütün gerçek canlı pozisyon projeksiyonları
  için kullanılır; `radar_point` arayüzü korunur.
- 60 Hz fizik, Mobile Vulkan, mevcut MultiMesh/AI uzak hedef önbelleği,
  4/6/8 süre seçimi, kariyer verisi ve tüm temas/AI/kaleci katsayıları
  aynen tutulur. Yeni grid, animasyon LOD veya kalite düşürme eklenmedi.

## Ölçüm yöntemi ve sonuç

Gerçek `main.tscn` ve mevcut MSDF Inter font kaynakları ile Godot 4.8
headless `tests/hud_performance.gd`: sabit ve değişen gerçekçi HUD metinleri,
font boyu sığdırma, 25 canlı/clamp edilmiş radar noktası. Eski kaynak
algoritması ve yeni üretim yardımcı fonksiyonu eşleştirilir. Aynı 3 tekrarda
sıra dönüşümlü, font ısınmış; her optimize metin turu başlangıçta önbellek
boş. Kesin çıktı eşitliği test edilir, hızlı olma süresi CI geçme şartı değildir.

| İşlem | Her tur | Eski medyan | Yeni medyan | Azalma |
|---|---:|---:|---:|---:|
| Metin ölçme/sığdırma | 22,500 | 456.22 ms | 27.37 ms | 94.0% |
| Minimap nokta projeksiyonu | 25,000 | 10.99 ms | 5.13 ms | 53.3% |

6/6 doğrulama: metin boyu/ölçü, genişlik ve kalınlık anahtarı,
önbellek sınırı, gerçek oyuncu/top projeksiyonu, her ölçüm turunun toplamı
**birebir** aynıdır. Ham sonuç `docs/hud_performance_01235.json`.

Bu süre yalnız yardımcı fonksiyonların host/GDScript CPU mikroölçümüdür.
GPU çizim/ekran kare hızı ölçümü değildir. Sonraki POCO X6 Pro gerçek
4/6/8 dakikalık ikili maç protokolü `docs/device_match_probe.md` içinde.

## Oyun davranışı kontrolü

Aynı 101, 505 ve 8443555966804531989 tohumlarında mevcut 90 aktif saniye
MATCH_FLOW testleri taban ve yeni kaynakta 6/6 geçti; tüm rapor satırları
(kare/tick, skor, sahiplik, ilerleme, pas, şut, kurtarış, restart) birebir
aynı. Mevcut eşikler değiştirilmedi. Diğer doğrulamalar: broadcast HUD
46/46, cihaz ölçüm 26/26, mobil hazırlık 11/11, süre 30/30, HUD ergonomi,
HUD profilleri, canlı maç ve görsel kalite 0 hata. Fiziksel cihaz henüz
ölçülmedi.
