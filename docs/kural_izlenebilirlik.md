# Kural İzlenebilirlik Tablosu

Her iş kuralının (İK) veritabanında hangi mekanizmayla sağlandığını, hangi nesnenin bunu yaptığını ve hangi testle sınandığını gösterir. Kuralların metni `docs/is_kurallari.md` dosyasındadır.

> **Durum (K3):** PK, UNIQUE, FK ve CHECK adları `V1__sema.sql` ve `V2__kisitlar.sql` ile, `trg_`, `fn_` ve `sp_` adları `V5__fonksiyon_tetikleyici.sql` ile kesinleşti. Bir ad değişirse bu tablo da aynı commit'te güncellenir. 28 kuralın hepsi `tests/kural_testleri.sql` ile sınanır: K2 bölümünde 17 kural için 60, K3 bölümünde 11 kural için 46 test (toplam 106). Çok adımlı işin tek transaction olması `tests/islem_testi.sql` ile (TX-01 – TX-03) sınanır.

## Adlandırma ve hata kodu kuralları

| Nesne | Ön ek | Örnek |
|---|---|---|
| Birincil anahtar | `pk_` | `pk_siparis` |
| Yabancı anahtar | `fk_<tablo>_<hedef>` | `fk_urun_restoran` |
| Benzersizlik | `uq_<tablo>_<sütunlar>` | `uq_urun_restoran_ad` |
| CHECK | `ck_<tablo>_<konu>` | `ck_siparis_zaman` |
| Tetikleyici | `trg_<tablo>_<zaman>_<konu>` | `trg_kalem_secenek_bi_en_cok` |
| Saklı yordam | `sp_<iş>` | `sp_siparis_onayla` |
| Fonksiyon | `fn_<iş>` | `fn_ara_toplam` |
| Görünüm | `v_<konu>` | `v_siparis_ozeti` |

**Hata kodları:** Bildirimsel kısıtlar MariaDB'nin kendi kodlarıyla reddeder: `CHECK` → 4025, `UNIQUE`/PK → 1062, FK → 1452 (üst kayıt yok) ya da 1451 (alt kayıt var). Tetikleyici ve yordamlar `SIGNAL SQLSTATE '45000'` ile **kurala özgü hata numarası** gönderir: İK-NN için `MYSQL_ERRNO = 450NN` (ör. İK-07 → 45007). Testler bu numarayı bekler.

**Test kimlikleri:** T-NNa olumlu test (kurala uyan veri kabul edilir), T-NNb olumsuz test (kuralı çiğneyen veri reddedilir). Bir kuralın birden çok yönü varsa T-NNc, T-NNd… eklenir.

## Tablo

