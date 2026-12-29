-- V4__gorunumler.sql: görünümler, özet tablo ve yenileme yordamı (Ç8, K3)
-- MariaDB 12.3 LTS. V3'ten sonra çalışır. Kararlar: KG-34 (özet tablo), KG-35 (güncellenebilir görünüm).

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ================================================================ 1. Görünümler

-- İş sorusu: Hangi sipariş kimden, hangi restorana, hangi mahalle/ilçe/ile verildi; durumu ve tutarı nedir?
-- Sipariş listeleri ile mahalle ve ilçe bazındaki raporların (İK-20) beş birleştirmesini tek yerde tutar.
-- ara_toplam = toplam_tutar - teslimat_ucreti (KG-09). Zamanlar oturumun saat diliminde görünür (KG-18).
CREATE VIEW v_siparis_ozeti AS
SELECT s.siparis_id,
       s.siparis_zamani,
       s.teslim_zamani,
       s.durum,
       d.ad                               AS durum_adi,
       s.musteri_id,
       CONCAT(m.ad, ' ', m.soyad)         AS musteri,
       s.restoran_id,
       r.ad                               AS restoran,
       mh.mahalle_id,
       mh.ad                              AS mahalle,
       ic.ilce_id,
       ic.ad                              AS ilce,
       il.il_id,
       il.ad                              AS il,
       s.toplam_tutar - s.teslimat_ucreti AS ara_toplam,
       s.teslimat_ucreti,
       s.toplam_tutar
  FROM siparis s
  JOIN siparis_durumu d ON d.durum_kodu  = s.durum
  JOIN musteri m        ON m.musteri_id  = s.musteri_id
  JOIN restoran r       ON r.restoran_id = s.restoran_id
  JOIN adres a          ON a.adres_id    = s.adres_id
  JOIN mahalle mh       ON mh.mahalle_id = a.mahalle_id
  JOIN ilce ic          ON ic.ilce_id    = mh.ilce_id
  JOIN il               ON il.il_id      = ic.il_id;

-- İş sorusu: Restoran, tek başına satılan ürünlerini (menüler hariç) nasıl listeler, ekler ve fiyatlar?
-- URUN uzmanlaşmasının TEKIL_URUN alt sınıfıdır (KG-16). Güncellenebilir: INSERT, UPDATE ve DELETE urun tablosuna gider.
-- WITH CHECK OPTION, görünüm üzerinden menü eklenmesini ya da ürünün menüye çevrilmesini reddeder (1369).
CREATE VIEW v_tekil_urun AS
SELECT urun_id, restoran_id, ad, aciklama, fiyat, tur, porsiyon_gram
  FROM urun
 WHERE tur = 'tekil'
  WITH CASCADED CHECK OPTION;

-- İş sorusu: Restoranların puanı, teslim ettiği sipariş sayısı ve ortalama teslim süresi nedir?
-- Hiç siparişi ya da değerlendirmesi olmayan restoran da listelenir; ortalamaları NULL olur.
CREATE VIEW v_restoran_karnesi AS
SELECT r.restoran_id,
       r.ad                                                                    AS restoran,
       COUNT(s.siparis_id)                                                     AS teslim_edilen_siparis,
       COUNT(dg.degerlendirme_id)                                              AS degerlendirme_sayisi,
       ROUND(AVG(dg.puan), 2)                                                  AS ortalama_puan,
       ROUND(AVG(TIMESTAMPDIFF(MINUTE, s.siparis_zamani, s.teslim_zamani)), 1) AS ortalama_teslim_dk
  FROM restoran r
  LEFT JOIN siparis s        ON s.restoran_id = r.restoran_id AND s.durum = 'teslim_edildi'
  LEFT JOIN degerlendirme dg ON dg.siparis_id = s.siparis_id
 GROUP BY r.restoran_id, r.ad;

-- ================================================================ 2. Özet tablo
-- MariaDB'de somutlaştırılmış görünüm yoktur; yerine tablo + yenileme yordamı kullanılır (KG-34).

