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

## KG-16 · 2026-12-23 · URUN uzmanlaşmasının tablolara eşlenmesi
- Seçenekler: (a) `urun`, `tekil_urun` ve `menu` için ayrı tablolar, (b) yalnız alt sınıf tabloları, (c) `tur` sütunlu tek `urun` tablosu, (d) her alt sınıf için bayrak sütunu
- Seçilen: (c)
- Gerekçe: Uzmanlaşma tam ve ayrık; tek değerli, `NOT NULL` bir `tur` sütunu bunu doğrudan ifade ediyor (İK-25). Alt sınıfların yalnız birer niteliği var. (a)'da alt tabloda satırı olmayan ürün bildirimsel olarak engellenemez. (b)'de sipariş kalemi ve menü içeriği tek FK ile "herhangi bir ürüne" bağlanamaz. (d) örtüşen uzmanlaşma içindir.
- Bedeli: Her satırda `porsiyon_gram` ya da `kisi_sayisi` NULL'dır. Doğru sütunun dolu olmasını `ck_urun_alt_sinif` sağlar; yeni bir alt sınıf eklenirse iki CHECK de değişmelidir.
- Yazan: C1H4N

## KG-17 · 2026-12-23 · Aynı restoran ve menü türü kurallarının bileşik FK ile sağlanması
- Seçenekler: (a) tek sütunlu FK'ler + tetikleyici, (b) kuralın gerektirdiği sütunu alt tabloya da koyup bileşik FK kurmak
- Seçilen: (b). `siparis_kalemi`, `urun_secenek_grubu` ve `menu_icerik` tablolarında `restoran_id`; `menu_icerik` tablosunda ayrıca `menu_tur` (CHECK ile hep `'menu'`) bulunur.
- Gerekçe: Bildirimsel kısıt eşzamanlı işlemlerde de geçerlidir ve üst kayıt değişirken de korur: bileşeni olan bir menü tekil ürüne çevrilemez (1451). KG-03'te "yalnız MENU bileşen içerebilir" kuralının tetikleyici gerektirdiği yazılmıştı; `menu_tur` sütunuyla buna gerek kalmadı. İK-07'nin yalnız dolaylı döngü denetimi tetikleyicide kalıyor. Şema yazılırken bir menünün başka restoranın ürününü içermesini hiçbir kuralın yasaklamadığı görüldü; İK-27 eklendi.
- Bedeli: Bu sütunlar anahtarın bir parçasına bağlıdır, tablolar 2NF'yi bilinçli olarak bozar; Ç4'te gerekçelendirilecek. Tekrar tutarsızlaşamaz, çünkü FK değeri üst kayıttakiyle aynı olmaya zorlar. Hedef sütunlar için ek `UNIQUE` indeksleri gerekir. Ekleme yapan `restoran_id` değerini de vermelidir.
- Yazan: C1H4N

## KG-18 · 2026-12-23 · Zamanların saat dilimi bilgisiyle tutulması
- Seçenekler: (a) `DATETIME`, (b) `DATETIME` + ayrı saat dilimi sütunu, (c) `TIMESTAMP`
- Seçilen: (c). `siparis_zamani`, `teslim_zamani`, `siparis_durum_gecmisi.zaman` ve `degerlendirme.zaman` için.
- Gerekçe: MariaDB'de `timestamptz` yok. `TIMESTAMP` girilen değeri oturumun saat diliminden UTC'ye çevirip saklar, okurken oturumun saat dilimine çevirir; PostgreSQL'deki `timestamptz` gibi davranır. Denendi: +03:00 oturumunda yazılan 01:30, +00:00 oturumunda 22:30 (önceki gün) okunuyor; `DATETIME` iki oturumda da 01:30 gösteriyor. Çalışma saatleri (`TIME`) bir an değil, restoranın yerel saatidir; saat dilimi taşımaz.
- Bedeli: Oturumun saat dilimi doğru olmalıdır. Yerel saatle zaman yazan ya da çalışma saatiyle karşılaştıran betik ve uygulama (V3, testler, İK-03 yordamı, M4) önce `SET time_zone = '+03:00'` çalıştırmalıdır. `'Europe/Istanbul'` adı, saat dilimi tabloları yüklü olmayan boş kurulumda 1298 hatası verir.
- Yazan: C1H4N