| İK | Mekanizma | Nesne | Testler | Beklenen hata | Teslim |
|---|---|---|---|---|---|
| İK-01 | Saklı yordam + tetikleyici | `sp_menu_ekle`, `trg_menu_icerik_bu_fiyat`, `trg_menu_icerik_bd_fiyat`, `trg_urun_bu_menu_fiyat` | T-01a, T-01b (menü fiyatı bileşen toplamını aşıyor), T-01c (bileşen fiyatı düşünce menü fiyatı aşılıyor), T-01d (reddedilen menü yarım kalmıyor), T-01e (menünün son bileşeni silinmek isteniyor) | 45001 | K3 |
| İK-02 | Tetikleyici (en çok) + saklı yordam (en az) | `trg_kalem_secenek_bi_en_cok`, `sp_siparis_onayla` | T-02a, T-02b (en çoktan fazla seçim), T-02c (en azdan az seçim), T-02d (zorunlu grubu seçilmiş sipariş onaylanır) | 45002 | K3 |
| İK-03 | Saklı yordam + tetikleyici | `sp_siparis_onayla`, `fn_restoran_acik_mi`, `trg_siparis_bi_bolge`, `trg_siparis_bu_bolge`, `fn_bolge_uygun_mu` | T-03a, T-03b (kapalı saatte sipariş), T-03c (teslimat bölgesi dışı), T-03d (asgari sepetin altı), T-03e (gece yarısını geçen saatte kabul, KG-06) | 45003 | K3 |
| İK-04 | Tetikleyici | `trg_siparis_kalemi_bi_fiyat`, `trg_kalem_secenek_bi_fiyat`, `trg_siparis_kalemi_bu_sabit`, `trg_kalem_secenek_bu_sabit` | T-04a (ürün fiyatı değişince eski kalemin fiyatı aynı kalır), T-04b (kalemin birim fiyatı değiştirilmek isteniyor), T-04c (istemcinin yazdığı fiyat yok sayılır) | 45004 (T-04b) | K3 |
| İK-05 | UNIQUE + tetikleyici | `uq_degerlendirme_siparis`, `trg_degerlendirme_bi_kosul`, `trg_degerlendirme_bu_sabit` | T-05a, T-05b (teslim edilmemiş sipariş), T-05c (7 gün geçmiş), T-05d (ikinci değerlendirme) | 45005, 1062 | K3 |
| İK-06 | FK + UNIQUE | `fk_urun_restoran`, `uq_urun_restoran_ad` | T-06a, T-06b (aynı restoranda aynı ad), T-06c (olmayan restoran), T-06d (aynı ad başka restoranda kabul) | 1062, 1452 | K2 |
| İK-07 | CHECK + bileşik FK + tetikleyici | `ck_menu_icerik_kendisi`, `ck_menu_icerik_tur`, `fk_menu_icerik_menu`, `trg_menu_icerik_bi_dongu`, `trg_menu_icerik_bu_sabit` | T-07a, T-07b (kendini içerme), T-07c (dolaylı döngü), T-07d (tekil ürüne bileşen), T-07e (bileşeni olan menü tekil ürüne çevriliyor) | 4025 (T-07b), 45007 (T-07c), 1452 (T-07d), 1451 (T-07e) | K2 (CHECK, FK) / K3 (tetikleyici) |
| İK-08 | CHECK | `ck_urun_fiyat`, `ck_secenek_ek_fiyat`, `ck_siparis_kalemi_miktar`, `ck_menu_icerik_miktar`, `ck_restoran_asgari_sepet`, `ck_teslimat_bolgesi_ucret`, `ck_teslimat_bolgesi_sure`, `ck_urun_porsiyon`, `ck_urun_kisi`, `ck_siparis_teslimat_ucreti`, `ck_siparis_kalemi_fiyat`, `ck_kalem_secenek_fiyat` | T-08a, T-08b (negatif fiyat), T-08c (sıfır miktar), T-08d – T-08g (negatif ek fiyat, sıfır bileşen miktarı, negatif asgari sepet, sıfır teslim süresi) | 4025 | K2 |
| İK-09 | CHECK + saklı yordam + tetikleyici | `ck_secenek_grubu_sinir`, `sp_secenek_grubu_ekle`, `trg_secenek_bd_sayi`, `trg_secenek_bu_grup`, `trg_secenek_grubu_bu_sayi` | T-09a, T-09b (en_az > en_cok), T-09c (en_cok > seçenek sayısı), T-09d (en_cok = 0), T-09e, T-09f (grup yordamla eklenir), T-09g (reddedilen grup yarım kalmıyor), T-09h (seçenek silinince en_cok altına iniliyor) | 4025, 45009 | K2 (CHECK) / K3 (kalan) |
| İK-10 | Bileşik FK | `fk_siparis_kalemi_siparis`, `fk_siparis_kalemi_urun` | T-10a, T-10b (başka restoranın ürünü), T-10c (kalemin restoranı siparişinkinden farklı) | 1452 | K2 |
| İK-11 | Tetikleyici | `trg_kalem_secenek_bi_grup` | T-11a, T-11b (ürüne bağlı olmayan gruptan seçenek) | 45011 | K3 |
| İK-12 | Çok sütunlu CHECK | `ck_siparis_zaman` | T-12a, T-12b (teslim zamanı sipariş zamanından önce) | 4025 | K2 |
| İK-13 | Çok sütunlu CHECK | `ck_siparis_kurye` | T-13a, T-13b (kuryesiz "yolda" sipariş), T-13c (yoldaki siparişin kuryesi kaldırılıyor) | 4025 | K2 |
| İK-14 | UNIQUE | `uq_musteri_eposta` | T-14a, T-14b (aynı e-posta), T-14c (büyük/küçük harf farkı: "INFO@…" ve "info@…") | 1062 | K2 |
| İK-15 | CHECK | `ck_degerlendirme_puan` | T-15a, T-15b (puan 6), T-15c (puan 0) | 4025 | K2 |
| İK-16 | Tetikleyici (bilinçli denormalizasyon) | `trg_siparis_kalemi_ai_toplam`, `trg_siparis_kalemi_au_toplam`, `trg_siparis_kalemi_ad_toplam`, `trg_kalem_secenek_ai_toplam`, `trg_kalem_secenek_ad_toplam`, `trg_siparis_bi_toplam`, `trg_siparis_bu_toplam`, `fn_ara_toplam` | T-16a (kalem eklenince toplam güncellenir), T-16b (kalem silinince toplam güncellenir), T-16c (`toplam_tutar` elle yazılmak isteniyor: değer değişmez), T-16d (seçeneğin ek fiyatı toplama giriyor) | — | K3 |
| İK-17 | Bileşik FK | `fk_siparis_adres` | T-17a, T-17b (başka müşterinin adresi) | 1452 | K2 |
| İK-18 | Bileşik PK + CHECK | `pk_calisma_saati`, `ck_calisma_saati_ayni` | T-18a, T-18b (aynı güne ikinci kayıt), T-18c (açılış = kapanış), T-18d (gün 8) | 1062, 4025 | K2 |
| İK-19 | FK + tetikleyici (V3) | `fk_siparis_durum`, `fk_durum_gecisi_eski`, `fk_durum_gecisi_yeni`, `trg_siparis_bi_baslangic`, `trg_siparis_bu_gecis`, `trg_siparis_ai_gecmis`, `trg_siparis_au_gecmis`, `trg_siparis_bu_zaman`, `trg_siparis_durum_gecmisi_bu_sabit`, `trg_siparis_durum_gecmisi_bd_sabit` | T-19a (izinli geçiş + geçmişe kayıt), T-19b (izinsiz geçiş: `teslim_edildi → alindi`), T-19c (`alindi` dışında başlangıç), T-19d (yeni sipariş geçmişe yazılır), T-19e (geçmiş değiştirilmek isteniyor) | 45019 | K3 |
| İK-20 | FK zinciri + UNIQUE (V10) | `fk_mahalle_ilce`, `fk_ilce_il`, `fk_adres_mahalle`, `uq_ilce_il_ad`, `uq_mahalle_ilce_ad` | T-20a, T-20b (olmayan ilçeye mahalle), T-20c (aynı ilçede aynı adlı mahalle), T-20d (aynı ad başka ilçede kabul), T-20e (olmayan mahalleye adres), T-20f (mahallesi olan ilçe siliniyor) | 1452, 1062, 1451 | K2 |
| İK-21 | FK + bileşik FK | `fk_secenek_grubu_restoran`, `fk_urun_secenek_grubu_urun`, `fk_urun_secenek_grubu_grup` | T-21a, T-21b (başka restoranın grubu) | 1452 | K2 |
| İK-22 | FK + çok sütunlu CHECK | `fk_siparis_durum`, `ck_siparis_durum_teslim` | T-22a, T-22b (geçersiz durum), T-22c ("teslim edildi" ama teslim zamanı boş), T-22d (teslim edilmemiş siparişte teslim zamanı dolu) | 1452, 4025 | K2 |
| İK-23 | Tetikleyici | `trg_siparis_bi_teslimat_ucreti`, `trg_siparis_bu_teslimat_ucreti`, `fn_bolge_ucreti` | T-23a (restoran ücreti değişince eski sipariş aynı kalır), T-23b (siparişteki ücret değiştirilmek isteniyor), T-23c (yeni siparişe bölgenin güncel ücreti yazılır) | 45023 (T-23b) | K3 |
| İK-24 | Üretilen sütun + UNIQUE (koşullu benzersizlik) | `uq_adres_varsayilan` | T-24a, T-24b (ikinci varsayılan adres), T-24c (birden çok varsayılan olmayan adres kabul) | 1062 | K2 |
| İK-25 | NOT NULL + CHECK | `ck_urun_tur`, `ck_urun_alt_sinif` | T-25a, T-25b (geçersiz tür), T-25c (türü boş), T-25d (menüde porsiyon gramajı), T-25e (tekil üründe porsiyon gramajı boş) | 4025, 1048 | K2 |
| İK-26 | Saklı yordam + tetikleyici | `sp_siparis_onayla`, `trg_siparis_kalemi_bd_son` | T-26a, T-26b (kalemsiz sipariş), T-26c (son kalemin silinmesi) | 45026 | K3 |
| İK-27 | Bileşik FK | `fk_menu_icerik_menu`, `fk_menu_icerik_bilesen` | T-27a, T-27b (menüde başka restoranın ürünü) | 1452 | K2 |
| İK-28 | Tetikleyici | `trg_adres_bu_mahalle` | T-28a (siparişi olmayan adresin mahallesi değişir), T-28b (siparişi olan adresin mahallesi değişmez) | 45028 | K3 |

