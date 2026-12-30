# FUTBOL — güncel toplu geliştirme planı (30.12.2026)

Kullanıcı önceliği: doğal maç istatistikleri ilk sırada; başlanmış HUD/atmosfer paketi tamamlanır. Animasyonlar daha sonra mevcut iskelet, PlayerAnimBridge, gerçek fizik teması ve 60 Hz oyun mantığı korunarak toplu hazırlanır. İlerleme yüzdesi sadece kabul testleri tamamlanan 9 paket üzerinden hesaplanır. 0.12.26 ve önceki tamamlanan sistemler bu yeni planın dışında korunur.

| Öncelik | Paket | Başlıca kabul ölçütleri |
|---|---|---|
| 1 | Doğal maç istatistikleri ve kurallar | 10 eşleşmiş maçta 90 oyun dakikası, gerçek aktif süre ve tüm olaylar; hedef şut 18–22, taç ~20, korner ~8, faul 12–18, ofsayt 2–3, sarı kart 2–5 referans; kırmızı ve penaltı nadir. Sahte sayaç, yapay olay üretme yok. Mevcut desteklenmeyen kuralı sıfır gözlem diye raporlama. Kartlar gerçek ihlal ile bağlı, ikinci sarı/kırmızı gerçek oyun etkisi gerektirir. |
| 2 | Referans yayın HUD | Ortak cam tema, gerçek oyuncu/maç verileri, emojinin kaldırılması, ORTA, gerçek giriş ve safe area; 20:9 ve 16:9. |
| 3 | Gündüz / gün batımı / gece | Gerçek sky, fog ve ışık; çim/kit/top kontrastı, aynı kameradan gerçek Vulkan kareleri, draw-call kontrolü. |
| 4 | Oyuncu hareketi ve iletişim | body_feint, step_over, chop_cut, elastico/roll; chest_trap, thigh_control, instep_cushion, one_touch_redirect; pivot_plant, mini_shuffle; point_run, call_short, hand_wave_off; hands_on_knees, stumble_recover, shoulder_brace. Gerçek bağlama göre ve üst/alt gövde maskesi; kontrol kaybolmaz. |
| 5 | Vuruş ve duran top | inside_curl, laces_power, outside_trivela, chip_lob (teknik olarak, ORTA HUD dışında), volley_scissor; header_jump_fwd, header_dive, header_glance; runup_step, plant_foot_slide, wall_crouch. Vuruş/temas olayı tek kaynak, hazırlık ve takip gerçek iskelette. |
| 6 | Savunma ve ikili mücadele | standing_tackle_l/r, poke_intercept, block_spread_low/high; slide_entry → slide_scrape → slide_getup, gerçek çim izi; aerial_jostle, landing_absorb; crab_shuffle, offside_arm_raise. Yalnızca gerçek temas / düdük / kural olaylarına bağla. |
| 7 | Kaleci | set_stance_bounce, sidestep_track, backpedal_tip; dive_low_near/far, dive_mid_punch, high_one_hand_tip, smother_1v1; ground_collect_hug, rebound_scramble; drop_kick_volley, throw_out_overarm, roll_short_build. Gerçek fiziksel el/ayak olayı; mevcut kaleci dengesi rastgele değiştirilmez. |
| 8 | Sevinç ve maç sonu | knee_slide, corner_flag_sprint, arms_wide_roar, calm_point_badge, yalnız uygun profil/çeviklikte backflip/acro_skip; teammate_pile_trigger, scorer_sub_wave; head_in_hands, turf_punch, keeper_kick_post nadir, applaud_fans. Gol/kaçan pozisyon/maç sonucu gerçek bağlamı; iptal edilirken kontrol donmaz. |
| 9 | Bütünleşik sürdürülebilir final | 10 maç regresyonu, görsel/performans, mevcut kayıtların gerçek göç testi, imzalı ARM64, iki fiziksel POCO X6 Pro maçı (FPS/p95, ısınma, dokunmatik ve saha hissi). 1.0 kabulü ancak doğrulanırsa. |

## Uygulama disiplini
- AnimationTree/AnimationPlayer gerekiyorsa kritik kısa klipler ayrı; hızlı küçük jestler üst gövde additive/mask ve geçiş ağırlığı. Var olmayan sistemin kullanıldığını iddia etme. Gerçek iskelet/kemik pozları ve animasyon-fizik temas zamanı test edilir.
- Blend süreleri ve kesilebilir pencereler; her oyuncu 60 Hz fizik ve mevcut velocity–stride ilişkisi, fail durumunda güvenli fallback.
- Her bağımsız paket kaynak + önceki tüm testler + gerçek yeni regresyon + commit + test APK. Yeni özellik ile BALANCE ayrı commit; fizik katsayıları kontrolsüz değiştirilmez. Doğal istatistikler için sebep logu ve gerçek fizik/AI, zorunlu sayı eşiği değil.
- Mobil Vulkan, Android ARM64, ücretsiz çevrimdışı, kariyer kayıtları; gerçek telefon FPS/ısı yalnız telefon ölçümü ile doğrulanır.

## 30.12 ikinci aşama sonucu
- 10 altı dakikalık maçta 18,2 şut ve %70 pas; taç 1,1, korner 1,0, faul 4,7, ofsayt 0. 68 tam çizgi geçişi sayıldı. Yalnızca %1,95 aktif süre x>30m. 7 ofsayt bayrağı gerçek topa müdahalesiz şutlarda, kurala uygun çağrı yok. 335 temas episodu gözlemi mevcut eşikleri düşürmeyi desteklemiyor.
- Çizgiyi tamamen geçmiş topun son temasına oyuncu/AI müdahalesi engellendi. 28/28 gerçek fizik senaryosu, 8/8 MATCH_FLOW ve 5/5 tam maç; olay toplamlarını yapay artırmaz.
- Kenar koridoru adayı gerçek x>30 süreyi %46 artırdı, ancak pas ve olay dengesi geriledi ve zorunlu sabit303 başarısız. Ayrı tutuldu; doğal olay frekansı açık. Kart adayı ayrı tutulması talimatı aynen geçerli.
