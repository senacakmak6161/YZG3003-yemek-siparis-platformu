# YZG3003 Dönem Projesi — S4 Yemek Sipariş Platformu

YZG3003 Veritabanı Yönetim Sistemleri, Güz 2026–2027 dönem projesi.

## Ekip

| GitHub kullanıcı adı | Sorumlu olduğu bileşenler |
|---|---|
| [senacakmak6161](https://github.com/senacakmak6161) | Ç1 İş kuralları ve izlenebilirlik, Ç2 ER/EER modeli, Ç6 Veri ve temiz kurulum (`kur.sql`; KG-29 ile devralındı), Ç9 kural testleri, M4 uygulama katmanı, teslim koordinasyonu |
| [hilalakca](https://github.com/hilalakca) | Ç7 sorgu seti, M5 analitik ve raporlama |
| [C1H4N](https://github.com/C1H4N) | Ç3 Dönüşüm, Ç4 Normalizasyon, Ç5 DDL ve kısıtlar, FK eylemlerinin karar kayıtları, Ç8 Görünüm ve programlanabilirlik |

## Proje bilgileri

| | |
|---|---|
| Senaryo | S4 — Yemek sipariş platformu |
| VTYS ve sürümü | MariaDB 12.3 (LTS) |
| Derinleşme modülleri | M4 — Uygulama katmanı, M5 — Analitik ve raporlama |
| Varyasyon kuralları | V3 — Durum makinesi (İK-19), V10 — Adres: il → ilçe → mahalle (İK-20); ders sorumlusu seçimi ekibe bıraktı (KG-13) |

## Kurulum

Komutlar depo kök dizininden çalıştırılır (`kur.sql`, `sql/` altındaki göç dosyalarını bu dizine göre çağırır).

```bash
mariadb -u root -p -e "CREATE DATABASE yemek_siparis CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci;"
mariadb -u root -p --abort-source-on-error yemek_siparis < kur.sql
```

PowerShell `<` yönlendirmesini desteklemez; orada ikinci komutun yerine şu kullanılır:

```powershell
mariadb -u root -p --abort-source-on-error -e "source kur.sql" yemek_siparis
```

`--abort-source-on-error` zorunludur: `kur.sql` göç dosyalarını `source` ile çağırır ve MariaDB istemcisi bu seçenek olmadan çağrılan dosyadaki hatadan sonra devam eder, sonunda da 0 (başarılı) koduyla çıkar. Seçenekle ilk hatada durur ve 1 koduyla çıkar.

### Örnek veri ve denetimi

`sql/V3__veri.sql` elle yazılmaz; `sql/uretim/v3_uret.py` betiği sabit tohumla üretir (yalnız Python'un standart kitaplığı, her çalıştırmada aynı dosya):

```bash
python sql/uretim/v3_uret.py
```

Veri sentetiktir: kişi adları listelerden rastgele eşlenir, telefonlar atanmamış 0500 / 0200 önekleriyle, e-postalar ayrılmış `.test` alan adıyla üretilir. Satır sayıları ve uç durumlar dosyanın başındaki açıklamadadır. Veri, K3'te tetikleyici ve yordamlarla sağlanacak kurallara da uyar; çünkü V5 veriden sonra kurulur ve var olan satırları denetlemez. Bunu kurulumdan sonra şu dosya sorgularla denetler; her kural için ihlal sayısı 0 olmalıdır, değilse dosya SQLSTATE 45999 ile biter:

```bash
mariadb -u root -p --table yemek_siparis < tests/veri_denetimi.sql
```

### Kural testleri

Kurulumdan sonra aynı veritabanında çalıştırılır (PowerShell'de: `-e "source tests/kural_testleri.sql"`):

```bash
mariadb -u root -p --table yemek_siparis < tests/kural_testleri.sql
```

28 iş kuralının hepsi 106 testle sınanır: K2 bölümü bildirimsel kısıtları (17 kural, 60 test), K3 bölümü V5'teki tetikleyici, fonksiyon ve yordamları (11 kural, 46 test). Her test, bir cümlenin döndürdüğü hata numarasını (kısıtlarda reddeden kısıtın adını da, tetikleyicilerde kurala özgü 450NN numarasını) izlenebilirlik tablosundakiyle karşılaştırır ya da bir değerin (ör. toplam tutar) doğru hesaplandığını denetler; sonuç tablosu basılır. Testlerin verisi transaction içinde eklenip sonda geri alındığından veritabanında iz kalmaz. Kalan test varsa dosya SQLSTATE 45999 hatasıyla ve 1 koduyla biter.

Çok adımlı işlem testi (Ç9) ayrı dosyadadır ve aynı şekilde çalıştırılır. Sipariş ve üç kalemi, son adımda `sp_siparis_onayla` ile tek transaction'da ekler; ortadaki bir kalem ya da son adımdaki onay reddedince hiçbir satırın kalmadığını gösterir (TX-01 – TX-03):

```bash
mariadb -u root -p --table yemek_siparis < tests/islem_testi.sql
```

"Sipariş ver" işi, bir sipariş ve üç kalemi tek transaction içinde ekler. Üçüncü kalem kuralı çiğneyince bütün işlem geri alınır ve hiçbir satırın kalmadığı denetlenir; geçerli kalemlerle aynı iş kalıcı olur. Dosya kendi verisini sonunda siler.

## Depo düzeni

```
├── README.md
├── kur.sql            göç dosyalarını sırayla çağırır
├── sql/               V1__sema.sql, V2__kisitlar.sql, V3__veri.sql, V4__gorunumler.sql, V5__fonksiyon_tetikleyici.sql, V6__…
│   └── uretim/        v3_uret.py (V3'ü üreten betik)
├── sorgular/          Q01_….sql … Q15_….sql
├── tests/             kural_testleri.sql, islem_testi.sql, veri_denetimi.sql
├── modul/             modül betikleri, ölçümler, uygulama kodu
└── docs/              rapor.pdf, er_diyagrami.pdf, is_kurallari.md, iliskisel_sema.md, normalizasyon.md, kural_izlenebilirlik.md, karar_gunlugu.md, yz_beyani.md
```

## Teslim takvimi

| Teslim | Son tarih | Etiket |
|---|---|---|
| K0 · Seçim formu | 16.12.2026 | — |
| K1 · İş kuralları ve ER taslağı | 20.12.2026 | `k1` |
| K2 · Şema, kısıtlar, veri (V1–V3), temiz kurulan `kur.sql`, kural testlerinin en az yarısı | 27.12.2026 | `k2` |
| K3 · En az 10 sorgu, V4–V5 (görünümler, yordamlar, tetikleyiciler), normalizasyon bölümü, modül ara notları | 03.01.2027 | `k3` |
| K4 · Teslim paketinin tamamı | 10.01.2027 | `v1.0-final` |

## Katkı tablosu

Sorumlular GitHub issue atamalarına göre yazıldı; boş satırlar henüz atanmadı.

| Bileşen | Sorumlu |
|---|---|
| Ç1 İş kuralları ve izlenebilirlik | senacakmak6161, C1H4N (K1 gözden geçirmesi) |
| Ç2 ER/EER modeli | senacakmak6161, C1H4N (K1 gözden geçirmesi) |
| Ç3–Ç4 Dönüşüm ve normalizasyon | C1H4N |
| Ç5 DDL ve kısıtlar | C1H4N |
| Ç6 Veri ve temiz kurulum | senacakmak6161 (hilalakca'dan devralındı, KG-29) |
| Ç7 Sorgu seti | hilalakca |
| Ç8 Görünüm ve programlanabilirlik | C1H4N |
| Ç9 İşlem ve kural testleri | senacakmak6161 (kural testleri) |
| M4 Uygulama katmanı | senacakmak6161 |
| M5 Analitik ve raporlama | hilalakca |
