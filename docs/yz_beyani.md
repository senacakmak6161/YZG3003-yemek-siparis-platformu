# Yapay Zekâ Kullanım Beyanı

Yönergenin 10. bölümü gereği tutulur. Her kullanım ayrı bir kayıt olarak eklenir.

## YZ-01 · 2026-12-18
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:**
  - Yeniden açılan deponun klasör iskeleti ve README taslağı
  - K1 için iş kuralı listesi ve senaryo anlatımı taslağı (`docs/is_kurallari.md`)
  - Chen gösterimli ER/EER taslağı (`docs/er_diyagrami.dot` ve `.pdf`, Graphviz ile üretildi)
  - Karar günlüğü KG-01 – KG-04 kayıtlarının metni
- **Örnek istem:** "Yönergeye göre K1 için en az 15 iş kuralı ve Chen gösterimiyle ER taslağı hazırla."
- **Çıktının doğrulanması:**
  - S4 zorunlu kurallarının yönergeyle aynı olduğu karşılaştırıldı.
  - ER taslağı yönergedeki asgari yapılar listesine (Ç2) ve sık hatalar listesine karşı denetlendi: diyagramda yabancı anahtar niteliği yok; (min,max) çiftleri varlığın ilişkiye katılımı olarak okunuyor.
  - Ekip, her kuralı ve ER kararını savunmada açıklayabilmek için gözden geçirecek. Kurallar K2'de testlerle (tests/kural_testleri.sql) sınanacak.

