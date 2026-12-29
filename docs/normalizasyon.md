# Ç4 — Normalizasyon

Kaynak şema: `docs/iliskisel_sema.md`, `sql/V1__sema.sql`, `sql/V2__kisitlar.sql`

**Gösterim:** `X → Y`, X'in değeri bilinince Y'nin tek olduğunu söyler (fonksiyonel bağımlılık, FB). <u>Altı çizili</u> sütunlar birincil anahtardır. Bir tablo, önemsiz olmayan her `X → Y` için X süper anahtarsa BCNF'dedir. 3NF'de X süper anahtar değilse Y'nin bir aday anahtarın parçası olması yeterlidir.

## 1. Bir belgenin ayrıştırılması: sipariş fişi

Müşteriye giden fiş, örnek verideki 7 numaralı siparişle:

> **Boğaz Pizza** · 0200 000 05 95 — Sipariş no 7 · 05.06.2025 19:30
> Kerem Kılıç · kerem.kilic.182@ornek.test — Zambak Sk. No:77 D:10, Güzeltepe / Beşiktaş / İstanbul
>
> | No | Ürün | Adet | Birim fiyat | Seçenekler |
> |---|---|---|---|---|
> | 1 | Sebzeli Pizza | 1 | 265,00 | Klasik (+0,00), Mantar (+20,00) |
> | 2 | Kola | 2 | 40,00 | |
>
> Ara toplam 365,00 · Teslimat 20,00 · **Toplam 385,00**

### 1.1 Normalleştirilmemiş hâl (UNF)

Fişin tamamı tek tablodur. Süslü parantez yinelenen gruptur: fişte birden çok kalem, kalemde birden çok seçenek vardır.

```
FIS(siparis_id, siparis_zamani, teslimat_ucreti, toplam_tutar,
    restoran_id, restoran_ad, restoran_telefon,
    musteri_id, eposta, musteri_ad, musteri_soyad,
    adres_id, acik_adres, mahalle_id, mahalle_ad, ilce_id, ilce_ad, il_id, il_ad,
    { kalem_no, urun_id, urun_ad, miktar, birim_fiyat,
      { secenek_id, secenek_ad, ek_fiyat_anlik } })
```

Bu hâliyle üç anomali vardır:
- **Güncelleme:** restoranın telefonu değişirse o restoranın bütün fişleri değiştirilmelidir.
- **Ekleme:** hiç satılmamış bir ürün kaydedilemez.
- **Silme:** bir müşterinin tek fişi silinince müşteri de kaybolur.

### 1.2 Fonksiyonel bağımlılıklar

| No | Bağımlılık | Nereden geliyor |
|---|---|---|
| F1 | siparis_id → siparis_zamani, teslimat_ucreti, toplam_tutar, restoran_id, adres_id | Siparişin tek restoranı (İK-10) ve tek teslim adresi vardır |
| F2 | adres_id → musteri_id, acik_adres, mahalle_id | Adres tek müşteriye aittir (İK-17) |
| F3 | musteri_id → eposta, musteri_ad, musteri_soyad | |
| F4 | eposta → musteri_id | E-posta tekildir (İK-14) |
| F5 | mahalle_id → mahalle_ad, ilce_id | İK-20 |
| F6 | ilce_id, mahalle_ad → mahalle_id | Mahalle adı ilçe içinde tekildir (İK-20) |
| F7 | ilce_id → ilce_ad, il_id | İK-20 |
| F8 | il_id, ilce_ad → ilce_id | İlçe adı il içinde tekildir (İK-20) |
| F9 | il_id → il_ad | |
| F10 | il_ad → il_id | `uq_il_ad` |
| F11 | restoran_id → restoran_ad, restoran_telefon | |
| F12 | siparis_id, kalem_no → urun_id, miktar, birim_fiyat | |
| F13 | urun_id → urun_ad, restoran_id | Ürün tek restorana aittir (İK-06) |
| F14 | restoran_id, urun_ad → urun_id | Ürün adı restoranda tekildir (İK-06) |
| F15 | secenek_id → secenek_ad, restoran_id | Seçeneğin grubu tek restorana aittir (İK-21) |
| F16 | siparis_id, kalem_no, secenek_id → ek_fiyat_anlik | |

