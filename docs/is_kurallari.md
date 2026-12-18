# Ç1 — Gereksinimler ve İş Kuralları (K1 taslağı)

**Senaryo:** S4 — Yemek sipariş platformu · **VTYS:** MariaDB 12.3 (LTS)

## 1. Senaryonun anlatımı

Platform, bir şehirdeki restoranları müşterilerle buluşturan çevrim içi bir yemek sipariş sistemidir. Her **restoran** kendi menüsünü yönetir, haftanın her günü için ayrı çalışma saatleri tanımlar ve hangi **mahallelere** teslimat yaptığını belirler. Restoranın her teslimat mahallesi için ayrı bir teslimat ücreti ve tahmini teslim süresi olabilir. Restoran, sipariş için bir asgari sepet tutarı da belirler.

Restoranın sattığı her şey bir **üründür**. Ürünler iki türdendir: tek başına hazırlanan **tekil ürünler** (döner, ayran, patates) ve başka ürünlerden oluşan **menüler**. Bir menü tekil ürünleri ve başka menüleri bileşen olarak içerebilir. Örneğin "Aile Menüsü", iki "Döner Menü" ile bir büyük ayrandan oluşabilir. Böylece ürünler bir ağaç oluşturur. Menünün fiyatı, bileşenlerin tek tek fiyatlarının toplamından yüksek olamaz; menü bir indirim paketidir.

Ürünlere **seçenek grupları** bağlanır. Örnekler: "Boyut" (tam 1 seçim), "Sos" (0–2 seçim), "Ekstra malzeme" (0–3 seçim). Her grubun **seçenekleri** vardır ve bir seçenek ürünün fiyatına ek ücret getirebilir. Aynı seçenek grubu birden çok üründe kullanılabilir.

**Müşteri** platforma e-posta adresiyle kaydolur. Birden çok telefon numarası ve "Ev", "İş" gibi birden çok **adres** kaydedebilir. Her adres bir mahalleye bağlıdır. Müşteri bir **sipariş** verdiğinde siparişin tek bir restorana ve müşterinin kendi adreslerinden birine ait olması gerekir. Siparişin her **sipariş kalemi** bir ürün, miktar ve o anki birim fiyatı taşır. Kalemde seçilen seçenekler de sipariş anındaki ek fiyatlarıyla saklanır. Böylece restoran fiyatları sonradan değişse de eski siparişlerin tutarı bozulmaz.

Restoran siparişi hazırlar ve bir **kurye** siparişi teslim eder. Sipariş teslim edildikten sonra müşteri 7 gün içinde siparişe bir kez **değerlendirme** yapabilir. Değerlendirmede 1–5 arası bir puan ve isteğe bağlı bir yorum bulunur.

Raporlama ihtiyaçları (M5) şunlardır: restoran ve mahalle bazında ciro, en çok satan ürünler, müşteri tutma oranı, saatlik sipariş yoğunluğu. Uygulama katmanı (M4) ise sipariş verme, menü yönetimi ve değerlendirme gibi kullanım durumlarını gösterecektir.

## 2. İş kuralları

İK-01 – İK-05, yönergedeki S4 zorunlu kurallarıdır ve aynen alınmıştır. Hoca varyasyon kurallarını henüz atamadı; atadığında İK-19 ve İK-20 olarak eklenecekler. Mekanizma sütunu taslaktır ve K2'de kesinleşecektir. Kesin hâli kural izlenebilirlik tablosuna (`docs/kural_izlenebilirlik.md`) aktarılacaktır.