## KG-19 · 2026-12-23 · Harmanlama
- Seçenekler: (a) veritabanının varsayılan harmanlamasına güvenmek, (b) harmanlamayı her tabloda açıkça yazmak
- Seçilen: (b). Metinler `utf8mb4_turkish_ci`; `eposta` `ascii_general_ci`; `durum` ve `tur` kodları `ascii_nopad_bin`.
- Gerekçe: MariaDB 12.3'ün varsayılanı `utf8mb4_uca1400_ai_ci`'dir; veritabanı README'dekinden farklı açılırsa sıralama ve benzersizlik değişirdi. (b) ile latin1 varsayılanlı bir veritabanında da aynı şema kuruldu. Türkçe harmanlamada "INFO" ile "info" farklıdır, bu yüzden e-posta için kullanılamaz (İK-14); `ascii_general_ci` ikisini eşit sayar. K1'de düşünülen küçük harfe çevirmeye gerek kalmadı.
- Bedeli: Türkçe karakterli e-posta kabul edilmez (1366). Kodlar büyük/küçük harfe ve sondaki boşluğa duyarlıdır: `'ALINDI'` ve `'yolda '` reddedilir. `ascii_bin` ile `'yolda '` CHECK ve FK'den geçip boşluklu saklanıyordu (denendi).
- Yazan: C1H4N

## KG-20 · 2026-12-23 · FK'lerin ON DELETE eylemleri
- Seçenekler: her FK için RESTRICT, CASCADE ya da SET NULL
- Seçilen: Alt kayıt üst kaydın parçasıysa ve tek başına anlamı yoksa CASCADE, diğerlerinde RESTRICT. SET NULL kullanılmadı.
- Gerekçe (CASCADE, 10 FK):
  - `fk_calisma_saati_restoran`, `fk_teslimat_bolgesi_restoran`: restoranın tanım bilgileri. Ürünü ya da siparişi olan restoran zaten silinemez.
  - `fk_menu_icerik_menu`: menü silinince içerik listesi de silinir. `fk_urun_secenek_grubu_urun`: ürünün grup bağları.
  - `fk_secenek_grup`: seçenek yalnız grubunun içinde anlamlıdır.
  - `fk_musteri_telefon_musteri`, `fk_adres_musteri`: müşterinin iletişim bilgileri. Siparişi olan müşteri zaten silinemez.
  - `fk_siparis_kalemi_siparis` (zayıf varlık), `fk_kalem_secenek_kalem`, `fk_siparis_durum_gecmisi_siparis`: siparişin parçaları.
- Gerekçe (RESTRICT, 19 FK):
  - Satış geçmişi korunur: `fk_siparis_musteri`, `fk_siparis_adres`, `fk_siparis_restoran`, `fk_siparis_kurye`, `fk_siparis_kalemi_urun`, `fk_kalem_secenek_secenek`, `fk_degerlendirme_siparis`.
  - Kullanılan referans kaydı silinmez: `fk_ilce_il`, `fk_mahalle_ilce`, `fk_adres_mahalle`, `fk_teslimat_bolgesi_mahalle`, `fk_siparis_durum`, `fk_siparis_durum_gecmisi_durum`, `fk_durum_gecisi_eski`, `fk_durum_gecisi_yeni`.
  - Restoranın kataloğu yanlışlıkla topluca silinmez: `fk_urun_restoran`, `fk_secenek_grubu_restoran`.
  - `fk_menu_icerik_bilesen`: bileşen sessizce silinirse menünün içeriği ve fiyat kuralı (İK-01) bozulur. `fk_urun_secenek_grubu_grup`: ürünlere bağlı grup önce ürünlerden çıkarılmalıdır.
