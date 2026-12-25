-- tests/veri_denetimi.sql: örnek verinin (V3) iş kurallarına uyduğunun denetimi (Ç6)
-- MariaDB 12.3 LTS. kur.sql'den sonra, aynı veritabanında çalışır:
--     mariadb -u root -p --table yemek_siparis < tests\veri_denetimi.sql      (Windows'ta cmd ile)
--
-- Kısıtlar (K2) kuralı çiğneyen satırı zaten reddeder; bu dosya, K3'te tetikleyici ve yordamlarla sağlanacak
-- kuralları (V5 veriden SONRA kurulur) mevcut veri üzerinde sorgularla denetler. Her satır bir kuralın
-- ihlal sayısıdır; hepsi 0 olmalıdır. İhlal varsa dosya SQLSTATE 45999 ile hata vererek biter.
-- Veriyi değiştirmez.

SET NAMES utf8mb4;
SET time_zone = '+03:00';                                     -- çalışma saatleri yerel saattir (KG-18)

DROP TEMPORARY TABLE IF EXISTS denetim;
CREATE TEMPORARY TABLE denetim (
  sira     INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  kural    VARCHAR(10)  NOT NULL,
  aciklama VARCHAR(150) NOT NULL,
  ihlal    INT          NOT NULL
) DEFAULT CHARSET=utf8mb4;

-- İK-01: menü fiyatı ≤ Σ(doğrudan bileşen fiyatı × miktar) (KG-07)
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-01', 'Menü fiyatı bileşenlerinin toplamını aşıyor', COUNT(*)
  FROM (SELECT m.urun_id
          FROM urun m JOIN menu_icerik mi ON mi.menu_id = m.urun_id JOIN urun b ON b.urun_id = mi.bilesen_id
         GROUP BY m.urun_id, m.fiyat
        HAVING m.fiyat > SUM(b.fiyat * mi.miktar)) x;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-01', 'Bileşeni olmayan menü', COUNT(*)
  FROM urun m WHERE m.tur = 'menu' AND NOT EXISTS (SELECT 1 FROM menu_icerik mi WHERE mi.menu_id = m.urun_id);

-- İK-02: kalemdeki seçim sayısı, ürüne bağlı her grubun [en_az, en_cok] aralığında
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-02', 'Kalemde gruptan en azdan az ya da en çoktan fazla seçim', COUNT(*)
  FROM siparis_kalemi k
  JOIN urun_secenek_grubu usg ON usg.urun_id = k.urun_id
  JOIN secenek_grubu g ON g.grup_id = usg.grup_id
 WHERE (SELECT COUNT(*) FROM kalem_secenek ks JOIN secenek s ON s.secenek_id = ks.secenek_id
         WHERE ks.siparis_id = k.siparis_id AND ks.kalem_no = k.kalem_no AND s.grup_id = g.grup_id)
       NOT BETWEEN g.en_az AND g.en_cok;

-- İK-03: sipariş restoran açıkken (gece yarısını geçen aralık önceki güne aittir, KG-06), teslimat bölgesine
-- ve asgari sepetin üstünde (teslimat ücreti hariç ara toplam, KG-09)
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-03', 'Sipariş, restoranın kapalı olduğu saatte verilmiş', COUNT(*)
  FROM siparis s
 WHERE NOT EXISTS (
         SELECT 1 FROM calisma_saati c
          WHERE c.restoran_id = s.restoran_id
            AND (   (c.gun = WEEKDAY(s.siparis_zamani) + 1
                     AND (   (c.kapanis > c.acilis AND TIME(s.siparis_zamani) >= c.acilis AND TIME(s.siparis_zamani) < c.kapanis)
                          OR (c.kapanis < c.acilis AND TIME(s.siparis_zamani) >= c.acilis)))
                 OR (c.gun = WEEKDAY(s.siparis_zamani - INTERVAL 1 DAY) + 1
                     AND c.kapanis < c.acilis AND TIME(s.siparis_zamani) < c.kapanis)));

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-03', 'Adresin mahallesi restoranın teslimat bölgesinde değil', COUNT(*)
  FROM siparis s JOIN adres a ON a.adres_id = s.adres_id
 WHERE NOT EXISTS (SELECT 1 FROM teslimat_bolgesi tb
                    WHERE tb.restoran_id = s.restoran_id AND tb.mahalle_id = a.mahalle_id);

-- Ara toplam: her kalem için miktar × (birim fiyat + seçilen seçeneklerin ek fiyatları)
DROP TEMPORARY TABLE IF EXISTS ara_toplam;
CREATE TEMPORARY TABLE ara_toplam AS
SELECT k.siparis_id,
       SUM(k.miktar * (k.birim_fiyat + COALESCE((SELECT SUM(ks.ek_fiyat_anlik) FROM kalem_secenek ks
                                                  WHERE ks.siparis_id = k.siparis_id AND ks.kalem_no = k.kalem_no), 0))) AS ara
  FROM siparis_kalemi k GROUP BY k.siparis_id;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-03', 'Ara toplam asgari sepet tutarının altında', COUNT(*)
  FROM siparis s JOIN ara_toplam t ON t.siparis_id = s.siparis_id JOIN restoran r ON r.restoran_id = s.restoran_id
 WHERE t.ara < r.asgari_sepet_tutari;

-- İK-05: değerlendirme yalnız teslim edilmiş siparişe, teslimden sonra ve 7 gün içinde
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-05', 'Teslim edilmemiş siparişe ya da teslimden önce değerlendirme', COUNT(*)
  FROM degerlendirme d JOIN siparis s ON s.siparis_id = d.siparis_id
 WHERE s.durum <> 'teslim_edildi' OR d.zaman <= s.teslim_zamani;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-05', 'Değerlendirme teslimden 7 gün sonra yapılmış', COUNT(*)
  FROM degerlendirme d JOIN siparis s ON s.siparis_id = d.siparis_id
 WHERE d.zaman > s.teslim_zamani + INTERVAL 7 DAY;

-- İK-07: menü kendisini dolaylı olarak da içeremez (ürün ağacında döngü yok)
INSERT INTO denetim (kural, aciklama, ihlal)
WITH RECURSIVE yol (kok, alt, derinlik) AS (
  SELECT menu_id, bilesen_id, 1 FROM menu_icerik
  UNION ALL
  SELECT y.kok, mi.bilesen_id, y.derinlik + 1
    FROM yol y JOIN menu_icerik mi ON mi.menu_id = y.alt
   WHERE y.derinlik < 20 AND y.alt <> y.kok)
SELECT 'İK-07', 'Ürün ağacında döngü (menü kendisini dolaylı içeriyor)', COUNT(DISTINCT kok)
  FROM yol WHERE alt = kok;

-- İK-09: her grupta en az bir seçenek; en çok, gruptaki seçenek sayısını aşmaz
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-09', 'Seçenek grubunun seçeneği en çoktan az', COUNT(*)
  FROM secenek_grubu g
 WHERE g.en_cok > (SELECT COUNT(*) FROM secenek s WHERE s.grup_id = g.grup_id);

-- İK-11: kalemde seçilen seçenek, o ürüne bağlı bir gruptan
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-11', 'Seçenek, ürüne bağlı olmayan bir gruptan', COUNT(*)
  FROM kalem_secenek ks
  JOIN siparis_kalemi k ON k.siparis_id = ks.siparis_id AND k.kalem_no = ks.kalem_no
  JOIN secenek s ON s.secenek_id = ks.secenek_id
 WHERE NOT EXISTS (SELECT 1 FROM urun_secenek_grubu usg WHERE usg.urun_id = k.urun_id AND usg.grup_id = s.grup_id);

-- İK-16: saklanan toplam tutar = ara toplam + teslimat ücreti (KG-05, KG-09)
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-16', 'Saklanan toplam tutar, ara toplam + teslimat ücretine eşit değil', COUNT(*)
  FROM siparis s LEFT JOIN ara_toplam t ON t.siparis_id = s.siparis_id
 WHERE s.toplam_tutar <> COALESCE(t.ara, 0) + s.teslimat_ucreti;

-- İK-19: geçmiş alindi ile siparişin verildiği anda başlar, her adım izinli bir geçiştir,
-- son kayıt siparişin durumudur; teslim kaydının zamanı teslim zamanıdır
DROP TEMPORARY TABLE IF EXISTS gecmis_sirali;
CREATE TEMPORARY TABLE gecmis_sirali AS
SELECT siparis_id, durum, zaman,
       LAG(durum) OVER (PARTITION BY siparis_id ORDER BY zaman) AS onceki,
       ROW_NUMBER() OVER (PARTITION BY siparis_id ORDER BY zaman) AS ilk_sira,
       ROW_NUMBER() OVER (PARTITION BY siparis_id ORDER BY zaman DESC) AS son_sira
  FROM siparis_durum_gecmisi;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-19', 'Geçmiş alindi ile ve sipariş anında başlamıyor', COUNT(*)
  FROM siparis s LEFT JOIN gecmis_sirali g ON g.siparis_id = s.siparis_id AND g.ilk_sira = 1
 WHERE g.durum IS NULL OR g.durum <> 'alindi' OR g.zaman <> s.siparis_zamani;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-19', 'Geçmişte izinsiz geçiş', COUNT(*)
  FROM gecmis_sirali g
 WHERE g.onceki IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM durum_gecisi dg WHERE dg.eski_durum = g.onceki AND dg.yeni_durum = g.durum);

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-19', 'Geçmişin son kaydı siparişin durumu değil', COUNT(*)
  FROM siparis s JOIN gecmis_sirali g ON g.siparis_id = s.siparis_id AND g.son_sira = 1
 WHERE g.durum <> s.durum;

INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-19', 'Teslim kaydının zamanı teslim zamanı değil', COUNT(*)
  FROM siparis s JOIN siparis_durum_gecmisi g ON g.siparis_id = s.siparis_id AND g.durum = 'teslim_edildi'
 WHERE g.zaman <> s.teslim_zamani;

-- İK-23: teslimat ücreti, teslimat bölgesindeki ücretle aynı (veride ücret değişikliği yok)
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-23', 'Siparişteki teslimat ücreti bölgedeki ücretten farklı', COUNT(*)
  FROM siparis s JOIN adres a ON a.adres_id = s.adres_id
  JOIN teslimat_bolgesi tb ON tb.restoran_id = s.restoran_id AND tb.mahalle_id = a.mahalle_id
 WHERE s.teslimat_ucreti <> tb.teslimat_ucreti;

-- İK-26: her siparişin en az bir kalemi var
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'İK-26', 'Kalemsiz sipariş', COUNT(*)
  FROM siparis s WHERE NOT EXISTS (SELECT 1 FROM siparis_kalemi k WHERE k.siparis_id = s.siparis_id);

-- Hacim (#13): ana tablolarda en az 20, sipariş ve kalemde en az 1.000 satır
INSERT INTO denetim (kural, aciklama, ihlal)
SELECT 'Hacim', 'Sipariş ya da sipariş kalemi 1.000 satırın altında',
       (SELECT COUNT(*) FROM siparis) < 1000 OR (SELECT COUNT(*) FROM siparis_kalemi) < 1000;

-- ================================================================ Sonuç
SELECT kural, aciklama, ihlal, IF(ihlal = 0, 'UYGUN', 'İHLAL') AS sonuc FROM denetim ORDER BY sira;

SELECT COUNT(*) AS denetim, SUM(ihlal = 0) AS uygun, SUM(ihlal > 0) AS ihlalli FROM denetim;

SET @d_ihlal = (SELECT COUNT(*) FROM denetim WHERE ihlal > 0);
DROP TEMPORARY TABLE denetim;
DROP TEMPORARY TABLE ara_toplam;
DROP TEMPORARY TABLE gecmis_sirali;

DELIMITER //
BEGIN NOT ATOMIC
  IF @d_ihlal > 0 THEN
    SIGNAL SQLSTATE '45999'
      SET MESSAGE_TEXT = 'Örnek veride kural ihlali var; yukarıdaki denetim tablosuna bakın.';
  END IF;
END //
DELIMITER ;
