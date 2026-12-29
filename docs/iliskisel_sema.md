# Ç3 — ER'den İlişkisel Şemaya Dönüşüm

Kaynak: `docs/er_diyagrami.pdf` · Sonuç: `sql/V1__sema.sql` (tablolar ve birincil anahtarlar), `sql/V2__kisitlar.sql` (UNIQUE, CHECK, FK)

**Gösterim:** <u>altı çizili</u> sütunlar birincil anahtardır. `→` yabancı anahtarın hedefini gösterir. Her adımda yalnız o adımda oluşan ya da eklenen sütunlar yazılır; tabloların son hâli 9. bölümdedir.

| Adım | Ne dönüştürülür | Oluşan tablo |
|---|---|---|
| 1 | Güçlü varlıklar | 13 |
| 2 | Zayıf varlıklar | 1 |
| 3 | 1:1 ilişkiler | 0 (1 FK) |
| 4 | 1:N ilişkiler | 0 (13 FK) |
| 5 | M:N ilişkiler | 6 |
| 6 | Çok değerli nitelikler | 2 |
| 7 | n'li ilişkiler | 0 |
| EER | URUN uzmanlaşması | 0 (`urun` tablosuna 3 sütun) |
| | **Toplam** | **22** |

## 1. Adım: Güçlü varlıklar

Her güçlü varlık bir tablo olur; basit nitelikler sütuna dönüşür, anahtar nitelik birincil anahtar olur. Bileşik nitelik `ad_soyad` yalnız bileşenleriyle (`ad`, `soyad`) alınır.

| Varlık | Tablo |
|---|---|
| IL | `il`(<u>il_id</u>, ad) |
| ILCE | `ilce`(<u>ilce_id</u>, ad) |
| MAHALLE | `mahalle`(<u>mahalle_id</u>, ad) |
| RESTORAN | `restoran`(<u>restoran_id</u>, ad, telefon, asgari_sepet_tutari) |
| URUN | `urun`(<u>urun_id</u>, ad, aciklama, fiyat) |
| SECENEK_GRUBU | `secenek_grubu`(<u>grup_id</u>, ad, en_az, en_cok) |
| SECENEK | `secenek`(<u>secenek_id</u>, ad, ek_fiyat) |
| MUSTERI | `musteri`(<u>musteri_id</u>, eposta, ad, soyad) |
| ADRES | `adres`(<u>adres_id</u>, baslik, acik_adres, varsayilan) |
| KURYE | `kurye`(<u>kurye_id</u>, ad, telefon) |
| SIPARIS | `siparis`(<u>siparis_id</u>, siparis_zamani, teslim_zamani, teslimat_ucreti, toplam_tutar) |
| SIPARIS_DURUMU | `siparis_durumu`(<u>durum_kodu</u>, ad) |
| DEGERLENDIRME | `degerlendirme`(<u>degerlendirme_id</u>, puan, yorum, zaman) |

- `siparis_durumu` dışındaki anahtarlar otomatik artandır (`AUTO_INCREMENT`). `durum_kodu` doğal anahtardır.
- `toplam_tutar` ER'de türetilmiş niteliktir. Kural olarak türetilmiş nitelik tabloya alınmaz; burada bilinçli olarak saklanır (KG-05, KG-09).
- `eposta` aday anahtardır (İK-14); birincil anahtar olarak değişmeyen `musteri_id` seçildi, `eposta` `UNIQUE` yapıldı.

## 2. Adım: Zayıf varlıklar

Zayıf varlığın anahtarı, sahibinin anahtarı ile kısmi anahtarın birleşimidir. Tanımlayıcı ilişki `KALEM_ICERIR` de bu adımda dönüşmüş olur.

| Zayıf varlık | Tablo |
|---|---|
| SIPARIS_KALEMI (sahibi SIPARIS, kısmi anahtarı `kalem_no`) | `siparis_kalemi`(<u>siparis_id, kalem_no</u>, miktar, birim_fiyat), siparis_id → siparis |

## 3. Adım: 1:1 ilişkiler

| İlişki | Dönüşüm |
|---|---|
| DEGERLENDIRILIR (SIPARIS (0,1) – DEGERLENDIRME (1,1)) | FK, ilişkiye tam katılan `degerlendirme` tablosuna konur: `siparis_id` → siparis, `NOT NULL` + `UNIQUE` |

FK `siparis` tarafına konsaydı değerlendirilmemiş her siparişte NULL olurdu. `UNIQUE` ilişkinin 1:1 kalmasını sağlar (İK-05).

## 4. Adım: 1:N ilişkiler

FK, N tarafındaki tabloya eklenir. N tarafının katılımı (1,1) ise FK `NOT NULL` olur, (0,1) ise NULL alabilir.