- SET NULL neden yok: NULL alabilen tek FK `siparis.kurye_id`. Kurye silinince NULL yapmak "yolda" siparişi kuryesiz bırakır, İK-13'ü çiğnerdi. MariaDB de `ck_siparis_kurye` içinde geçen bir sütunda SET NULL'a izin vermiyor (1901, denendi).
- Bedeli: Satılmış ürün ve seçenek, sipariş vermiş müşteri, siparişte kullanılmış adres, sipariş taşımış kurye ve siparişi olan restoran silinemez. CASCADE ile silinen satırlarda MariaDB tetikleyici çalıştırmaz; V5'teki silme tetikleyicileri yalnız doğrudan silmede devreye girer. Sipariş silinirken istenen de budur: "son kalem silinemez" kuralı (İK-26) siparişin tamamının silinmesini engellemez.
- Yazan: C1H4N

## KG-21 · 2026-12-23 · FK'lerin ON UPDATE eylemi
- Seçenekler: (a) CASCADE, (b) RESTRICT
- Seçilen: (b), 29 FK'nin hepsinde
- Gerekçe: Üst anahtarlar anlam taşımayan otomatik artan sayılar ya da sabit durum kodlarıdır, değişmeleri için neden yoktur; değişiklik denemesi hatadır. Bileşik FK'lerde RESTRICT ayrıca kural korur: satılmış bir ürün başka restorana taşınamaz, bileşeni olan menünün türü değiştirilemez.
- Bedeli: Durum kodunu yeniden adlandırmak elle göç gerektirir (yeni kod ekle, siparişleri güncelle, eskisini sil). KG-11'de sorulan kısıtlama denendi: `adres.musteri_id` FK'sinde ON DELETE CASCADE çalışıyor. ON UPDATE CASCADE, üretilen sütun `STORED` ise reddediliyor (1901), `VIRTUAL` ise kabul ediliyor. Sütun `VIRTUAL` yapıldı.
- Yazan: C1H4N

## KG-22 · 2026-12-23 · Birincil anahtar adları
- Seçenekler: (a) `pk_` adını yazmamak, (b) `CONSTRAINT pk_<tablo> PRIMARY KEY` yazmak
- Seçilen: (b)
- Gerekçe: Yönerge kısıt adlarında `pk_` önekini istiyor. MariaDB bu adı kabul ediyor, ama saklamıyor: birincil anahtar her zaman `PRIMARY` adını alıyor (denendi).
- Bedeli: 1062 hata iletisinde `pk_calisma_saati` yerine `PRIMARY` görünür; testler ada değil hata koduna bakmalıdır.
- Yazan: C1H4N

## KG-23 · 2026-12-23 · Durum ve geçiş satırlarının V2'de yüklenmesi
- Seçenekler: (a) örnek veriyle birlikte V3'te, (b) kısıtlarla birlikte V2'de
- Seçilen: (b)
- Gerekçe: `siparis_durumu` ve `durum_gecisi` satırları örnek veri değil, İK-19 ve İK-22'nin tanımıdır. `siparis.durum` sütununun varsayılanı `'alindi'` bu satır olmadan FK hatası verir. Örnek veri olmadan kurulan şema da kuralları doğru uygular.
- Bedeli: V3 bu iki tabloya satır eklememelidir (eklerse 1062).
- Yazan: C1H4N

