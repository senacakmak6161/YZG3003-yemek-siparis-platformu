-- tests/islem_testi.sql: çok adımlı iş işleminin tek transaction olarak yürütülmesi (Ç9)
-- MariaDB 12.3 LTS. kur.sql'den sonra, aynı veritabanında çalışır:
--     mariadb -u root -p --table vt_adi < tests/islem_testi.sql      (Windows'ta cmd ile)
-- ya da istemcinin içinden:  SOURCE tests/islem_testi.sql
--
-- İş: "sipariş ver". Bir sipariş satırı ve üç sipariş kalemi tek transaction içinde eklenir.
--   * Senaryo A: üçüncü kalem kuralı çiğner (miktar 0, İK-08). Yordam hatayı yakalar, ROLLBACK yapar
--     ve hatayı çağırana iletir. Ardından ne sipariş ne de kalemlerinden hiçbirinin kalmadığı denetlenir:
--     ilk iki kalem geçerli olduğu hâlde onlar da geri alınmıştır.
--   * Senaryo B: aynı iş geçerli kalemlerle çalışır ve COMMIT edilir; sipariş ve üç kalem kalıcıdır.
--   * Senaryo C: bütün satırlar geçerli eklenir, ama son adım olan onay (sp_siparis_onayla, KG-31) asgari sepet
--     tutarı aşılmadığı için reddeder (İK-03). Hata son adımda olsa da bütün sipariş geri alınır.
-- İşin son adımı, COMMIT'ten önce V5'teki sp_siparis_onayla çağrısıdır (M4'teki akışla aynı); dosya V5 ister.
--
-- kural_testleri.sql'den farkı: orada bütün testler tek bir dış transaction içinde ROLLBACK ile
-- geri alınır, burada ise gerçek COMMIT ve ROLLBACK sınanır. Bu yüzden dosya kendi verisini kalıcı
-- olarak ekler ve sonunda siler. Kalan test varsa dosya SQLSTATE 45999 hatasıyla biter.

SET NAMES utf8mb4;
SET time_zone = '+03:00';                                     -- KG-18
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';
SET autocommit = 1;

DROP TEMPORARY TABLE IF EXISTS islem_sonuc;
CREATE TEMPORARY TABLE islem_sonuc (
  sira      INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  test      VARCHAR(10)  NOT NULL,
  aciklama  VARCHAR(150) NOT NULL,
  beklenen  VARCHAR(40)  NOT NULL,
  gelen     VARCHAR(40)  NOT NULL,
  sonuc     VARCHAR(6)   NOT NULL
) ENGINE=MEMORY DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS t_islem_siparis_ver;
DROP PROCEDURE IF EXISTS t_islem_dene;

DELIMITER //

-- "Sipariş ver" işi: sipariş ve üç kalem tek transaction'da. Herhangi bir adım hata verirse
-- bütün işlem geri alınır ve hata RESIGNAL ile çağırana iletilir (yutulmaz).
CREATE PROCEDURE t_islem_siparis_ver(IN p_ucuncu_miktar SMALLINT)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti)
    VALUES (@im, @ia, @ir, NOW() - INTERVAL 1 HOUR, 15.00);
    SET @isp = LAST_INSERT_ID();
    INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat)
    VALUES (@isp, 1, @ir, @iu1, 2, 150.00);                   -- geçerli
    INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat)
    VALUES (@isp, 2, @ir, @iu2, 1, 30.00);                    -- geçerli
    INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat)
    VALUES (@isp, 3, @ir, @iu2, p_ucuncu_miktar, 30.00);      -- miktar 0 ise İK-08 reddeder
    CALL sp_siparis_onayla(@isp);                             -- son adım: saat, asgari sepet, en az seçim (KG-31)
  COMMIT;
END //

-- İşi çalıştırır, gelen hata numarasını not eder; sonra sipariş ve kalem sayılarını işlemden
-- önceki sayılarla karşılaştırır.
CREATE PROCEDURE t_islem_dene(IN p_test VARCHAR(10), IN p_aciklama VARCHAR(150),
                              IN p_ucuncu_miktar SMALLINT, IN p_beklenen_hata INT,
                              IN p_beklenen_yeni_siparis INT, IN p_beklenen_yeni_kalem INT)
