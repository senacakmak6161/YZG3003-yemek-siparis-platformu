# Karar Günlüğü

Her kayıt, kararın verildiği gün yazılır ve sonradan düzenlenmez. Bir kararı değiştirmek için yeni bir kayıt eklenir.

## KG-01 · 2026-12-18 · ER/EER gösterimi
- Seçenekler: Chen + (min,max), Crow's Foot
- Seçilen: Chen + (min,max)
- Gerekçe: Derste kullanılan gösterim bu. (min,max) çifti her varlığın ilişkiye kaç kez katıldığını doğrudan okutuyor; savunmada da bu gösterimle soru soruluyor.
- Bedeli: Diyagram Crow's Foot'a göre daha çok yer kaplıyor.
- Yazan: senacakmak6161

## KG-02 · 2026-12-18 · Derinleşme modülleri
- Seçenekler: M1–M8 arasından iki modül (3 kişilik ekip)
- Seçilen: M4 (Uygulama katmanı) ve M5 (Analitik ve raporlama)
- Gerekçe: Yönergede S4 için önerilen uyumlu modüller bunlar. Sipariş verme akışı uygulama katmanında, sipariş verisi de yıldız şemada doğal olarak modellenebiliyor.
- Bedeli: MariaDB'de `CUBE`, `GROUPING SETS` ve somutlaştırılmış görünüm yok. M5'te bunların yerine `WITH ROLLUP`, `UNION ALL` ve yenileme yordamıyla güncellenen özet tablolar kullanılacak.
- Yazan: senacakmak6161

## KG-03 · 2026-12-18 · Ürün ağacının modellenmesi
- Seçenekler: (a) ayrı MENU ve URUN tabloları ile iki ayrı ilişki, (b) URUN üzerinde öz-ilişki (ICERIR) ve TEKIL_URUN/MENU uzmanlaşması
- Seçilen: (b)
- Gerekçe: Menü içinde menü kuralı (İK-01) tek bir öz-ilişkiyle ve özyinelemeli sorguyla doğal olarak ifade ediliyor; sipariş kalemi de türüne bakmadan tek bir URUN'a bağlanıyor.
- Bedeli: Yalnız MENU türündeki ürünlerin bileşen içerebilmesi bildirimsel kısıtla sağlanamıyor; tetikleyici gerekiyor (İK-07).
- Yazan: senacakmak6161

## KG-04 · 2026-12-18 · Sipariş anındaki fiyatların saklanması
- Seçenekler: (a) siparişte ürün fiyatına referans vermek, (b) birim fiyatı ve seçenek ek fiyatını sipariş kalemine kopyalamak
- Seçilen: (b)
- Gerekçe: İK-04 gereği fiyat değişikliği geçmiş siparişleri etkilememeli.
- Bedeli: Veri tekrarı oluşuyor. Bu, sipariş anının fotoğrafı olduğu için bilinçli bir tercih; normalizasyon bölümünde gerekçelendirilecek.
- Yazan: senacakmak6161

## KG-05 · 2026-12-19 · Sipariş toplam tutarının saklanması
- Seçenekler: (a) toplamı her sorguda sipariş kalemlerinden hesaplamak, (b) `siparis.toplam_tutar` sütununda saklamak
- Seçilen: (b)
- Gerekçe: ER modelinde `toplam_tutar` türetilmiş bir niteliktir (kalemlerden hesaplanır). Fiziksel tasarımda, ciro raporları ve M5 analitik sorguları her seferinde bütün kalemleri toplamasın diye tabloda saklanır.
- Bedeli: Bilinçli denormalizasyon. Kalem eklendiğinde, silindiğinde ya da değiştiğinde toplamın güncel kalması için tetikleyici gerekir (İK-16).
- Yazan: senacakmak6161

## KG-06 · 2026-12-19 · Gece yarısını geçen çalışma saatleri
- Seçenekler: (a) aralığı iki kayda bölmek (ör. pazartesi 18:00–23:59 ve salı 00:00–02:00), (b) tek kayıt tutup `kapanis < acilis` ise kapanışı ertesi güne ait saymak
- Seçilen: (b)
- Gerekçe: (a), salı günü kendi çalışma saati de olan bir restoranda aynı güne ikinci kayıt gerektirir ve İK-18'deki bileşik PK `(restoran_id, gun)` ile çelişir. (b) bir gün için tek satırı korur ve restoranın girdiği saati olduğu gibi saklar.
- Bedeli: İK-03 denetimi iki kaydı birlikte okumalı: salı 01:30'daki sipariş için hem salının hem de pazartesinin (taşan) kaydına bakılır. 24 saat açık bir restoran `acilis = kapanis` yasağı yüzünden bu modelle gösterilemez. Yorum K1 geri bildiriminde sorulacak.
- Yazan: C1H4N