## KG-24 · 2026-12-23 · Siparişte kullanılmış adresin mahallesi
- Seçenekler: (a) adresin serbestçe değişmesine izin vermek, (b) mahalleyi siparişe kopyalamak, (c) siparişte kullanılmış adresin mahallesinin değişmesini reddetmek
- Seçilen: (c), V5'te BEFORE UPDATE tetikleyicisi `trg_adres_bu_mahalle` (İK-28, 45028)
- Gerekçe: (a)'da müşteri adresinin mahallesini değiştirince eski siparişlerin cirosu da yeni mahalleye ve ilçeye kayar (denendi); İK-20'deki ilçe raporu ve M5 bozulur. (b), her siparişte adresten türetilebilen bir sütunu daha tekrarlar. Taşınan müşteri için doğal işlem yeni bir adres kaydı eklemektir.
- Bedeli: Kural V5'e kadar korunmaz. Siparişte kullanılmış adreste yanlış girilen mahalle düzeltilemez, yeni adres eklenmelidir.
- Yazan: C1H4N

## KG-25 · 2026-12-23 · KG-06 ve KG-07 yorumlarının kesinleşmesi
- Seçenekler: (a) yorumları ders sorumlusuna sorup cevabı beklemek, (b) ekip olarak kesinleştirmek
- Seçilen: (b). KG-06 (gece yarısını geçen saatte tek kayıt, `kapanis < acilis` ise kapanış ertesi gündür) ve KG-07 (iç içe menüde iç menünün kendi satış fiyatı) olduğu gibi geçerlidir; iki kayıttaki "K1 geri bildiriminde sorulacak" notu bu kayıtla kapanır.
- Gerekçe: İki yorum da kural metniyle uyumlu ve gerekçeleri yazılı. KG-07'deki yorum, bileşenleri en alta kadar açan yorumdan daha sıkıdır; KG-06, İK-18'deki "günde tek kayıt" kuralını korur. Cevap beklemek V5'teki İK-01 ve İK-03 yordamlarını geciktirirdi.
- Bedeli: Savunmada farklı bir yorum istenirse değişiklik yeni bir V dosyasıyla yapılır ve testler yeniden çalıştırılır. 24 saat açık restoran gösterilemez (`acilis <> kapanis`); gerekirse 00:00–23:59:59 girilir. Senaryomuzda böyle bir restoran yoktur.
- Yazan: senacakmak6161

## KG-26 · 2026-12-23 · İş kurallarının veritabanında ve uygulamada sağlanması (M4)
- Seçenekler: (a) kuralları uygulamada denetlemek, (b) kuralları veritabanında sağlamak, uygulamanın yalnız reddi Türkçe iletiye çevirmesi, (c) her kuralı iki yerde de denetlemek
- Seçilen: (b), üç istisnayla:
  - İK-05'in "yalnız siparişin sahibi değerlendirebilir" kısmı uygulamadadır: veritabanı, uygulamada hangi müşterinin oturum açtığını bilmez. Puan aralığı, tek değerlendirme ve 7 gün kuralı veritabanındadır.
  - İK-03'ün teslimat bölgesi kısmı, sipariş eklenirken teslimat ücreti bölgeden okunduğu için uygulamada erkenden reddedilir; aynı kural V5'te tetikleyiciyle veritabanında da vardır.
  - İK-26'nın "en az bir kalem" kısmı, kullanıcı hiç ürün seçmezse uygulamada reddedilir; veritabanında da sipariş onay yordamıyla sağlanır (V5).
- Gerekçe: Veritabanı tek doğruluk kaynağıdır. Kurallar `mariadb` istemcisinden, M5 yüklemesinden ya da ileride yazılacak başka bir uygulamadan gelen verilere de uygulanır. Uygulama ile veritabanının kuralları birbirinden ayrışamaz. Fiyatlar kullanıcıdan alınmaz, sipariş anında veritabanından kopyalanır (İK-04, İK-23).
- Bedeli: Kullanıcı hatayı veriyi gönderdikten sonra öğrenir. `hatalar.py` iletileri kısıt adlarına göre seçer; bir kısıt yeniden adlandırılırsa eşleme tablosu da güncellenmelidir.
- Yazan: senacakmak6161