**Olmayan iki bağımlılık önemlidir:** `urun_id → birim_fiyat` ve `secenek_id → ek_fiyat_anlik` geçerli değildir. İkisi de sipariş anının fiyatıdır ve ürünün fiyatı değişince eski fişler değişmez (İK-04). Bu yüzden fiyatlar ürün ve seçenek tablosuna taşınmaz, kalemde kalır.

### 1.3 Birinci normal form (1NF)

Yinelenen gruplar, üst satırın anahtarını alarak ayrı tablolara çıkar. Böylece her sütunda tek değer bulunur ve seçeneği olmayan kalem (Kola) da NULL anahtar gerektirmeden saklanır.

- `FIS1`(<u>siparis_id</u>, siparis_zamani, teslimat_ucreti, toplam_tutar, restoran_…, musteri_…, eposta, adres_id, acik_adres, mahalle_…, ilce_…, il_…)
- `KALEM1`(<u>siparis_id, kalem_no</u>, urun_id, urun_ad, miktar, birim_fiyat)
- `SECIM1`(<u>siparis_id, kalem_no, secenek_id</u>, secenek_ad, ek_fiyat_anlik)

### 1.4 İkinci normal form (2NF)

Anahtarın yalnız bir parçasına bağlı sütun kalmamalıdır.

- `SECIM1`: F15 yüzünden `secenek_ad`, anahtarın yalnız `secenek_id` parçasına bağlıdır. **Ayrılır:** `SECENEK`(<u>secenek_id</u>, restoran_id, secenek_ad) ve `KALEM_SECENEK`(<u>siparis_id, kalem_no, secenek_id</u>, ek_fiyat_anlik).
- `KALEM1`: hiçbir sütun yalnız `siparis_id`'ye ya da yalnız `kalem_no`'ya bağlı değildir. 2NF'dedir.
- `FIS1`: anahtarı tek sütundur, 2NF'dedir.

### 1.5 Üçüncü normal form (3NF)

Anahtar dışı bir sütun üzerinden dolaylı (geçişli) bağımlılık kalmamalıdır.

- `KALEM1`: siparis_id, kalem_no → urun_id → urun_ad. **Ayrılır:** `URUN`(<u>urun_id</u>, restoran_id, urun_ad). F13 gereği ürünün `restoran_id`'si de bu tabloya alınır; değeri fişin restoranıdır (`SECENEK` için F15'te de böyle).
- `FIS1`: beş geçişli zincir vardır, her halka ayrı tabloya çıkar:
  - siparis_id → restoran_id → restoran_ad, restoran_telefon
  - siparis_id → adres_id → musteri_id, acik_adres, mahalle_id
  - adres_id → musteri_id → eposta, musteri_ad, musteri_soyad
  - adres_id → mahalle_id → mahalle_ad, ilce_id
  - mahalle_id → ilce_id → ilce_ad, il_id ve ilce_id → il_id → il_ad

### 1.6 BCNF: sonuç

| Tablo | Aday anahtarlar | Sağladığı FB |
|---|---|---|
| `IL`(<u>il_id</u>, il_ad) | il_id; il_ad | F9, F10 |
| `ILCE`(<u>ilce_id</u>, il_id, ilce_ad) | ilce_id; (il_id, ilce_ad) | F7, F8 |
| `MAHALLE`(<u>mahalle_id</u>, ilce_id, mahalle_ad) | mahalle_id; (ilce_id, mahalle_ad) | F5, F6 |
| `MUSTERI`(<u>musteri_id</u>, eposta, musteri_ad, musteri_soyad) | musteri_id; eposta | F3, F4 |
| `ADRES`(<u>adres_id</u>, musteri_id, mahalle_id, acik_adres) | adres_id | F2 |
| `RESTORAN`(<u>restoran_id</u>, restoran_ad, restoran_telefon) | restoran_id | F11 |
| `URUN`(<u>urun_id</u>, restoran_id, urun_ad) | urun_id; (restoran_id, urun_ad) | F13, F14 |
| `SECENEK`(<u>secenek_id</u>, restoran_id, secenek_ad) | secenek_id | F15 |
| `SIPARIS`(<u>siparis_id</u>, adres_id, restoran_id, siparis_zamani, teslimat_ucreti, toplam_tutar) | siparis_id | F1 |
| `SIPARIS_KALEMI`(<u>siparis_id, kalem_no</u>, urun_id, miktar, birim_fiyat) | (siparis_id, kalem_no) | F12 |
| `KALEM_SECENEK`(<u>siparis_id, kalem_no, secenek_id</u>, ek_fiyat_anlik) | (siparis_id, kalem_no, secenek_id) | F16 |

