# Ç1 — Gereksinimler ve İş Kuralları (K1 taslağı)

**Senaryo:** S4 — Yemek sipariş platformu · **VTYS:** MariaDB 12.3 (LTS)

## 1. Senaryonun anlatımı

Platform, restoranları müşterilerle buluşturan çevrim içi bir yemek sipariş sistemidir. Her **restoran** kendi menüsünü yönetir, haftanın her günü için ayrı çalışma saatleri tanımlar ve hangi **mahallelere** teslimat yaptığını belirler. Restoranın her teslimat mahallesi için ayrı bir teslimat ücreti ve tahmini teslim süresi olabilir. Restoran, sipariş için bir asgari sepet tutarı da belirler.

Restoran her gün için tek bir açılış–kapanış aralığı tanımlar; teslimat bölgelerini ve ürünlerini daha sonra ekleyebilir. Kapanış saati açılış saatinden küçükse restoran gece yarısını geçerek ertesi gün o saate kadar açık sayılır. Örneğin pazartesi için girilen 18:00–02:00 aralığı, salı 01:30'da verilen siparişi de kapsar (KG-06).

Restoranın sattığı her şey bir **üründür**. Ürünler iki türdendir ve her ürün bu türlerden tam olarak birine girer: tek başına hazırlanan **tekil ürünler** (döner, ayran, patates) ve başka ürünlerden oluşan **menüler**. Tekil ürünün porsiyon gramajı, menünün kaç kişilik olduğu ayrıca tutulur. Bir menü tekil ürünleri ve başka menüleri bileşen olarak, her birinden belirli bir miktarda içerebilir. Örneğin "Aile Menüsü", iki "Döner Menü" ile bir büyük ayrandan oluşabilir. Böylece ürünler bir ağaç oluşturur. Aynı ürün birden çok menünün bileşeni olabildiği için bu yapı, kesin konuşursak yönlü döngüsüz bir çizgedir: bir menü kendisini doğrudan ya da dolaylı olarak içeremez. Menü bir indirim paketidir: menünün fiyatı, doğrudan bileşenlerinin fiyat × miktar toplamını aşamaz. İç içe bir menüde iç menünün kendi satış fiyatı kullanılır (KG-07).

Restoran ürünlerine **seçenek grupları** bağlar. Örnekler: "Boyut" (tam 1 seçim), "Sos" (0–2 seçim), "Ekstra malzeme" (0–3 seçim). Seçenek grupları restorana aittir: her restoran kendi gruplarını tanımlar ve yalnız kendi ürünlerine bağlar. Aynı grup restoranın birden çok ürününde kullanılabilir; örneğin "Sos" grubu hem dönere hem hamburgere bağlanabilir (KG-08). Her grubun **seçenekleri** vardır ve bir seçenek ürünün fiyatına ek ücret getirebilir.

**Müşteri** platforma e-posta adresiyle kaydolur. Birden çok telefon numarası ve "Ev", "İş" gibi birden çok **adres** kaydedebilir. Her adres bir mahalleye bağlıdır. Müşteri adreslerinden birini varsayılan adres olarak işaretleyebilir; bir müşterinin en çok bir varsayılan adresi olur (KG-11).

Müşteri bir **sipariş** verdiğinde siparişin tek bir restorana ve müşterinin kendi adreslerinden birine ait olması gerekir. Bir sipariş en az bir kalem içerir. Siparişin her **sipariş kalemi** bir ürün, miktar ve o anki birim fiyatı taşır. Kalemde seçilen seçenekler de sipariş anındaki ek fiyatlarıyla saklanır. Teslimat ücreti de siparişin verildiği andaki değeriyle siparişe kopyalanır. Böylece restoran fiyatları ya da teslimat ücretleri sonradan değişse de eski siparişlerin tutarı bozulmaz.

Sipariş tutarı iki parçadan oluşur. **Ara toplam**, her kalem için miktar × (birim fiyat + seçilen seçeneklerin ek fiyatları) değerlerinin toplamıdır. **Toplam tutar** ise ara toplam ile teslimat ücretinin toplamıdır ve hızlı raporlama için siparişte saklanır (KG-05). Asgari sepet tutarı, teslimat ücreti hariç ara toplamla karşılaştırılır (KG-09).