## KG-27 · 2026-12-23 · Bağlantı havuzunda oturum ayarları (M4)
- Seçenekler: (a) `autocommit` ve `time_zone` ayarlarını havuz kurulurken bir kez yapmak (`init_command`), (b) bağlantı havuzdan her alındığında yeniden yapmak ve transaction'ı `START TRANSACTION` ile açıkça başlatmak
- Seçilen: (b)
- Gerekçe: Havuz, geri bırakılan bağlantıyı sıfırlar (`COM_RESET_CONNECTION`); sıfırlama oturum değişkenlerini sunucunun varsayılanına döndürür. (a) ile denendi: bağlantı ikinci kez kullanıldığında `autocommit` açıktı, hatalı bir siparişin ilk kalemi kalıcı oldu ve geri alma işe yaramadı. Saat dilimi de +03:00'ten sunucunun saat dilimine dönüyordu (KG-18). (b) ile hatalı sipariş art arda 8 kez denendi, hiçbir satır kalmadı.
- Bedeli: Her bağlantı alışında sunucuya bir komut daha gider.
- Yazan: senacakmak6161

## KG-28 · 2026-12-25 · Restoranın iletişim telefonu
- Seçenekler: (a) restoranın telefonunu tutmamak, (b) restoran tablosunda tek değerli `telefon` sütunu, (c) müşteri telefonundaki gibi çok değerli nitelik (`restoran_telefon` tablosu)
- Seçilen: (b), `telefon VARCHAR(20) NOT NULL`. ER'de RESTORAN'a basit bir nitelik eklendi; K2 henüz teslim edilmediği için sütun yeni bir göç dosyası yerine `V1__sema.sql`'e eklendi.
- Gerekçe: Sipariş geciktiğinde ya da eksik geldiğinde müşterinin restorana ulaşabilmesi gerekir; bu yüzden telefon zorunludur. Müşteriye tek bir iletişim numarası yeter; kuryenin telefonu da aynı biçimde tek sütundur. M4'teki sipariş geçmişi restoranın telefonunu gösterir.
- Bedeli: Restoranın ikinci bir numarası tutulamaz; gerekirse (c)'ye geçilir. Restoran ekleyen her betik (V3 verisi, test fikstürleri) telefon da yazmalıdır. Numaranın biçimi denetlenmez.
- Yazan: senacakmak6161

## KG-29 · 2026-12-25 · Ç6 Veri ve temiz kurulumun devri
- Seçenekler: (a) #13 (V3 verisi) ve #14 (`kur.sql`) hilalakca'da kalır, K2 gecikir; (b) senacakmak6161 iki görevi devralır, hilalakca'nın Ç7 ve M5 görevleri onda kalır
- Seçilen: (b). Ekip içi karar: hilalakca K2 tarihine yetişemeyeceği için. Ç6 artık senacakmak6161'in bileşenidir; README'deki ekip ve katkı tabloları buna göre güncellendi, commit'ler devralanın kendi hesabındandır.
- Veri tasarımı: Veri, sabit tohumlu bir Python betiğiyle (`sql/uretim/v3_uret.py`) üretilir, elle yazılmaz. V5'teki tetikleyiciler veriden sonra kurulduğu ve var olan satırları denetlemediği için betik K3 kurallarını da kendisi uygular: menü fiyatı (İK-01), seçim sayıları (İK-02), çalışma saati, bölge ve asgari sepet (İK-03), seçeneğin ürüne bağlı gruptan olması (İK-11), saklanan toplam (İK-16), durum geçmişi (İK-19), teslimat ücreti (İK-23). Uyum `tests/veri_denetimi.sql` ile sorgulanır. Sipariş numaraları sipariş zamanıyla artar.
- Gerekçe: K2 temiz kurulum kapısı (#14) ve veri (#13) teslim edilmezse ekip puanı düşer. Betikle üretilen veri tekrar üretilebilir ve kural değişirse yeniden üretilebilir; elle yazılmış 1.500 sipariş tutarlı tutulamaz.
- Bedeli: Verinin "şimdi"si sabittir (25.12.2026 12:00); bu andan sonra kurulan veritabanında "süren" siparişler eski görünür. Bazı ürünlere 01.10.2026'da zam yapılmış sayılır, öncesindeki kalemler eski fiyatı taşır (İK-04'ün gösterimi); M5 raporlarında ürünün bugünkü fiyatı değil, kalemdeki fiyat kullanılmalıdır.
- Yazan: senacakmak6161