BEGIN
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_sip_once, v_kal_once, v_sip_sonra, v_kal_sonra INT;

  SELECT COUNT(*) INTO v_sip_once FROM siparis WHERE musteri_id = @im;
  SELECT COUNT(*) INTO v_kal_once FROM siparis_kalemi k JOIN siparis s USING (siparis_id) WHERE s.musteri_id = @im;

  BEGIN
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
      GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO;
    CALL t_islem_siparis_ver(p_ucuncu_miktar);
  END;

  SELECT COUNT(*) INTO v_sip_sonra FROM siparis WHERE musteri_id = @im;
  SELECT COUNT(*) INTO v_kal_sonra FROM siparis_kalemi k JOIN siparis s USING (siparis_id) WHERE s.musteri_id = @im;

  INSERT INTO islem_sonuc (test, aciklama, beklenen, gelen, sonuc) VALUES
    (CONCAT(p_test, '-1'), CONCAT(p_aciklama, ': hata numarası'),
     p_beklenen_hata, v_errno, IF(v_errno = p_beklenen_hata, 'GEÇTİ', 'KALDI')),
    (CONCAT(p_test, '-2'), CONCAT(p_aciklama, ': yeni sipariş / yeni kalem'),
     CONCAT(p_beklenen_yeni_siparis, ' / ', p_beklenen_yeni_kalem),
     CONCAT(v_sip_sonra - v_sip_once, ' / ', v_kal_sonra - v_kal_once),
     IF(v_sip_sonra - v_sip_once = p_beklenen_yeni_siparis
        AND v_kal_sonra - v_kal_once = p_beklenen_yeni_kalem, 'GEÇTİ', 'KALDI'));
END //

DELIMITER ;

-- ================================================================ Fikstür (kalıcı; sonda silinir)
-- Adlar "(işlem testi)" ile biter; V3'teki verilerle çakışmaz.

INSERT INTO il (ad) VALUES ('İl (işlem testi)');                                SET @iil = LAST_INSERT_ID();
INSERT INTO ilce (il_id, ad) VALUES (@iil, 'İlçe (işlem testi)');               SET @iic = LAST_INSERT_ID();
INSERT INTO mahalle (ilce_id, ad) VALUES (@iic, 'Mahalle (işlem testi)');       SET @imh = LAST_INSERT_ID();
INSERT INTO restoran (ad, telefon, asgari_sepet_tutari) VALUES ('Restoran (işlem testi)', '02120000003', 0);  SET @ir = LAST_INSERT_ID();
INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis)
SELECT @ir, g.gun, '00:00:00', '23:59:59'
  FROM (SELECT 1 AS gun UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
        UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7) AS g;
INSERT INTO teslimat_bolgesi (restoran_id, mahalle_id, teslimat_ucreti, tahmini_sure_dk)
VALUES (@ir, @imh, 15.00, 30);
INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@ir, 'Döner (işlem testi)', 150.00, 'tekil', 200);
SET @iu1 = LAST_INSERT_ID();
INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@ir, 'Ayran (işlem testi)', 30.00, 'tekil', 300);
SET @iu2 = LAST_INSERT_ID();
INSERT INTO musteri (eposta, ad, soyad) VALUES ('musteri@islem-testi.test', 'Zeynep', 'Test');  SET @im = LAST_INSERT_ID();
INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan)
VALUES (@im, @imh, 'Ev', 'Test Sk. No:7', TRUE);                                SET @ia = LAST_INSERT_ID();

-- ================================================================ Senaryolar

CALL t_islem_dene('TX-01', 'Üçüncü kalem geçersiz: bütün sipariş geri alınır',      0, 4025, 0, 0);
CALL t_islem_dene('TX-02', 'Bütün kalemler geçerli: sipariş ve kalemler kalıcıdır', 1,    0, 1, 3);
UPDATE restoran SET asgari_sepet_tutari = 10000 WHERE restoran_id = @ir;
CALL t_islem_dene('TX-03', 'Son adımda onay reddeder (asgari sepet): bütün sipariş geri alınır', 1, 45003, 0, 0);
UPDATE restoran SET asgari_sepet_tutari = 0 WHERE restoran_id = @ir;

-- ================================================================ Sonuç ve temizlik

SELECT test, aciklama, beklenen, gelen, sonuc FROM islem_sonuc ORDER BY sira;

SET @t_kalan = (SELECT COUNT(*) FROM islem_sonuc WHERE sonuc = 'KALDI');

-- Silme sırası FK'lere göredir. Kalemler ve durum geçmişi siparişle birlikte silinir (CASCADE).
DELETE FROM siparis          WHERE musteri_id = @im;
DELETE FROM adres            WHERE musteri_id = @im;
DELETE FROM musteri          WHERE musteri_id = @im;
DELETE FROM urun             WHERE restoran_id = @ir;
DELETE FROM restoran         WHERE restoran_id = @ir;       -- çalışma saatleri ve teslimat bölgesi CASCADE
DELETE FROM mahalle          WHERE mahalle_id = @imh;
DELETE FROM ilce             WHERE ilce_id = @iic;
DELETE FROM il               WHERE il_id = @iil;

DROP PROCEDURE t_islem_siparis_ver;
DROP PROCEDURE t_islem_dene;
DROP TEMPORARY TABLE islem_sonuc;

DELIMITER //
BEGIN NOT ATOMIC
  IF @t_kalan > 0 THEN
    SIGNAL SQLSTATE '45999'
      SET MESSAGE_TEXT = 'İşlem testlerinden en az biri KALDI; yukarıdaki sonuç tablosuna bakın.';
  END IF;
END //
DELIMITER ;