Sipariş sırasıyla şu durumlardan geçer: alındı (`alindi`), hazırlanıyor (`hazirlaniyor`), yolda (`yolda`), teslim edildi (`teslim_edildi`). Teslim edilmemiş bir sipariş iptal edilebilir (`iptal`). Restoran siparişi hazırlar; sipariş yola çıkarken bir **kurye** atanır ve kurye siparişi teslim eder. Teslim zamanı yalnız teslim edilmiş siparişte doludur (KG-10).

Sipariş teslim edildikten sonra müşteri 7 gün içinde siparişe bir kez **değerlendirme** yapabilir. Değerlendirmede 1–5 arası bir puan ve isteğe bağlı bir yorum bulunur.

Raporlama ihtiyaçları (M5) şunlardır: restoran ve mahalle bazında ciro, en çok satan ürünler, müşteri tutma oranı, saatlik sipariş yoğunluğu. Uygulama katmanı (M4) ise sipariş verme, menü yönetimi ve değerlendirme gibi kullanım durumlarını gösterecektir.

## 2. İş kuralları

İK-01 – İK-05, yönergedeki S4 zorunlu kurallarıdır ve aynen alınmıştır. İK-06 – İK-18 ve İK-21 – İK-26 ekip kurallarıdır; İK-21 – İK-26, 19.12.2026'daki K1 gözden geçirmesinde eklendi. İK-19 ve İK-20 varyasyon kurallarına ayrılmıştır; ders sorumlusu kuralları atadığında eklenecektir (issue #7). Mekanizma sütunu taslaktır ve K2'de kesinleşecektir. Kesin hâli kural izlenebilirlik tablosuna (`docs/kural_izlenebilirlik.md`) aktarılacaktır.