## KG-30 · 2026-12-29 · Tetikleyici ve yordamların görev paylaşımı
- Seçenekler: (a) bütün K3 kurallarını yordamlara koyup tablolara doğrudan yazmayı yasaklamak, (b) tek satırda denetlenebilen kuralları tetikleyiciye, birden çok satırın birlikte eklenmesini gerektirenleri yordama koymak
- Seçilen: (b). Yordamlar: `sp_menu_ekle` (İK-01), `sp_secenek_grubu_ekle` (İK-09), `sp_siparis_onayla` (İK-02 en az, İK-03, İK-26). Geri kalanlar tetikleyicidir.
- Gerekçe: Tetikleyici, veri hangi yoldan gelirse gelsin çalışır. "Menü fiyatı ≤ bileşen toplamı" gibi kurallar ise satırlar tek tek eklenirken geçici olarak çiğnenir; ancak hepsi eklendikten sonra denetlenebilir (KG-12). Tetikleyici, satır bir CHECK, FK ya da UNIQUE kısıtını da çiğniyorsa denetimi atlar; böylece her ihlal kendi hata kodunu verir ve K2 testleri değişmeden geçer. Yordamlar açık transaction yoksa kendi transaction'larını açar, varsa SAVEPOINT kullanır; çağıranın işini COMMIT ya da ROLLBACK etmez.
- Bedeli: Bir menünün fiyatıyla bileşenlerinin fiyatı tek UPDATE ile değiştirilemez, çünkü MariaDB tetikleyicileri satır satır çalışır: zamda önce bileşenler sonra menüler, indirimde önce menüler sonra bileşenler güncellenir. Satırları doğrudan INSERT ile ekleyen istemci, yordamların "eklerken" denetimini atlar: bileşen toplamından pahalı bir menü ya da seçeneksiz bir grup oluşturabilir (İK-01, İK-09). `siparis_kalemi` tablosuna ekleyen ya da silen bir cümle aynı anda `siparis` tablosunu okuyamaz (1442), çünkü toplam tetikleyicisi onu günceller.
- Eşzamanlılık: MariaDB'nin varsayılan düzeyi olan REPEATABLE READ'de denendi: biri menü fiyatını artırırken öbürü bileşen fiyatını düşürünce ikinci işlem bekledi ve 45001 aldı. 1213 ya da 1020 hatası gelirse işlem baştan denenmelidir. READ COMMITTED'da aynı deneme kuralı çiğnedi; bu düzey kullanılmamalıdır.
- Yazan: C1H4N

## KG-31 · 2026-12-29 · Sipariş onayının denetim yordamı olması
- Seçenekler: (a) siparişi, kalemleri ve seçimleri JSON olarak alıp hepsini ekleyen yordam, (b) satırları çağıranın eklemesi, sonda `sp_siparis_onayla(siparis_id)` çağırması
- Seçilen: (b). Yordam hiçbir satırı değiştirmez; kural çiğnenmişse hata verir, çağıran ROLLBACK yapar.
- Gerekçe: M4 siparişi zaten tek transaction'da, parametreli sorgularla ekliyor; ona yalnız COMMIT'ten önce bir CALL eklenir. Eklenen her satır tetikleyicilerden geçtiği için hangi kalemin neden reddedildiği hatadan anlaşılır. Çalışma saati Türkiye saatine çevrilerek denetlenir, oturumun saat dilimine bağlı değildir (KG-18).
- Bedeli: Onayı çağırmayı unutan istemciyi veritabanı durduramaz: kalemsiz, zorunlu seçimi eksik ya da kapalı saatte verilmiş sipariş kalıcı olabilir. `siparis_zamani` istemciden gelebilir, çalışma saati bu değere göre denetlenir. Onaydan sonra kalem ya da seçim silinirse asgari sepet ve en az seçim kuralları için onay yeniden çağrılmalıdır.
- Yazan: C1H4N