## KG-07 · 2026-12-19 · İç içe menülerde fiyat denetimi (İK-01)
- Seçenekler: (a) menü fiyatını doğrudan bileşenlerin kendi satış fiyatlarının miktarla çarpılmış toplamıyla karşılaştırmak, (b) bileşenleri en alttaki tekil ürünlere kadar açıp onların toplamıyla karşılaştırmak
- Seçilen: (a)
- Gerekçe: Kuraldaki "bileşenlerinin ayrı ayrı fiyatları" ifadesi menünün doğrudan bileşenlerini anlatıyor. İç menü de aynı kurala uyduğu için kendi fiyatı, açılmış toplamından büyük olamaz; bu yüzden (a)'yı sağlayan her menü (b)'yi de sağlar, yani (a) daha sıkı bir denetimdir.
- Bedeli: (a), (b)'nin kabul edeceği bazı menüleri reddeder. Kural yalnız doğrudan bileşenlere baktığından bir fiyat değişikliği yalnız o ürünü ve onu doğrudan içeren menüleri etkiler; bu denetim için özyinelemeli sorgu gerekmez. Menü bileşenleri tek tek eklenirken ara durumlar kuralı çiğner (bileşen toplamı henüz fiyatın altındadır). Bu yüzden menü, bileşenleriyle birlikte tek transaction'da çalışan bir yordamla eklenir ve sonda denetlenir. Sonraki değişiklikler (bileşen silme, bileşen miktarını azaltma, bileşen fiyatını düşürme, menü fiyatını artırma) tetikleyiciyle denetlenir. Yorum K1 geri bildiriminde sorulacak.
- Yazan: C1H4N

## KG-08 · 2026-12-19 · Seçenek gruplarının sahipliği
- Seçenekler: (a) seçenek grupları platform geneli, bütün restoranlar arasında paylaşılır, (b) her seçenek grubu bir restorana aittir
- Seçilen: (b)
- Gerekçe: Seçeneğin ek fiyatını restoran belirler; (a)'da bir restoranın "Ekstra malzeme" fiyatı başka bir restoranın ürününe de uygulanabilirdi. (b) ile ER'e `RESTORAN – TANIMLAR – SECENEK_GRUBU` ilişkisi eklendi ve "ürüne yalnız aynı restoranın grubu bağlanır" kuralı (İK-21) bileşik FK ile bildirimsel olarak sağlanabiliyor.
- Bedeli: Aynı adlı grup ("Boyut") her restoranda ayrı ayrı tanımlanır; platform genelinde ortak seçenek analizi için gruplar ada göre eşleştirilmelidir.
- Yazan: C1H4N

## KG-09 · 2026-12-19 · Teslimat ücretinin siparişte saklanması ve sipariş tutarının bileşenleri
- Seçenekler: (a) teslimat ücretini siparişte tutmayıp her seferinde teslimat bölgesi kaydından okumak, (b) sipariş anındaki teslimat ücretini `siparis.teslimat_ucreti` sütununa kopyalamak
- Seçilen: (b). Toplam tutar = ara toplam + teslimat ücreti (İK-16); İK-03'teki asgari sepet denetimi teslimat ücreti hariç ara toplamla yapılır. Bu kayıt KG-05'teki toplam tutar tanımını genişletir: saklanan toplam artık teslimat ücretini de içerir.
- Gerekçe: (a)'da restoran teslimat ücretini değiştirdiğinde eski siparişlerin toplamı ve ciro raporları geriye dönük değişirdi. (b), İK-04'teki "sipariş anındaki fiyat" ilkesini teslimat ücretine de uygular (İK-23). Asgari sepetin ara toplamla karşılaştırılması yaygın uygulamadır: müşteri, teslimat ücretini ödeyerek asgari sepet şartını aşamaz.
- Bedeli: Teslimat ücreti iki yerde bulunur (teslimat bölgesi ve sipariş). Bu bilinçli bir tekrardır, çünkü siparişteki değer o anın fotoğrafıdır.
- Yazan: C1H4N