## YZ-02 · 2026-12-19
- **Araç ve sürümü:** Claude Code (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:**
  - K1 teslimini yönergeyle karşılaştıran denetim (Ç1, Ç2 ve teslim takvimi)
  - `docs/is_kurallari.md`: senaryo anlatımının genişletilmesi; İK-08, İK-09, İK-10, İK-12, İK-16 ve İK-18'in düzeltilmesi; İK-01, İK-03, İK-05, İK-07 ve İK-14'ün mekanizma sütununun güncellenmesi; İK-21 – İK-26'nın eklenmesi
  - `docs/er_diyagrami.dot` ve `.pdf`: `TANIMLAR` ilişkisi; `SIPARIS.teslimat_ucreti`, `ADRES.varsayilan`, `TEKIL_URUN.porsiyon_gram` ve `MENU.kisi_sayisi` nitelikleri; `TESLIMAT_YAPAR` ve `BAGLI` ilişkilerinde restoranın ve seçenek grubunun katılımının (0,N) yapılması; (min,max) etiketlerinin varlık tarafına taşınması ve açıklama satırı (Graphviz 16.1 ile üretildi)
  - Karar günlüğü KG-06 – KG-12 kayıtlarının metni
- **Örnek istem:** "K1'in teslimi eksiksiz ve hatasız olacak şekilde uygula; GitHub durumunu da kontrol et."
- **Çıktının doğrulanması:**
  - İK-01 – İK-05'in yönergedeki S4 zorunlu kurallarıyla hâlâ birebir aynı olduğu karşılaştırıldı.
  - ER, yönergedeki asgari yapılar listesine (Ç2) ve sık hatalar listesine karşı yeniden denetlendi: diyagramda yabancı anahtar niteliği yok; her ilişki kenarında (min,max) çifti varlığın yanında.
  - Her yeni İK'nin ER'de karşılığı olduğu ve karar günlüğüne bağlandığı denetlendi.
  - Ayrı bir Claude oturumu, belgeleri yönergeye karşı bağımsız olarak gözden geçirdi; bulduğu hatalar (KG-07'deki özyineleme gerekçesi, KG-10'daki ENUM iddiası vb.) düzeltildi.
  - Ekip, değişiklikleri K1 gözden geçirmesinde (issue #8) inceleyecek ve savunmada açıklayabilecek biçimde gözden geçirecek.

## YZ-03 · 2026-12-19
- **Araç ve sürümü:** Claude Code (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:**
  - Varyasyon kuralı seçimi için seçeneklerin karşılaştırılması (ekip V3 ve V10'u seçti)
  - `docs/is_kurallari.md`: İK-19 (V3) ve İK-20 (V10) metinleri ve mekanizmaları, İK-22'nin mekanizmasının güncellenmesi, senaryo anlatımına durum makinesi ve adres hiyerarşisinin eklenmesi
  - `docs/er_diyagrami.dot` ve `.pdf`: SIPARIS_DURUMU, IL ve ILCE varlıkları; IZINLI_GECIS, DURUMUNDA, DURUM_GECMISI, MAHALLESI ve ILCESI ilişkileri
  - Karar günlüğü KG-13 – KG-15 kayıtlarının metni
- **Örnek istem:** "Önerilen, yapması zor olmayan ama şartları karşılayan hangisiyse onu seç."
- **Çıktının doğrulanması:**
  - İK-19 ve İK-20'nin yönergedeki V3 ve V10 tanımlarının bütün parçalarını (tablo, red, günlük; referans tabloları, serbest metin yasağı, ilçe raporu) kapsadığı karşılaştırıldı.
  - ER'de il/ilçe metin niteliklerinin kaldırıldığı, yeni ilişkilerin her kenarında (min,max) bulunduğu ve yabancı anahtar niteliği eklenmediği denetlendi.
  - Bütün İK ve KG çapraz başvurularının var olan kayıtlara işaret ettiği betikle denetlendi.

## YZ-04 · 2026-12-23
- **Araç ve sürümü:** Claude Code (Anthropic), Claude Opus 5.6
- **Ne için kullanıldı:**
  - `docs/iliskisel_sema.md`: ER'den ilişkisel şemaya 7 adımlı dönüşüm ve EER eşlemesi (Ç3)
  - `sql/V1__sema.sql` ve `sql/V2__kisitlar.sql` (Ç5)
  - Karar günlüğü KG-16 – KG-24 kayıtlarının metni
  - `docs/is_kurallari.md`: İK-27 ve İK-28'in eklenmesi; İK-07, İK-14 ve İK-25 mekanizmalarının kesinleştirilmesi
  - `docs/kural_izlenebilirlik.md`: nesne adlarının V1 ve V2 ile eşitlenmesi, testlerin K3'te de geçmesi için notlar
  - README'deki kurulum komutunun düzeltilmesi (`--abort-source-on-error`)
- **Örnek istem:** "Her şeyi son duruma getir ve benim yapmam gerekenler varsa bunları tamamla."
- **Çıktının doğrulanması:**
  - V1 ve V2, MariaDB 12.3.4'ün boş kurulumunda hatasız çalıştı; varsayılan harmanlaması farklı (latin1) bir veritabanında da aynı şemayı kurdu.
  - Ayrı bir Claude oturumu şemayı ER'e ve yönergeye karşı bağımsız olarak denetledi; bulduğu hatalar (sondaki boşluğu kabul eden kod sütunları, sipariş verilmiş adresin mahallesinin değişebilmesi, dönüşüm belgesindeki eksik FK'ler) düzeltildi ya da kurala bağlandı.
  - 70'ten çok denemelik geçici bir betikle kısıtlar ve silme eylemleri sınandı; her ihlalin beklenen hata kodunu ve kısıt adını verdiği denetlendi. Bu betik depodaki `tests/kural_testleri.sql` dosyasının yerine geçmez.
  - Karar günlüğündeki MariaDB davranışları (1901 hataları, `TIMESTAMP` dönüşümü, `PRIMARY` adı, istemcinin hatada durmaması) sunucuda denendi.
  - Ekip, savunmada açıklayabilmek için dosyaları gözden geçirecek.

## YZ-05 · 2026-12-20
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** `docs/kural_izlenebilirlik.md` tablosunun ilk taslağı: adlandırma ve hata kodu kuralları, her İK için mekanizma, planlanan nesne adları, test kimlikleri ve K2/K3 ayrımı
- **Örnek istem:** "İş kuralları listesine göre izlenebilirlik tablosunu hazırla: kural, mekanizma, nesne, test, beklenen hata."
- **Çıktının doğrulanması:** 26 kuralın her birinin tabloda bir satırı olduğu ve mekanizmaların `docs/is_kurallari.md` ile çelişmediği karşılaştırıldı. Bu kayıt 23.12.2026'da, unutulduğu fark edilince eklendi.
- **Yazan:** senacakmak6161

## YZ-06 · 2026-12-23
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:**
  - `tests/kural_testleri.sql`: test düzeneği (hata numarasını ve reddeden kısıtın adını beklenenle karşılaştıran yordam, transaction ve ROLLBACK ile fikstür, sonuç tablosu, kalan testte 45999 hatası) ve K2 kapsamındaki 17 kuralın 60 testi. Kısıt adı denetimi, 20.12.2026'da Claude Code ile yazılan ve depoya gönderilmeyen ilk düzenek taslağından alındı.
  - `docs/kural_izlenebilirlik.md`: eklenen test kimlikleri; README'deki test komutu
- **Örnek istem:** "Benim görevlerimi yapalım." (kural testleri, #15)
- **Çıktının doğrulanması:**
  - Testler, V1 ve V2 kurulmuş boş bir veritabanında çalıştırıldı: 60 testin 60'ı geçti, sonrasında veritabanında test verisi ve yardımcı yordam kalmadığı denetlendi.
  - Düzeneğin hatayı yakaladığı sınandı: `ck_degerlendirme_puan` kaldırılınca T-15b ve T-15c KALDI oldu ve dosya 1 koduyla bitti.
  - Bir testte bilerek yanlış kısıt adı beklendiğinde, hata numarası doğru olsa da test KALDI oldu.
  - Testler MariaDB 10.11'de denendi; ekip MariaDB 12.3'te ve V3 yüklüyken yeniden çalıştıracak.
- **Yazan:** senacakmak6161

## YZ-07 · 2026-12-23
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** KG-25 kaydının metni; K3 ve K4 görevlerinin (#18–#28) GitHub'da açılması ve README'deki iş bölümünün güncellenmesi
- **Örnek istem:** "Hocaya soru sormayacağız, biz düşünüp yapalım."
- **Çıktının doğrulanması:** KG-06 ve KG-07 gerekçeleri ekipçe yeniden okundu; gece yarısı yorumu örnek saatlerle (18:00–02:00, 06:00–02:00, 10:00–22:00) denetlendi. İş bölümü ekip lideri tarafından onaylandı.
- **Yazan:** senacakmak6161

## YZ-08 · 2026-12-23
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** `tests/islem_testi.sql`: "sipariş ver" işinin tek transaction olarak yürütülmesi, bir adım başarısız olunca geri alınması ve sonucun denetlenmesi (Ç9); README'deki çalıştırma komutu
- **Örnek istem:** "Transaction gösterimini yapalım." (#22)
- **Çıktının doğrulanması:**
  - V1 ve V2 kurulu boş veritabanında 4 denetimin 4'ü geçti; dosya bittiğinde test verisi ve yardımcı yordam kalmadığı denetlendi; kural testleri 60/60 geçmeye devam etti.
  - Yordamdaki ROLLBACK bilerek kaldırıldığında 1 sipariş ve 2 kalem yarım kaldı, test KALDI oldu ve dosya 1 koduyla bitti.
- **Yazan:** senacakmak6161

## YZ-09 · 2026-12-23
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** M4 uygulamasının ilk sürümü (`modul/uygulama/`: bağlantı havuzu, 7 kullanım durumu, Türkçe hata iletileri, README); KG-26 ve KG-27 kayıtlarının metni
- **Örnek istem:** "M4'e başlayalım."
- **Çıktının doğrulanması:**
  - V1 ve V2 kurulu bir veritabanında, deneme verisiyle her kullanım durumu hem geçerli hem kuralı çiğneyen girdilerle çalıştırıldı; 15 farklı reddin doğru Türkçe iletiye çevrildiği görüldü.
  - Deneme sırasında havuzdan ikinci kez alınan bağlantıda geri almanın çalışmadığı fark edildi ve düzeltildi (KG-27); düzeltmeden sonra hatalı sipariş 8 kez denendi, hiçbir satır kalmadı.
  - "Şu an açık" denetimi sınır saatlerle (01:30, 02:00, 17:59) denendi.
  - Deneme verisi depoya eklenmedi; uygulama V3 geldiğinde onunla yeniden denenecek.
- **Yazan:** senacakmak6161

## YZ-10 · 2026-12-25
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** Restorana telefon eklenmesi: `V1__sema.sql`'deki sütun, ER diyagramı (`.dot` ve PDF), ilişkisel şema, iş kuralları metni, test fikstürleri, M4 sipariş geçmişi ve KG-28 metni
- **Örnek istem:** "Başka şeyleri etkilemiyorsa telefonu ekleyelim, çünkü siparişimiz gelmedi, gecikti vesaire, restorana ulaşmamız gerekiyor."
- **Çıktının doğrulanması:**
  - Zorunlu mu, isteğe bağlı mı ve sütunun hangi dosyaya ekleneceği ekipçe seçildi (zorunlu, V1).
  - V1 ve V2 temiz bir veritabanına kuruldu; kural testleri ve işlem testi yeniden çalıştırıldı.
  - Telefonsuz restoran eklenemediği denendi.
  - ER PDF'inde yalnızca yeni niteliğin eklendiği, öbür çizimin değişmediği görsel olarak denetlendi.
- **Yazan:** senacakmak6161

## YZ-11 · 2026-12-25
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** V3 veri üretim betiği (`sql/uretim/v3_uret.py`), `kur.sql`, veri denetimi (`tests/veri_denetimi.sql`) ve KG-29 metni
- **Örnek istem:** "Hilal'in görevlerini ben yapacağım; V3 verisini ve kur.sql'i hazırlayalım."
- **Çıktının doğrulanması:**
  - Boş bir veritabanında `kur.sql` hatasız kuruldu; bir göç dosyası bilerek bozulunca kurulum ilk hatada durdu ve veri yarım kalmadı.
  - Kural testleri (60/60) ve işlem testi (4/4) veri yüklüyken yeniden çalıştırıldı.
  - Veri denetimi 19 denetimin hepsinde 0 ihlal verdi. Veri bilerek bozulunca (toplam tutar, kapalı saat, durum geçmişi, 7 gün) ilgili satırlar İHLAL oldu.
  - Betik iki kez çalıştırılıp aynı dosyanın üretildiği denetlendi.
  - Uç durumlar (4 düzeyli menü, siparişi olmayan müşteri ve restoran, yılbaşı ve gece yarısı siparişleri) sorgularla tek tek görüldü.
  - M4 uygulaması bu veriyle denendi.
- **Yazan:** senacakmak6161

## YZ-12 · 2026-12-29
- **Araç ve sürümü:** Claude Code (Anthropic), Claude Opus 5.6
- **Ne için kullanıldı:**
  - `sql/V4__gorunumler.sql`: üç görünüm, özet tablo ve yenileme yordamı (Ç8, #18)
  - `sql/V5__fonksiyon_tetikleyici.sql`: K3 kurallarının fonksiyon, tetikleyici ve yordamları (Ç8, #19)
  - `docs/normalizasyon.md` (Ç4, #20)
  - KG-30 – KG-35 kayıtlarının metni; iş kuralları, izlenebilirlik tablosu ve ilişkisel şema belgesinin eşitlenmesi; `kur.sql`'e V4 ve V5'in eklenmesi
- **Örnek istem:** "Güncel sürümü çekip V5'ten başla."
- **Çıktının doğrulanması:**
  - `kur.sql` (V1–V5) MariaDB 12.3.4'te boş veritabanına hatasız kuruldu.
  - V5'ten sonra kural testleri 60/60, işlem testi 4/4 ve veri denetimi 19/19 geçti; değiştirilmeleri gerekmedi.
  - K3 kuralları için 93 geçici deneme (olumlu, olumsuz ve sınır değerler) beklenen sonucu verdi. Bu betik depoda değildir, `tests/kural_testleri.sql`'in yerine geçmez.
  - Ayrı bir Claude oturumu V4, V5 ve normalizasyon bölümünü bağımsız denetledi; bulduğu açıklar (teslim zamanı ileri alınarak 7 gün kuralının, adres değiştirilip geri alınarak teslimat ücretinin aşılması; yordamların kilitlenme hatasını gizlemesi; geçersiz JSON sayılarının sessizce değişmesi) ve yanlış iddialar düzeltildi.
  - İlk sürümdeki çok olaylı tetikleyicilerin sunucuyu çökerttiği denemelerde görüldü ve düzeltildi (KG-33).
  - Özet tablonun toplamı kaynak siparişlerle karşılaştırıldı (1383 sipariş, 776.335,00 TL); başka saat diliminde yenilenince de aynı kaldı.
  - Fiş ayrıştırmasının BCNF, kayıpsızlık ve bağımlılık koruma iddiaları kapanış ve chase algoritmalarıyla, tablo FB'leri örnek veriyle denetlendi.
- **Yazan:** C1H4N

## YZ-13 · 2026-12-29
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** `tests/kural_testleri.sql` K3 bölümü (11 kural, 46 test) ve değer testleri için `t_hata` düzeneğine eklenen `t_dogru`; `tests/islem_testi.sql`'e onay adımı ve TX-03; izlenebilirlik tablosundaki test sütunları
- **Örnek istem:** "K3 kural testlerine başlayalım."
- **Çıktının doğrulanması:**
  - V1–V5 boş veritabanına `kur.sql` ile kuruldu. Kural testleri 106/106 (28 kural), işlem testi 6/6 geçti; ardından veride iz kalmadığı denetlendi.
  - V5'ten beş tetikleyici (bölge, seçenek grubu, toplam, değerlendirme, durum geçişi) bilerek silindi; ilgili testlerin hepsi KALDI oldu.
  - İlk çalıştırmada iki test kendi hatamız yüzünden kaldı ve düzeltildi. Biri, yordamın geri almasında MariaDB'nin eklediği 1196 uyarısının asıl hatanın önüne geçmesiydi; düzenek uyarıyı atlayacak şekilde değiştirildi. Öbürü, sınırı aşmayan bir T-09h senaryosuydu; senaryo yeniden kuruldu.
  - İzlenebilirlik tablosundaki kimliklerin test dosyasındaki 106 kimlikle birebir eşleştiği denetlendi.
- **Yazan:** senacakmak6161

## YZ-14 · 2026-12-29
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:** M4'ün V5'e uyarlanması (sipariş onayı, menünün yordamla eklenmesi), M4 ara notu (`docs/m4_ara_not.md`) ve KG-36 metni
- **Örnek istem:** "K3 için M4'ü V5 ile dene ve ara notu yaz."
- **Çıktının doğrulanması:** Uygulama V1–V5 ve V3 verisiyle çalıştırıldı. Ara nottaki "Denendi" bölümündeki her senaryo için sonuç ve satır sayıları önce ve sonra karşılaştırıldı. Reddedilen hiçbir işlem iz bırakmadı.
- **Yazan:** senacakmak6161