| İK | Kural | Planlanan mekanizma (taslak) |
|---|---|---|
| İK-01 | Menüler başka ürünlerden oluşur ve bir menü başka bir menüyü içerebilir (ürün ağacı); menü fiyatı, bileşenlerinin ayrı ayrı fiyatları toplamını aşamaz. | `menu_icerik` tablosu (öz-ilişki). Fiyat denetimi: menü fiyatı ≤ Σ (doğrudan bileşen fiyatı × miktar) (KG-07). Yeni menü, bileşenleriyle birlikte tek transaction'da çalışan bir yordamla eklenir ve sonda denetlenir. Sonraki değişiklikler (bileşen silme, bileşen miktarını azaltma, bileşen fiyatını düşürme, menü fiyatını artırma) tetikleyiciyle denetlenir; yalnız değişen ürünü doğrudan içeren menülere bakılır |
| İK-02 | Bir seçenek grubunda en az ve en çok seçim sayısı tanımlıdır (ör. "sos: 0–2", "boyut: tam 1"). | En çok: `kalem_secenek` için BEFORE INSERT tetikleyici. En az: sipariş onay yordamı (MariaDB'de ertelenebilir kısıt yok) |
| İK-03 | Restoran yalnız çalışma saatlerinde ve teslimat bölgesindeki mahallelere sipariş alır; sipariş tutarı asgari sepet tutarının altında olamaz. | Sipariş onay yordamı + tetikleyici. Gece yarısını geçen saatler İK-18'deki yoruma göre denetlenir (KG-06); asgari sepet, teslimat ücreti hariç ara toplamla karşılaştırılır (KG-09) |
| İK-04 | Ürün fiyatı değişse de geçmiş siparişler sipariş anındaki fiyatla saklanır. | `siparis_kalemi.birim_fiyat` ve `kalem_secenek.ek_fiyat_anlik` sütunları, BEFORE INSERT tetikleyiciyle doldurulur |
| İK-05 | Değerlendirmeyi yalnız teslim edilmiş siparişin sahibi, teslimden sonraki 7 gün içinde ve bir kez yapabilir. | `UNIQUE(siparis_id)` + BEFORE INSERT tetikleyici (durum ve 7 gün denetimi). Değerlendirme yalnız siparişe bağlı olduğundan sahibi siparişin müşterisidir |
| İK-06 | Her ürün tek bir restorana aittir; bir restoranda aynı adlı iki ürün olamaz. | `FK urun → restoran`, `UNIQUE(restoran_id, ad)` |
| İK-07 | Ürün ağacında döngü olamaz: bir menü kendisini doğrudan ya da dolaylı olarak içeremez. Yalnız menü türündeki ürünlerin bileşeni olabilir. | `CHECK (menu_id <> bilesen_id)` (doğrudan kendini içerme) + BEFORE INSERT tetikleyici: menüye yeni bileşenden `WITH RECURSIVE` ile ulaşılabiliyorsa ekleme reddedilir; menü türü denetimi aynı tetikleyicide |
| İK-08 | Ürün fiyatı, seçenek ek fiyatı, teslimat ücreti ve asgari sepet tutarı negatif olamaz; menü bileşen miktarı, sipariş kalemi miktarı, tahmini teslim süresi, porsiyon gramajı ve menünün kişi sayısı en az 1'dir. | `CHECK` (sipariş anında kopyalanan fiyat sütunları dahil) |
| İK-09 | Bir seçenek grubunda 0 ≤ en az ≤ en çok ve en çok ≥ 1 olmalıdır; her grupta en az bir seçenek bulunur ve en çok, gruptaki seçenek sayısını aşamaz. | Çok sütunlu `CHECK (en_az >= 0 AND en_az <= en_cok AND en_cok >= 1)`. Seçenek sayısı: grup, seçenekleriyle birlikte tek transaction'da çalışan bir yordamla eklenir; seçenek silinince ve grup güncellenince tetikleyici |
| İK-10 | Bir sipariş tek bir restorandan verilir; sipariş kalemindeki ürün o restorana ait olmalıdır. | Bileşik FK'ler: `siparis_kalemi(siparis_id, restoran_id) → siparis(siparis_id, restoran_id)` ve `siparis_kalemi(restoran_id, urun_id) → urun(restoran_id, urun_id)` |
| İK-11 | Bir kalemde seçilen seçenek, o ürüne bağlı bir seçenek grubuna ait olmalıdır. | Tetikleyici |
| İK-12 | Teslim zamanı, sipariş zamanından sonra olmalıdır. | Çok sütunlu `CHECK (teslim_zamani > siparis_zamani)`; teslim zamanı boşsa (NULL) denetim geçer, boş olup olmadığı İK-22 ile denetlenir |
| İK-13 | "Yolda" ya da "teslim edildi" durumundaki siparişin bir kuryesi olmalıdır. | Çok sütunlu `CHECK (durum, kurye_id)` |
| İK-14 | Müşterinin e-posta adresi platformda tekildir. | `UNIQUE(eposta)`. Türkçe harmanlamada I/ı ve İ/i farklı katlandığından ("INFO" ≠ "info") e-posta küçük harfe çevrilerek ve Türkçe olmayan bir harmanlamayla saklanır; kesin hâli K2'de |
| İK-15 | Değerlendirme puanı 1 ile 5 arasında bir tam sayıdır. | `CHECK` |
| İK-16 | Siparişin toplam tutarı, ara toplam ile teslimat ücretinin toplamıdır; ara toplam, her kalem için miktar × (birim fiyat + seçilen seçeneklerin ek fiyatları) değerlerinin toplamıdır. | Bilinçli denormalizasyon (saklanan toplam, KG-05 ve KG-09); kalem, seçenek ve teslimat ücreti değişikliklerinde tutarlılık tetikleyiciyle korunur |
| İK-17 | Siparişin teslim adresi, siparişi veren müşterinin kayıtlı adreslerinden biri olmalıdır. | Bileşik FK: `siparis(musteri_id, adres_id) → adres(musteri_id, adres_id)` |
| İK-18 | Bir restoranın her gün için en çok bir çalışma saati kaydı vardır; açılış ve kapanış saati aynı olamaz. Kapanış saati açılıştan küçükse restoran ertesi gün o saate kadar açıktır. | Bileşik PK `(restoran_id, gun)` + `CHECK (acilis <> kapanis)`; gece yarısı yorumu İK-03 yordamında kullanılır (KG-06) |
| İK-19 | *Varyasyon kuralı 1: ders sorumlusu atadığında eklenecek (issue #7).* | — |
| İK-20 | *Varyasyon kuralı 2: ders sorumlusu atadığında eklenecek (issue #7).* | — |
| İK-21 | Seçenek grupları restorana aittir; bir ürüne yalnız aynı restoranın seçenek grupları bağlanabilir. | `FK secenek_grubu → restoran`; bileşik FK'ler: `urun_secenek_grubu(restoran_id, urun_id) → urun` ve `urun_secenek_grubu(restoran_id, grup_id) → secenek_grubu` (KG-08) |
| İK-22 | Sipariş durumu yalnız `alindi`, `hazirlaniyor`, `yolda`, `teslim_edildi` ya da `iptal` olabilir; teslim zamanı yalnız ve ancak "teslim edildi" durumundaki siparişte doludur. | `CHECK (durum IN (…))` + çok sütunlu `CHECK (durum, teslim_zamani)` (KG-10) |
| İK-23 | Teslimat ücreti siparişin verildiği andaki değeriyle siparişte saklanır; restoran teslimat ücretini sonradan değiştirse de eski siparişin ücreti değişmez. | `siparis.teslimat_ucreti` sütunu, BEFORE INSERT tetikleyiciyle teslimat bölgesi kaydından doldurulur (KG-09) |
| İK-24 | Bir müşterinin en çok bir varsayılan adresi olabilir. | Koşullu benzersizlik: üretilen sütun (varsayılan adreste `musteri_id`, değilse NULL) + `UNIQUE` (KG-11) |
| İK-25 | Her ürün ya tekil ürün ya da menüdür; ikisi birden olamaz ve türü belirsiz ürün olamaz. | `urun.tur NOT NULL` + `CHECK (tur IN ('tekil', 'menu'))`; alt sınıf tablolarının eşlemesi Ç3'te kesinleşecek (issue #9) |
| İK-26 | Bir sipariş en az bir kalem içerir. | Sipariş, kalemleriyle birlikte tek transaction'da çalışan sipariş onay yordamıyla eklenir; son kalem silinmek istenirse tetikleyici reddeder (MariaDB'de ertelenebilir kısıt yok) |

## 3. Taslak üzerine notlar (K1 geri bildiriminde sorulacak)

- **İK-03 ve İK-18, gece yarısını geçen çalışma saatleri:** Örneğin 18:00–02:00. Yorumumuz: tek kayıt tutulur, `kapanis < acilis` ise kapanış ertesi güne aittir (KG-06). Bu yorumun uygun olup olmadığı sorulacak.
- **İK-01, fiyat kuralı ve iç içe menüler:** Bir menü başka bir menüyü içerdiğinde iç menünün kendi (indirimli) satış fiyatını kullanıyoruz (KG-07). İç menü de aynı kurala uyduğu için bu denetim, bileşenleri en alt düzeye kadar açarak yapılan denetimden daha sıkıdır; açılmış denetimin kabul edeceği bazı menüleri reddeder. Bu yorumun uygun olup olmadığı sorulacak.
- **Sipariş durum geçişleri:** İK-22 yalnız geçerli durum değerlerini denetler; izinli geçişlerin (ör. `teslim_edildi → alindi` yasağı) denetimi bu taslakta kapsam dışıdır (KG-10).
- **MariaDB sınırları:** `EXCLUDE` kısıtı ve kısmi indeks yok. İK-24'teki koşullu benzersizlik üretilen sütun + `UNIQUE` ile sağlanacak (KG-11). Ertelenebilir kısıt da yok; bu yüzden ER'deki tam katılımlar (siparişin en az bir kalemi, grubun en az bir seçeneği) ve İK-02'nin "en az" denetimi, kayıtları birlikte ekleyen yordamlarda yapılacak. Saat dilimli zaman tipi (`timestamptz`) karşılığı ve FK eylemleri K2'de karar günlüğüne yazılacak (issue #12).