## K2 kapsamı

Yönerge K2'de iş kurallarının en az yarısı için test istiyor (28 kuralın en az 14'ü). Bildirimsel kısıtla (PK, UNIQUE, FK, CHECK) sağlanan kurallar tablolar ve kısıtlar yazılır yazılmaz sınanabildiği için K2'ye alındı:

İK-06, İK-07 (CHECK ve FK kısmı), İK-08, İK-09 (CHECK kısmı), İK-10, İK-12, İK-13, İK-14, İK-15, İK-17, İK-18, İK-20, İK-21, İK-22, İK-24, İK-25, İK-27 → **17 kural**

Tetikleyici ve saklı yordam gerektiren kurallar `V5__fonksiyon_tetikleyici.sql` ile birlikte K3'te sınanır.

## K2 testleri K3'te de geçmeli

BEFORE tetikleyicileri CHECK, FK ve UNIQUE'ten önce çalışır. V5'teki `trg_siparis_bi_baslangic` eklenince, `alindi` dışında bir durumla doğrudan eklenen sipariş kendi kısıtına ulaşmadan 45019 alır. Bu yüzden:

- **T-12, T-13, T-22c:** sipariş `alindi` olarak eklenir, izinli geçişlerle (`UPDATE`) ilerletilir, ihlal son `UPDATE`'te yapılır. Aynı test K2'de de K3'te de 4025 bekler.
- **T-22b (geçersiz durum):** geçiş tetikleyicisi 1452'den önce 45019 verir. V5'teki `trg_siparis_bu_gecis`, yalnız yeni durum `siparis_durumu` tablosunda varsa geçişi denetlemeli, yoksa reddi FK'ye bırakmalıdır.
- **T-15b (puan 6):** değerlendirme, teslim edilmiş ve 7 günü geçmemiş bir siparişe yazılır; yoksa V5'ten sonra 4025 yerine 45005 gelir.
- **Sipariş ekleyen bütün testler:** adresin mahallesi restoranın teslimat bölgesinde olmalıdır; yoksa V5'teki bölge ve ücret tetikleyicileri testi başka bir hatayla durdurur.
- **Zamanlar:** testler `SET time_zone = '+03:00'` ile başlamalıdır (KG-18).

## K3 testleri yazılırken

- **T-01b, T-02c, T-03b, T-03d, T-09c, T-26b:** bu denetimler satır eklenirken değil, yordam çağrılınca yapılır: `sp_menu_ekle`, `sp_secenek_grubu_ekle` ya da sipariş ve kalemler eklendikten sonra `CALL sp_siparis_onayla(...)` (KG-30, KG-31). Yordamlar testlerin dış transaction'ını bozmaz, SAVEPOINT kullanır.
- **T-05c (7 gün geçmiş):** değerlendirmenin zamanını veritabanı yazar, eklemede gönderilen `zaman` yok sayılır (KG-32). Test, `teslim_zamani` 8 gün önce olan bir sipariş kullanmalıdır; `siparis_zamani` siparişi eklerken daha eski verilir, çünkü sonradan değiştirilemez.
- **T-03b, T-03e:** saatler `siparis_zamani` ile verilir; restoranın saati aralığı `[açılış, kapanış)` biçimindedir, kapanış anında sipariş reddedilir.
- **Hata iletileri** kural numarası içermez; numara `MYSQL_ERRNO`'dadır (450NN).