## KG-32 · 2026-12-29 · Sipariş anı değerlerinin veritabanında belirlenmesi
- Seçenekler: (a) istemcinin gönderdiği fiyat, ücret, toplam ve değerlendirme zamanını denetleyip yanlışsa reddetmek, (b) gönderilen değeri yok sayıp doğrusunu tetikleyicide yazmak
- Seçilen: Eklemede (b): `birim_fiyat`, `ek_fiyat_anlik`, `teslimat_ucreti`, `toplam_tutar` ve `degerlendirme.zaman`. Sonradan değiştirme denemesinde ret: 45004 (fiyatlar, kalemin ürünü ve siparişi, yapılmış seçim), 45023 (teslimat ücreti; hazırlanmaya başlayan siparişin adresi ve restoranı), 45019 (sipariş ve teslim zamanı, durum geçmişi), 45005 (değerlendirmenin siparişi ve zamanı). `toplam_tutar` güncellemede de her zaman yeniden hesaplanır.
- Gerekçe: İK-04 ve İK-23 "o anki değer saklanır" diyor; o anki değeri veritabanı zaten biliyor. Değerlendirme zamanı istemciden alınsaydı eski bir zaman gönderilerek 7 gün kuralı (İK-05) aşılabilirdi; teslim zamanının sonradan ileri alınması da aynı sonucu verirdi. Teslim edilmiş siparişin adresi değiştirilip geri alınabilseydi eski sipariş güncel teslimat ücretini alırdı (İK-23). Toplamın tek formülü `fn_ara_toplam` fonksiyonundadır; fiş, asgari sepet denetimi ve saklanan toplam aynı sonucu verir.
- Bedeli: V5 kurulduktan sonra geçmiş tarihli veri olduğu gibi yüklenemez: fiyatlar güncel fiyattan, değerlendirme zamanı şimdiden alınır. V3 bu yüzden V5'ten önce çalışır. Yanlış seçilen ürün ya da seçenek güncellenmez, silinip yeniden eklenir.
- Yazan: C1H4N

## KG-33 · 2026-12-29 · Her olay için ayrı tetikleyici
- Seçenekler: (a) MariaDB 12'deki çok olaylı tetikleyici (`BEFORE INSERT OR UPDATE` ve `INSERTING` koşulu), (b) INSERT ve UPDATE için ayrı tetikleyiciler
- Seçilen: (b)
- Gerekçe: (a) ile yazılan ilk sürümde MariaDB 12.3.4 sunucusu çöktü (0xc0000005, `Item_trigger_type_of_statement::val_bool`): `INSERTING` koşullu tetikleyicinin olduğu tabloya art arda farklı bağlantılardan ekleme yapıldığında. (b) ile aynı denemeler sorunsuz geçti. (b) ayrıca eski sürümlerde ve MySQL'de de çalışan biçimdir.
- Bedeli: Tetikleyici sayısı artar. Ortak denetimler tekrarlanmasın diye `fn_bolge_uygun_mu`, `fn_bolge_ucreti` ve `fn_ara_toplam` fonksiyonlarına alındı.
- Yazan: C1H4N

