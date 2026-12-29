-- kur.sql: göç dosyalarını sırayla çağırır (temiz kurulum).
-- MariaDB 12.3 LTS. Depo kök dizininden, boş bir veritabanında çalıştırılır (README, "Kurulum"):
--     mariadb -u root -p --abort-source-on-error yemek_siparis < kur.sql
-- --abort-source-on-error, çağrılan dosyalardan birinde hata olursa kurulumu ilk hatada durdurur.
-- Yeni göç dosyaları (V6, …) eklendikçe aşağıya sırayla eklenir.

source sql/V1__sema.sql
source sql/V2__kisitlar.sql
source sql/V3__veri.sql
source sql/V4__gorunumler.sql
source sql/V5__fonksiyon_tetikleyici.sql

SELECT 'Kurulum tamamlandı' AS durum,
       (SELECT COUNT(*) FROM restoran) AS restoran,
       (SELECT COUNT(*) FROM musteri)  AS musteri,
       (SELECT COUNT(*) FROM siparis)  AS siparis,
       (SELECT COUNT(*) FROM siparis_kalemi) AS siparis_kalemi;