-- İş sorusu: Hangi restoran, hangi ilçeden, hangi gün ne kadar ciro yaptı?
-- Yalnız teslim edilmiş siparişler sayılır. Gün, siparişin verildiği gündür (Türkiye saati).
CREATE TABLE ozet_gunluk_ciro (
  gun              DATE NOT NULL,
  restoran_id      INT NOT NULL,
  ilce_id          INT NOT NULL,
  siparis_sayisi   INT NOT NULL,
  urun_cirosu      DECIMAL(12,2) NOT NULL,
  teslimat_geliri  DECIMAL(12,2) NOT NULL,
  toplam_ciro      DECIMAL(12,2) NOT NULL,
  yenilenme_zamani TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_ozet_gunluk_ciro PRIMARY KEY (gun, restoran_id, ilce_id),
  CONSTRAINT ck_ozet_gunluk_ciro_toplam CHECK (toplam_ciro = urun_cirosu + teslimat_geliri),
  CONSTRAINT fk_ozet_gunluk_ciro_restoran FOREIGN KEY (restoran_id)
    REFERENCES restoran (restoran_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  CONSTRAINT fk_ozet_gunluk_ciro_ilce FOREIGN KEY (ilce_id)
    REFERENCES ilce (ilce_id) ON DELETE CASCADE ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

DELIMITER //

-- Verilen gün aralığını (iki uç dahil) silip siparişlerden yeniden hesaplar; NULL uç sınırsızdır.
-- Aynı aralık için kaç kez çalıştırılırsa çalıştırılsın sonuç aynıdır. Okuyanlar yarım yenilenmiş tablo görmez (tek transaction).
--   CALL sp_ozet_gunluk_ciro_yenile(NULL, NULL);                              -- tamamı
--   CALL sp_ozet_gunluk_ciro_yenile(CURDATE() - INTERVAL 1 DAY, CURDATE());   -- dün ve bugün
CREATE PROCEDURE sp_ozet_gunluk_ciro_yenile(IN p_baslangic DATE, IN p_bitis DATE)
MODIFIES SQL DATA
BEGIN
  -- Açık transaction varsa ona katılır, yoksa kendi transaction'ını açıp kapatır.
  DECLARE v_kendi_islemi BOOLEAN DEFAULT (@@in_transaction = 0 AND @@autocommit = 1);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    -- Kilitlenme (1213) gibi hatalar bütün transaction'ı geri alır; o zaman SAVEPOINT de kalmaz.
    IF v_kendi_islemi THEN ROLLBACK;
    ELSEIF @@in_transaction = 1 THEN ROLLBACK TO SAVEPOINT sp_ozet_yenile;
    END IF;
    RESIGNAL;
  END;

  IF v_kendi_islemi THEN START TRANSACTION; ELSE SAVEPOINT sp_ozet_yenile; END IF;

  DELETE FROM ozet_gunluk_ciro
   WHERE (p_baslangic IS NULL OR gun >= p_baslangic)
     AND (p_bitis     IS NULL OR gun <= p_bitis);

  INSERT INTO ozet_gunluk_ciro (gun, restoran_id, ilce_id, siparis_sayisi, urun_cirosu, teslimat_geliri, toplam_ciro)
  SELECT t.gun, t.restoran_id, t.ilce_id, COUNT(*), SUM(t.ara_toplam), SUM(t.teslimat_ucreti), SUM(t.toplam_tutar)
    FROM (SELECT DATE(CONVERT_TZ(siparis_zamani, @@session.time_zone, '+03:00')) AS gun,
                 restoran_id, ilce_id, ara_toplam, teslimat_ucreti, toplam_tutar
            FROM v_siparis_ozeti
           WHERE durum = 'teslim_edildi') t
   WHERE (p_baslangic IS NULL OR t.gun >= p_baslangic)
     AND (p_bitis     IS NULL OR t.gun <= p_bitis)
   GROUP BY t.gun, t.restoran_id, t.ilce_id;

  IF v_kendi_islemi THEN COMMIT; ELSE RELEASE SAVEPOINT sp_ozet_yenile; END IF;
END //

DELIMITER ;

-- İlk doldurma
CALL sp_ozet_gunluk_ciro_yenile(NULL, NULL);