## KG-34 · 2026-12-29 · Özet tablo ve yenileme yöntemi
- Seçenekler: (a) her raporda siparişlerden hesaplamak, (b) özet tabloyu sipariş tetikleyicisiyle anlık güncellemek, (c) özet tabloyu yenileme yordamıyla güncellemek
- Seçilen: (c). `ozet_gunluk_ciro` (gün, restoran, ilçe) ve `sp_ozet_gunluk_ciro_yenile(başlangıç, bitiş)`; yordam aralığı silip yeniden hesaplar.
- Gerekçe: MariaDB'de somutlaştırılmış görünüm yok. (b) her durum değişikliğini yavaşlatır ve aynı günün aynı restoranına gelen siparişleri tek satırda kilitler. Silip yeniden hesaplamak tekrar çalıştırılabilir ve sonradan iptal edilen ya da teslim edilen siparişi de doğru yansıtır. Yalnız teslim edilmiş siparişler sayılır; gün, siparişin verildiği Türkiye günüdür.
- FK eylemleri: `fk_ozet_gunluk_ciro_restoran` ve `fk_ozet_gunluk_ciro_ilce` için ON DELETE CASCADE, çünkü özet satırı türetilmiştir ve silmeyi engellememelidir (siparişi olan restoranı zaten `fk_siparis_restoran` korur). ON UPDATE RESTRICT, KG-21 ile aynı gerekçe.
- Bedeli: İki yenileme arasında özet eskidir; ne zaman yenilendiği `yenilenme_zamani` sütunundadır. Kurulumda bir kez doldurulur, sonrasında yordam günlük çalıştırılmalıdır (dün ve bugün için). Zamanlanmış olay (`EVENT`) kurulmadı, çünkü MariaDB'de olay zamanlayıcısı varsayılan olarak kapalıdır ve açmak sunucu yetkisi ister.
- Yazan: C1H4N

## KG-35 · 2026-12-29 · Güncellenebilir görünüm
- Seçenekler: (a) teslim edilmemiş siparişler görünümü, (b) tekil ürünler görünümü (`v_tekil_urun`)
- Seçilen: (b), `WITH CASCADED CHECK OPTION`
- Gerekçe: EER'deki TEKIL_URUN alt sınıfı tek tabloya eşlendiği için (KG-16) tabloda görünmüyor; görünüm onu geri verir. CHECK OPTION'ın işlevi açıktır: görünümden menü eklenemez, tekil ürün menüye çevrilemez (1369). (a)'da siparişi teslim etmek satırı görünümden çıkarırdı ve CHECK OPTION olağan bir işlemi engellerdi.
- Bedeli: `tur` sütunu görünümde kalmalı ve eklemede `'tekil'` yazılmalıdır.
- Yazan: C1H4N

## KG-36 · 2026-12-29 · M4'ün V5 yordamlarını kullanması
- Seçenekler: (a) M4 satırları tablolara doğrudan yazmaya devam eder, (b) M4, KG-30 ve KG-31'deki yordamları kullanır: sipariş verirken COMMIT'ten önce `sp_siparis_onayla`, menü eklerken `sp_menu_ekle`
- Seçilen: (b). Tekil ürün doğrudan eklenir; menü ancak bileşenleriyle birlikte eklenebilir, uygulama bileşenleri sorar.
- Gerekçe: KG-30 ve KG-31'in "bedeli", yordamı çağırmayan istemcinin bazı kuralları atlayabilmesidir: kapalı saatte ya da zorunlu seçimi eksik sipariş, bileşensiz ya da bileşenlerinden pahalı menü. Platformun kendi uygulaması bu açığı kullanmamalıdır. İki çağrı da M4'ün tek transaction'ı içinde yapılır: yordam ya SAVEPOINT kullanır ya da hiçbir satırı değiştirmez; reddederse `islem()` bütün işlemi geri alır.
- Bedeli: M4 artık V5 olmadan çalışmaz; deneme kurulumu da `kur.sql` ile yapılmalıdır. Önceki deneme verisi (yalnız V1–V2) kullanılmaz.
- Yazan: senacakmak6161