Her tabloda her belirleyen bir aday anahtardır; 11 tablonun hepsi BCNF'dedir.

**Kayıpsız mı? Evet.** Her ayırma adımında iki parçanın ortak sütunu, ayrılan parçanın anahtarıdır (`restoran_id`, `adres_id`, `musteri_id`, `mahalle_id`, `ilce_id`, `il_id`, `urun_id`, `secenek_id`). Ortak sütun parçalardan birinin anahtarı olduğunda birleştirme fazladan satır üretmez. 1NF adımında yinelenen grup üst satırın anahtarıyla ayrıldığı için o da kayıpsızdır. Fişi geri kurarken `KALEM_SECENEK` dış birleştirmeyle (`LEFT JOIN`) bağlanır; yoksa seçeneksiz kalemler düşer.

**Bağımlılık koruyucu mu? Evet.** F1–F16'nın her biri tek bir tablonun içinde kalır (tablodaki son sütun). Hepsi, birleştirme yapmadan yalnız PK ve UNIQUE ile denetlenebilir.

**Tek tabloda denetlenemeyen bir koşul kalır:** kalemdeki ürünün restoranı (`SIPARIS_KALEMI → URUN → restoran_id`) ile siparişin restoranı (`SIPARIS → restoran_id`) aynı olmalıdır (İK-10); seçeneğin restoranı için de aynısı geçerlidir (İK-11, İK-21). Bu bir FB değil, iki yolun aynı değere varması koşuludur. BCNF tabloları bunu sağlamaz; gerçek şemada bu yüzden bilinçli bir tekrar vardır (2.2).

## 2. Şemadaki tabloların analizi

Aşağıdaki FB'ler iş kurallarından çıkarıldı. Birincil anahtarın bütün sütunları belirlediği ayrıca yazılmadı.

### 2.1 BCNF'de olan tablolar

| Tablo | Aday anahtarlar | Önemsiz olmayan FB'ler |
|---|---|---|
| `musteri` | musteri_id; eposta | eposta → musteri_id, ad, soyad |
| `mahalle` | mahalle_id; (ilce_id, ad) | (ilce_id, ad) → mahalle_id |
| `ilce` | ilce_id; (il_id, ad) | (il_id, ad) → ilce_id |
| `teslimat_bolgesi` | (restoran_id, mahalle_id) | (restoran_id, mahalle_id) → teslimat_ucreti, tahmini_sure_dk |
| `calisma_saati` | (restoran_id, gun) | (restoran_id, gun) → acilis, kapanis |
| `degerlendirme` | degerlendirme_id; siparis_id | siparis_id → degerlendirme_id, puan, yorum, zaman |
| `kalem_secenek` | (siparis_id, kalem_no, secenek_id) | (siparis_id, kalem_no, secenek_id) → ek_fiyat_anlik |
| `siparis_durum_gecmisi` | (siparis_id, durum) | (siparis_id, durum) → zaman |

- **`teslimat_bolgesi`:** ücret ve süre ne yalnız restorana ne yalnız mahalleye bağlıdır, anahtarın bütününe bağlıdır. Bu yüzden 2NF, 3NF ve BCNF'dir.
- **`degerlendirme`:** müşteri bilgisi tutulmaz. Tutulsaydı `siparis_id → musteri_id` tekrarı oluşurdu; değerlendirmenin sahibi siparişten bulunur (İK-05).
- **`mahalle`:** ilin tutulması `ilce_id → il_id` geçişli bağımlılığını getirirdi (KG-15).
- `il` (il_id; ad), `restoran`, `secenek_grubu`, `secenek`, `kurye` ve `siparis_durumu` tablolarında belirleyenler yalnız aday anahtarlardır; BCNF'dedirler. `musteri_telefon` ve `durum_gecisi` tablolarının bütün sütunları anahtardadır; onlar da BCNF'dedir.

### 2.2 Bilinçli olarak daha düşük formda kalan tablolar