## KG-10 · 2026-12-19 · Sipariş durumlarının tanımı
- Seçenekler: (a) serbest metin, (b) MariaDB `ENUM` tipi, (c) `VARCHAR` + `CHECK (durum IN (…))`, (d) ayrı bir durum tablosu ve izinli geçişler tablosu
- Seçilen: (c). Değerler: `alindi`, `hazirlaniyor`, `yolda`, `teslim_edildi`, `iptal` (İK-22).
- Gerekçe: (a) geçersiz değerlere izin verir. (b) standart SQL değildir (MySQL/MariaDB sütun tipi); katı olmayan SQL kipinde geçersiz değeri sessizce boş dizgiye çevirir, sıralamayı tanımdaki konuma göre yapar ve katı kipte bile ihlali adı olan bir kısıt hatasıyla değil genel bir "veri kesildi" hatasıyla (1265) bildirir. (c) standart SQL'dir; ihlal, adlandırılmış `ck_` kısıtının hatasıyla (4025) reddedilir ve testler bu kodu bekleyebilir. (d) bu aşamada gereğinden ağırdır.
- Bedeli: İzinli geçişler (ör. `teslim_edildi → alindi` yasağı) denetlenmiyor. Durum makinesi kuralı (V3) atanırsa (d)'ye geçilecek; bu yeni bir karar kaydıyla yazılacak.
- Yazan: C1H4N

## KG-11 · 2026-12-19 · Koşullu benzersizlik: müşterinin varsayılan adresi (İK-24)
- Seçenekler: (a) `musteri.varsayilan_adres_id` FK sütunu, (b) `adres.varsayilan` bayrağı + tetikleyici, (c) `adres.varsayilan` bayrağı + üretilen sütun (varsayılansa `musteri_id`, değilse NULL) + `UNIQUE`
- Seçilen: (c)
- Gerekçe: MariaDB'de kısmi indeks ve `EXCLUDE` yok; (c) bunların karşılığıdır. `UNIQUE` birden çok NULL'a izin verdiği için yalnız varsayılan adresler çakışır. Kural bildirimsel kalır ve eşzamanlı eklemelerde de geçerlidir; (b)'deki tetikleyici, aynı anda gelen iki eklemede yarış koşuluna açıktır. (a), `adres → musteri` ve `musteri → adres` arasında döngüsel FK oluşturur: varsayılan adresin aynı müşteriye ait olması için ek bir bileşik FK gerekir ve döngü, silme sırasını ve FK eylemlerini karmaşıklaştırır. Ayrıca (c), Ç5'in zorunlu tuttuğu koşullu benzersizlik gereksinimini doğrudan karşılar.
- Bedeli: Tabloda yalnız kısıt için var olan bir sütun bulunur. Varsayılan adresi değiştirmek iki güncelleme gerektirir (eskisini kaldır, yenisini işaretle); bunların tek transaction'da yapılması gerekir. Üretilen sütunun dayandığı `adres.musteri_id` üzerindeki FK'de MariaDB bazı eylemleri (CASCADE, SET NULL) kısıtlayabilir; K2'de denenip FK eylemi kaydında (issue #12) yazılacak.
- Yazan: C1H4N

## KG-12 · 2026-12-19 · ER'deki tam katılımların sağlanması
- Seçenekler: (a) bildirimsel olarak sağlanamayan tam katılımları ER'de kısmiye ((0,N)) çevirmek, (b) tam katılımı korumak ve kayıtları birlikte ekleyen yordamlarla sağlamak
- Seçilen: Gerçek iş kuralı olanlarda (b), diğerlerinde (a). Siparişin en az bir kalemi (İK-26) ve seçenek grubunun en az bir seçeneği (İK-09) tam katılım olarak kaldı. Restoranın teslimat bölgesine (`TESLIMAT_YAPAR`) ve seçenek grubunun ürüne (`BAGLI`) katılımı (0,N) yapıldı.
- Gerekçe: Üst kayıt her zaman alt kayıtlardan önce eklendiği için "en az bir" koşulu ekleme anında hiçbir kısıtla denetlenemez; MariaDB'de ertelenebilir kısıt da yok. Kalemsiz sipariş ve seçeneksiz grup anlamsızdır, bu yüzden yordamla korunur. Yeni açılan bir restoranın teslimat bölgelerini, tanımlanan bir grubun da bağlanacağı ürünleri sonradan eklemesi olağandır; senaryo bunları zorunlu tutmaz.
- Bedeli: Tam katılım ancak veriler yordam üzerinden eklenirse korunur; tabloya doğrudan ekleme yapan bir istemci kalemsiz sipariş oluşturabilir. Bu yüzden son kalemin silinmesi tetikleyiciyle de engellenir.
- Yazan: C1H4N