| İlişki | FK'nin eklendiği tablo | Sütun ve hedef | NULL |
|---|---|---|---|
| ILCESI | `ilce` | il_id → il | hayır |
| MAHALLESI | `mahalle` | ilce_id → ilce | hayır |
| SATAR | `urun` | restoran_id → restoran | hayır |
| TANIMLAR | `secenek_grubu` | restoran_id → restoran | hayır |
| SAHIP | `secenek` | grup_id → secenek_grubu | hayır |
| KAYITLI | `adres` | musteri_id → musteri | hayır |
| BULUNUR | `adres` | mahalle_id → mahalle | hayır |
| VERIR | `siparis` | musteri_id → musteri | hayır |
| ALIR | `siparis` | restoran_id → restoran | hayır |
| TESLIM_EDILIR | `siparis` | (musteri_id, adres_id) → adres | hayır |
| DURUMUNDA | `siparis` | durum → siparis_durumu | hayır |
| TASIR | `siparis` | kurye_id → kurye | **evet**: kurye, sipariş yola çıkarken atanır |
| KALEM_URUNU | `siparis_kalemi` | (restoran_id, urun_id) → urun | hayır |

**Bileşik FK'ler:** `TESLIM_EDILIR` ve `KALEM_URUNU` tek sütunla da kurulabilirdi. O zaman sipariş başka müşterinin adresine gidebilir (İK-17), kalemde başka restoranın ürünü bulunabilirdi (İK-10). Bu yüzden:
- `siparis_kalemi` tablosuna `restoran_id` eklendi ve 2. adımdaki FK (siparis_id, restoran_id) → siparis oldu.
- Hedef sütun çiftleri `UNIQUE` yapıldı: `adres(musteri_id, adres_id)`, `siparis(siparis_id, restoran_id)`, `urun(restoran_id, urun_id)`.

## 5. Adım: M:N ilişkiler

Her M:N ilişki ayrı bir tablo olur; anahtarı iki tarafın anahtarlarının birleşimidir, ilişki nitelikleri sütun olur.

| İlişki | Tablo |
|---|---|
| TESLIMAT_YAPAR | `teslimat_bolgesi`(<u>restoran_id, mahalle_id</u>, teslimat_ucreti, tahmini_sure_dk), restoran_id → restoran, mahalle_id → mahalle |
| ICERIR (öz-ilişki: menü – bileşen) | `menu_icerik`(<u>menu_id, bilesen_id</u>, miktar), ikisi de → urun |
| BAGLI | `urun_secenek_grubu`(<u>urun_id, grup_id</u>), urun_id → urun, grup_id → secenek_grubu |
| SECILEN | `kalem_secenek`(<u>siparis_id, kalem_no, secenek_id</u>, ek_fiyat_anlik), (siparis_id, kalem_no) → siparis_kalemi, secenek_id → secenek |
| DURUM_GECMISI | `siparis_durum_gecmisi`(<u>siparis_id, durum</u>, zaman), siparis_id → siparis, durum → siparis_durumu |
| IZINLI_GECIS (öz-ilişki: eski – yeni) | `durum_gecisi`(<u>eski_durum, yeni_durum</u>), ikisi de → siparis_durumu |

**Kural için eklenen sütunlar:**
- `urun_secenek_grubu.restoran_id`: ürün ile grup aynı restorana ait olmak zorundadır (İK-21).
- `menu_icerik.restoran_id`: menü ile bileşeni aynı restorana ait olmak zorundadır (İK-27).
- `menu_icerik.menu_tur`: her satırda `'menu'` değerini taşır ve `(restoran_id, menu_id, menu_tur) → urun(restoran_id, urun_id, tur)` FK'sine girer. Böylece yalnız menünün bileşeni olabilir (İK-07, KG-17).

## 6. Adım: Çok değerli nitelikler

| Nitelik | Tablo |
|---|---|
| MUSTERI.{telefon} | `musteri_telefon`(<u>musteri_id, telefon</u>), musteri_id → musteri |
| RESTORAN.{calisma_saati(gun, acilis, kapanis)} | `calisma_saati`(<u>restoran_id, gun</u>, acilis, kapanis), restoran_id → restoran |

`calisma_saati` hem çok değerli hem bileşiktir. Genel kural, anahtara niteliğin tamamını koyar. Bir gün için tek kayıt olabildiğinden (İK-18) `(restoran_id, gun)` yeterlidir.

## 7. Adım: n'li ilişkiler

Diyagramda ikiden çok varlığı bağlayan ilişki yok; bu adımda tablo oluşmadı.

## 8. EER eşlemesi: URUN → TEKIL_URUN / MENU (tam, ayrık)

| Seçenek | Bu şemada sonucu |
|---|---|
| Üst sınıf ve her alt sınıf için ayrı tablo | 3 tablo. "Her ürün tam olarak bir türdedir" kuralı bildirimsel olarak sağlanamaz: alt tabloda satırı olmayan ürün engellenemez |
| Yalnız alt sınıf tabloları | 2 tablo, `urun` yok. `siparis_kalemi`, `menu_icerik` ve `urun_secenek_grubu` tek bir FK ile "herhangi bir ürüne" bağlanamaz; ürün adının restoranda tekilliği (İK-06) iki tabloya yayılır |
| **Tür sütunlu tek tablo (seçilen)** | `urun`(…, tur, porsiyon_gram, kisi_sayisi) |
| Her alt sınıf için ayrı bayrak sütunu | Örtüşen uzmanlaşma içindir; bizimki ayrık |