| Tablo | Aday anahtarlar | BCNF'yi bozan FB | Normal form | Neden kabul edildi |
|---|---|---|---|---|
| `siparis_kalemi` | (siparis_id, kalem_no) | siparis_id → restoran_id; urun_id → restoran_id | 1NF | İK-10 bileşik FK'leri |
| `urun_secenek_grubu` | (urun_id, grup_id) | urun_id → restoran_id; grup_id → restoran_id | 1NF | İK-21 bileşik FK'leri |
| `menu_icerik` | (menu_id, bilesen_id) | menu_id → restoran_id; bilesen_id → restoran_id; menu_tur sabit | 1NF | İK-27 ve İK-07 bileşik FK'leri |
| `siparis` | siparis_id | adres_id → musteri_id | 2NF | İK-17 bileşik FK'si |
| `adres` | adres_id | (varsayilan, musteri_id) → varsayilan_musteri_id | 2NF | İK-24, üretilen sütun |
| `urun` | urun_id; (restoran_id, ad) | porsiyon_gram → tur; kisi_sayisi → tur | 2NF | Tek tablolu EER eşlemesi (KG-16) |

- **İlk üç tablo 2NF'de değildir:** `restoran_id`, bileşik anahtarın bir parçasına bağlıdır. Sütun kaldırılsa ilk ikisi BCNF olurdu (`menu_icerik`'te `menu_tur` da kaldırılmalıdır), ama "iki uç aynı restorandadır" kuralı bildirimsel olarak sağlanamazdı ve tetikleyici gerekirdi (KG-17).
- **`siparis` 3NF'de değildir:** `musteri_id`, `adres_id` üzerinden bulunabilir. Sütun siparişte durduğu için "adres siparişi verenindir" kuralı `(musteri_id, adres_id) → adres` FK'siyle sağlanır ve müşterinin siparişleri birleştirme yapmadan sorgulanır.
- **Bu tekrarlar tutarsızlaşamaz.** Tekrarlanan sütun, FK'nin parçasıdır: üst kayıttakinden farklı bir değer 1452 ile reddedilir, üst kayıtta değiştirilmesi `ON UPDATE RESTRICT` ile engellenir (1451; `siparis` için V5 tetikleyicisi daha önce reddedebilir). Normalde tekrarın getirdiği güncelleme anomalisi burada oluşmaz; bedel yalnız yer ve fazladan indekstir.
- **`adres.varsayilan_musteri_id`** elle yazılamaz, veritabanı hesaplar (`GENERATED ALWAYS`). Yalnız `UNIQUE` kısıtı için vardır (KG-11).
- **`urun`:** tekil üründe yalnız `porsiyon_gram`, menüde yalnız `kisi_sayisi` dolu olduğundan (`ck_urun_alt_sinif`), hangi sütunun dolu olduğu türü belirler. `tur` bu anlamda türetilebilir bir ayırt edici sütundur. `ck_urun_alt_sinif` ikisinin çelişmesini engeller.

### 2.3 Saklanan türetilmiş değerler (denormalizasyon)

| Sütun ya da tablo | Nasıl türetilir | Neden saklanır | Tutarlılık |
|---|---|---|---|
| `siparis.toplam_tutar` | teslimat_ucreti + Σ miktar × (birim_fiyat + Σ ek_fiyat_anlik) | Ciro sorguları her seferinde kalemleri toplamasın (KG-05, KG-09) | V5 tetikleyicileri (İK-16): kalem ve seçenek her değiştiğinde yeniden hesaplanır; istemcinin yazdığı değer kullanılmaz |
| `ozet_gunluk_ciro` | Teslim edilmiş siparişlerin gün, restoran ve ilçeye göre toplamı | Raporlar hazır özetten okur (KG-34) | `sp_ozet_gunluk_ciro_yenile`; iki yenileme arasında bilerek eskidir. `toplam_ciro`, urun_cirosu + teslimat_geliri'dir: (urun_cirosu, teslimat_geliri) → toplam_ciro nedeniyle tablo 3NF'de değildir, eşitliği `ck_ozet_gunluk_ciro_toplam` korur |

- **`siparis.toplam_tutar`** `siparis_id`'ye bağlıdır, yani tablonun normal formunu bozmaz. Tekrar başka bir tablodadır (`siparis_kalemi`, `kalem_secenek`); FB'lerle görülmez. Bu yüzden tutarlılığı anahtar ya da FK değil, tetikleyici korur.
- **Denormalizasyon olmayan kopyalar:** `siparis_kalemi.birim_fiyat`, `kalem_secenek.ek_fiyat_anlik` ve `siparis.teslimat_ucreti` bugünkü fiyattan türetilemez, sipariş anının kaydıdır (İK-04, İK-23). 1.2'de gösterildiği gibi `urun_id → birim_fiyat` geçerli değildir.