## KG-13 · 2026-12-19 · Varyasyon kurallarının seçimi
- Seçenekler: V1–V12 arasından iki kural. Ders sorumlusu seçimi ekibe bıraktı.
- Seçilen: V3 (durum makinesi, İK-19) ve V10 (il → ilçe → mahalle adres hiyerarşisi, İK-20)
- Gerekçe: İkisi de S4'ün zorunlu kurallarında yok ve senaryoya doğal oturuyor: siparişin durum akışı zaten tanımlıydı (KG-10), adresler zaten mahalleye bağlıydı. V3, Ç8'deki "bildirimsel kısıtla ifade edilemeyen kural" ve "günlük tutan tetikleyici" gereksinimlerini karşılıyor; M4'te sipariş durumunu ilerletme kullanım durumu olarak gösterilecek. V10, M5'teki ilçe ve il düzeyinde ciro raporlarına temel oluyor. V8 (derin hiyerarşi), ürün ağacı (İK-01, İK-07) senaryoda zaten bulunduğu için seçilmedi. V5 (çok para birimi) ve V11 (iş günü) tek şehirde çalışan bir yemek platformuna doğal oturmuyor. V7 (eşzamanlı kapasite), seçmediğimiz M2 modülünün konusu.
- Bedeli: ER'e üç varlık (SIPARIS_DURUMU, IL, ILCE) ve beş ilişki eklendi; şema büyüyor. Durum geçişleri artık tetikleyiciye bağlı olduğundan sipariş verisi (V3__veri.sql) izinli geçiş sırasına uygun üretilmeli.
- Yazan: C1H4N

## KG-14 · 2026-12-19 · Sipariş durum makinesinin modellenmesi (KG-10'un yerini alır)
- Seçenekler: (a) KG-10'daki `CHECK (durum IN (…))` ile devam edip geçişleri tetikleyicinin içine yazmak, (b) durumları `siparis_durumu`, izinli geçişleri `durum_gecisi(eski_durum, yeni_durum)` tablosunda tutmak; geçmişi `siparis_durum_gecmisi` tablosuna yazmak
- Seçilen: (b). İzinli geçişler: `alindi → hazirlaniyor`, `hazirlaniyor → yolda`, `yolda → teslim_edildi`, `alindi → iptal`, `hazirlaniyor → iptal`, `yolda → iptal`. Yeni sipariş `alindi` durumunda başlar.
- Gerekçe: V3 durumların ve geçişlerin tabloda tanımlı olmasını istiyor; (a)'da kural kodun içine gömülü kalır ve değiştirmek için tetikleyiciyi yeniden yazmak gerekir. ER'de `SIPARIS_DURUMU` varlığı, `IZINLI_GECIS` öz-ilişkisi (eski/yeni rolleri), siparişin o anki durumu için `DURUMUNDA` ve geçmiş için `DURUM_GECMISI` (nitelik: `zaman`) ilişkileri oluştu. Geçiş çizgesinde döngü olmadığı için bir sipariş bir duruma en çok bir kez girer; geçmiş tablosunun anahtarı `(siparis_id, durum)` olabilir.
- Bedeli: Siparişin o anki durumu hem `siparis.durum` sütununda hem de geçmişin son kaydında bulunur (bilinçli tekrar; tutarlılığı aynı tetikleyici korur). İleride geri dönüşlü bir geçiş (ör. `yolda → hazirlaniyor`) eklenirse geçmiş tablosunun anahtarına zaman da eklenmeli.
- Yazan: C1H4N

## KG-15 · 2026-12-19 · Adres hiyerarşisi: il, ilçe ve mahalle
- Seçenekler: (a) `mahalle` tablosunda il ve ilçeyi metin sütunu olarak tutmak (önceki ER taslağı), (b) `il`, `ilce` ve `mahalle` ayrı tablolar, her biri bir üstüne FK ile bağlı
- Seçilen: (b)
- Gerekçe: V10 serbest metin il/ilçeyi yasaklıyor. (a)'da il ve ilçe her mahalle satırında tekrarlanır; aynı ilçe farklı yazımlarla ("Ortahisar", "ORTAHİSAR") girilebilir ve bir ilçenin adını düzeltmek için bütün mahalle satırları güncellenmelidir (güncelleme anomalisi). (b)'de ilçe düzeyinde rapor tek bir birleştirmeyle yapılır. Mahalle ve ilçe adları yalnız kendi üst birimi içinde tekildir (`UNIQUE(ilce_id, ad)`, `UNIQUE(il_id, ad)`): farklı ilçelerde aynı adlı mahalle bulunabilir.
- Bedeli: Adres gösteren her sorgu iki birleştirme daha yapar. İl ve ilçe referans verisi kurulumda (V3__veri.sql) yüklenmeli. İl ve ilçenin ilişkiye katılımı (0,N) bırakıldı (KG-12 ile aynı gerekçe).
- Yazan: C1H4N