**Seçilen: tür sütunlu tek tablo** (KG-16). Alt sınıfların yalnız birer niteliği olduğundan NULL maliyeti küçüktür. Uzmanlaşmanın iki özelliği de bildirimsel olarak korunur:
- **Tam ve ayrık:** `tur` sütunu `NOT NULL` ve tek değerlidir; `ck_urun_tur` yalnız `'tekil'` ve `'menu'` değerlerini kabul eder.
- **Nitelikler doğru alt sınıfta:** `ck_urun_alt_sinif`, tekil üründe yalnız `porsiyon_gram`, menüde yalnız `kisi_sayisi` sütununun dolu olmasını zorunlu tutar.

## 9. Sonuç şeması

Eğik yazılan sütunlar yalnız bir kısıt için vardır (4., 5. ve 8. bölümler, KG-11).

| Tablo | Sütunlar | Diğer aday anahtarlar |
|---|---|---|
| `il` | <u>il_id</u>, ad | ad |
| `ilce` | <u>ilce_id</u>, il_id, ad | (il_id, ad) |
| `mahalle` | <u>mahalle_id</u>, ilce_id, ad | (ilce_id, ad) |
| `restoran` | <u>restoran_id</u>, ad, telefon, asgari_sepet_tutari | |
| `calisma_saati` | <u>restoran_id, gun</u>, acilis, kapanis | |
| `teslimat_bolgesi` | <u>restoran_id, mahalle_id</u>, teslimat_ucreti, tahmini_sure_dk | |
| `urun` | <u>urun_id</u>, restoran_id, ad, aciklama, fiyat, tur, porsiyon_gram, kisi_sayisi | (restoran_id, ad) |
| `menu_icerik` | <u>menu_id, bilesen_id</u>, *restoran_id*, *menu_tur*, miktar | |
| `secenek_grubu` | <u>grup_id</u>, restoran_id, ad, en_az, en_cok | |
| `secenek` | <u>secenek_id</u>, grup_id, ad, ek_fiyat | |
| `urun_secenek_grubu` | <u>urun_id, grup_id</u>, *restoran_id* | |
| `musteri` | <u>musteri_id</u>, eposta, ad, soyad | eposta |
| `musteri_telefon` | <u>musteri_id, telefon</u> | |
| `adres` | <u>adres_id</u>, musteri_id, mahalle_id, baslik, acik_adres, varsayilan, *varsayilan_musteri_id* (üretilen) | |
| `kurye` | <u>kurye_id</u>, ad, telefon | |
| `siparis_durumu` | <u>durum_kodu</u>, ad | |
| `durum_gecisi` | <u>eski_durum, yeni_durum</u> | |
| `siparis` | <u>siparis_id</u>, musteri_id, adres_id, restoran_id, kurye_id, durum, siparis_zamani, teslim_zamani, teslimat_ucreti, toplam_tutar | |
| `siparis_durum_gecmisi` | <u>siparis_id, durum</u>, zaman | |
| `siparis_kalemi` | <u>siparis_id, kalem_no</u>, *restoran_id*, urun_id, miktar, birim_fiyat | |
| `kalem_secenek` | <u>siparis_id, kalem_no, secenek_id</u>, ek_fiyat_anlik | |
| `degerlendirme` | <u>degerlendirme_id</u>, siparis_id, puan, yorum, zaman | siparis_id |

`uq_urun_restoran_urun`, `uq_urun_restoran_urun_tur`, `uq_adres_musteri_adres`, `uq_siparis_siparis_restoran` ve `uq_secenek_grubu_restoran_grup` birincil anahtarı içeren süper anahtarlardır. Yeni bir kural getirmezler; bileşik FK'lerin hedefi olabilmeleri için tanımlandılar.

## 10. Dönüşümde şemaya taşınamayanlar

- **Tam katılımın "en az 1" tarafı:** siparişin en az bir kalemi (İK-26) ve seçenek grubunun en az bir seçeneği (İK-09) FK ile sağlanamaz; saklı yordam ve tetikleyiciyle sağlanır (KG-12, KG-30, V5). Her siparişin en az bir durum geçmişi satırı olması da (`DURUM_GECMISI`) böyledir; satırları V5'teki tetikleyici yazar (İK-19). V3, V5'ten önce çalıştığı için örnek verinin durum geçmişini ve `toplam_tutar` değerlerini V3 kendisi doldurur.
- **ER'de olmayan tablo:** `ozet_gunluk_ciro` (V4) siparişlerden hesaplanan özet tablodur, dönüşümden gelmez ve 22 tabloya dahil değildir (KG-34).
- **Bilinçli tekrarlar:** eğik yazılan `restoran_id` ve `menu_tur` sütunları anahtarın bir parçasına bağlıdır. Örneğin `siparis_kalemi`'nde `siparis_id → restoran_id` vardır; bu yüzden tablo 2NF'de değildir. Bileşik FK bu tekrarın tutarsız olmasını engeller. `siparis` tablosunda da `adres_id → musteri_id` vardır; bu tablo 3NF'de değildir. Ayrıntısı normalizasyon bölümündedir (`docs/normalizasyon.md`, KG-17).