| İK | Kural | Planlanan mekanizma (taslak) |
|---|---|---|
| İK-01 | Menüler başka ürünlerden oluşur ve bir menü başka bir menüyü içerebilir (ürün ağacı); menü fiyatı, bileşenlerinin ayrı ayrı fiyatları toplamını aşamaz. | `menu_icerik` tablosu (öz-ilişki); fiyat denetimi: tetikleyici + `WITH RECURSIVE` |
| İK-02 | Bir seçenek grubunda en az ve en çok seçim sayısı tanımlıdır (ör. "sos: 0–2", "boyut: tam 1"). | En çok: `kalem_secenek` için BEFORE INSERT tetikleyici. En az: sipariş onay yordamı (MariaDB'de ertelenebilir kısıt yok) |
| İK-03 | Restoran yalnız çalışma saatlerinde ve teslimat bölgesindeki mahallelere sipariş alır; sipariş tutarı asgari sepet tutarının altında olamaz. | Sipariş onay yordamı + tetikleyici |
| İK-04 | Ürün fiyatı değişse de geçmiş siparişler sipariş anındaki fiyatla saklanır. | `siparis_kalemi.birim_fiyat` ve `kalem_secenek.ek_fiyat_anlik` sütunları, BEFORE INSERT tetikleyiciyle doldurulur |
| İK-05 | Değerlendirmeyi yalnız teslim edilmiş siparişin sahibi, teslimden sonraki 7 gün içinde ve bir kez yapabilir. | `UNIQUE(siparis_id)` + BEFORE INSERT tetikleyici (durum ve 7 gün denetimi) |
| İK-06 | Her ürün tek bir restorana aittir; bir restoranda aynı adlı iki ürün olamaz. | `FK urun → restoran`, `UNIQUE(restoran_id, ad)` |
| İK-07 | Ürün ağacında döngü olamaz: bir menü kendisini doğrudan ya da dolaylı olarak içeremez. Yalnız menü türündeki ürünlerin bileşeni olabilir. | Tetikleyici + `WITH RECURSIVE … CYCLE` |
| İK-08 | Ürün fiyatı, seçenek ek fiyatı ve teslimat ücreti negatif olamaz; menü bileşen miktarı ve sipariş kalemi miktarı en az 1'dir. | `CHECK` |
| İK-09 | Bir seçenek grubunda 0 ≤ en az ≤ en çok olmalıdır; en çok, gruptaki seçenek sayısını aşamaz. | Çok sütunlu `CHECK` + tetikleyici |
| İK-10 | Bir sipariş tek bir restorandan verilir; sipariş kalemindeki ürün o restorana ait olmalıdır. | Bileşik FK: `siparis_kalemi(restoran_id, urun_id) → urun(restoran_id, urun_id)` |
| İK-11 | Bir kalemde seçilen seçenek, o ürüne bağlı bir seçenek grubuna ait olmalıdır. | Tetikleyici |
| İK-12 | Teslim zamanı sipariş zamanından önce olamaz. | Çok sütunlu `CHECK (teslim_zamani > siparis_zamani)` |
| İK-13 | "Yolda" ya da "teslim edildi" durumundaki siparişin bir kuryesi olmalıdır. | Çok sütunlu `CHECK (durum, kurye_id)` |
| İK-14 | Müşterinin e-posta adresi platformda tekildir. | `UNIQUE(eposta)` |
| İK-15 | Değerlendirme puanı 1 ile 5 arasında bir tam sayıdır. | `CHECK` |
| İK-16 | Sipariş toplam tutarı, kalemlerin tutarlarıyla seçeneklerin ek fiyatlarının toplamına eşittir. | Bilinçli denormalizasyon (saklanan toplam); tutarlılık tetikleyiciyle korunur |
| İK-17 | Siparişin teslim adresi, siparişi veren müşterinin kayıtlı adreslerinden biri olmalıdır. | Bileşik FK: `siparis(musteri_id, adres_id) → adres(musteri_id, adres_id)` |
| İK-18 | Bir restoranın her gün için en çok bir çalışma saati kaydı vardır; açılış ve kapanış saati aynı olamaz. | Bileşik PK `(restoran_id, gun)` + `CHECK` |
| İK-19 | *Varyasyon kuralı 1: hoca atadığında eklenecek.* | — |
| İK-20 | *Varyasyon kuralı 2: hoca atadığında eklenecek.* | — |

## 3. Taslak üzerine notlar (K1 geri bildiriminde sorulacak)

- **İK-03, gece yarısını geçen çalışma saatleri:** Örneğin 18:00–02:00. Bunu iki kayıtla mı yoksa `kapanis < acilis` yorumuyla mı tutacağımız henüz belli değil.
- **İK-01, fiyat kuralı ve iç içe menüler:** Bir menü başka bir menüyü içerdiğinde iç menünün kendi (indirimli) fiyatı mı yoksa bileşenlerinin fiyatı mı toplanacak? Taslakta doğrudan bileşenlerin kendi fiyatlarını topluyoruz.
- **MariaDB sınırları:** `EXCLUDE` kısıtı ve kısmi indeks yok. Koşullu benzersizlik gerekirse üretilen sütun + `UNIQUE` ya da tetikleyici kullanılacak. Kararlar karar günlüğüne yazılacak.
