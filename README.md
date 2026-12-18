# YZG3003 Dönem Projesi — S4 Yemek Sipariş Platformu

YZG3003 Veritabanı Yönetim Sistemleri, Güz 2026–2027 dönem projesi.

## Ekip

| GitHub kullanıcı adı | Sorumlu olduğu bileşenler |
|---|---|
| [senacakmak6161](https://github.com/senacakmak6161) | — |
| [hilalakca](https://github.com/hilalakca) | — |
| [C1H4N](https://github.com/C1H4N) | — |

## Proje bilgileri

| | |
|---|---|
| Senaryo | S4 — Yemek sipariş platformu |
| VTYS ve sürümü | MariaDB 12.3 (LTS) |
| Derinleşme modülleri | M4 — Uygulama katmanı, M5 — Analitik ve raporlama |
| Varyasyon kuralları | K0 sonrası ders sorumlusu tarafından atanacak |

## Kurulum

Komutlar depo kök dizininden çalıştırılır (`kur.sql`, `sql/` altındaki göç dosyalarını bu dizine göre çağırır).

```bash
mariadb -u root -p -e "CREATE DATABASE yemek_siparis CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci;"
mariadb -u root -p yemek_siparis < kur.sql
```

`mariadb` istemcisi dosyadan okurken ilk hatada durur.

## Depo düzeni

```
├── README.md
├── kur.sql            göç dosyalarını sırayla çağırır
├── sql/               V1__sema.sql, V2__kisitlar.sql, V3__veri.sql, V4__gorunumler.sql, V5__fonksiyon_tetikleyici.sql, V6__…
├── sorgular/          Q01_….sql … Q15_….sql
├── tests/             kural_testleri.sql
├── modul/             modül betikleri, ölçümler, uygulama kodu
└── docs/              rapor.pdf, er_diyagrami.pdf, kural_izlenebilirlik.md, karar_gunlugu.md, yz_beyani.md
```

## Teslim takvimi

| Teslim | Son tarih | Etiket |
|---|---|---|
| K0 · Seçim formu | 16.12.2026 | — |
| K1 · İş kuralları ve ER taslağı | 20.12.2026 | `k1` |
| K2 · Şema, kısıtlar, veri, kural testlerinin yarısı | 27.12.2026 | `k2` |
| K3 · Sorgular, görünümler, yordamlar, tetikleyiciler | 03.01.2027 | `k3` |
| K4 · Teslim paketinin tamamı | 10.01.2027 | `v1.0-final` |

## Katkı tablosu

| Bileşen | Sorumlu |
|---|---|
| Ç1 İş kuralları ve izlenebilirlik | |
| Ç2 ER/EER modeli | |
| Ç3–Ç4 Dönüşüm ve normalizasyon | |
| Ç5 DDL ve kısıtlar | |
| Ç6 Veri | |
| Ç7 Sorgu seti | |
| Ç8 Görünüm ve programlanabilirlik | |
| Ç9 İşlem ve kural testleri | |
| M4 Uygulama katmanı | |
| M5 Analitik ve raporlama | |
