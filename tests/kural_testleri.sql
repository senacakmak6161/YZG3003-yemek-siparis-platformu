-- tests/kural_testleri.sql: iş kurallarının testleri (Ç9)
-- MariaDB 12.3 LTS. kur.sql'den sonra, aynı veritabanında çalışır:
--     mariadb -u root -p vt_adi < tests\kural_testleri.sql      (Windows'ta cmd ile; PowerShell '<' desteklemez)
-- ya da istemcinin içinden:  SOURCE tests/kural_testleri.sql
--
-- Nasıl çalışır?
--   * Her test bir SQL cümlesini çalıştırır; MariaDB'nin döndürdüğü hata numarasını ve reddeden kısıtın
--     adını beklenenle karşılaştırır.
--     Olumlu testlerde (T-NNa) beklenen 0'dır: cümle hatasız çalışmalıdır.
--     Olumsuz testlerde kuralı çiğneyen cümle, izlenebilirlik tablosundaki hata koduyla reddedilmelidir.
--   * Testlerin kendi verisi (fikstür) tek bir transaction içinde eklenir ve sonda ROLLBACK ile geri alınır.
--     Örnek veri (V3) yüklü olsun olmasın aynı sonucu verir ve veritabanında iz bırakmaz.
--   * Sonuç tablosu ekrana basılır. Kalan test varsa dosya SQLSTATE 45999 ile hata vererek biter.
--
-- Kapsam: 28 kuralın hepsi. K2 bölümü bildirimsel kısıtlarla sağlanan 17 kuralı, K3 bölümü V5'teki tetikleyici,
-- fonksiyon ve yordamlarla sağlanan 11 kuralı (ve İK-07, İK-09'un kısıtla sağlanamayan yönlerini) sınar.
-- K3 bölümü V5 kurulu olmalıdır. Test kimlikleri ve beklenen hatalar: docs/kural_izlenebilirlik.md

SET NAMES utf8mb4;
SET time_zone = '+03:00';                                     -- KG-18
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ================================================================ Test düzeneği

DROP TEMPORARY TABLE IF EXISTS test_sonuc;
-- MEMORY motoru transaction'a katılmaz: sondaki ROLLBACK sonuçları silmez.
CREATE TEMPORARY TABLE test_sonuc (
  sira      INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  test      VARCHAR(10)  NOT NULL,
  aciklama  VARCHAR(120) NOT NULL,
  beklenen  INT          NOT NULL,
  gelen     INT          NOT NULL,
  sonuc     VARCHAR(6)   NOT NULL,
  ileti     VARCHAR(600) NULL
) ENGINE=MEMORY DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS t_hata;
DROP PROCEDURE IF EXISTS t_kabul;
DROP PROCEDURE IF EXISTS t_siparis;
DROP PROCEDURE IF EXISTS t_teslim_et;
DROP PROCEDURE IF EXISTS t_dogru;

DELIMITER //

-- p_sql cümlesini çalıştırır; gelen hata numarası p_beklenen ise test geçer (0 = hata beklenmiyor).
-- p_nesne verilirse reddi o nesnenin yaptığı da denetlenir: hata iletisinde kısıt adı (`ck_…`, `fk_…`,
-- 'uq_…'), PK için 'PRIMARY', NOT NULL için sütun adı geçmelidir (KG-22). Böylece doğru numarayı
-- yanlış bir kısıt verirse de test KALDI olur.
-- Bütün hatalar yakalanır ama yutulmaz: gelen numara ve ileti sonuç tablosuna yazılır,
-- beklenmeyen her hata (yazım hatası 1064 dahil) testi KALDI yapar.
CREATE PROCEDURE t_hata(IN p_test VARCHAR(10), IN p_aciklama VARCHAR(120),
                        IN p_sql TEXT, IN p_beklenen INT, IN p_nesne VARCHAR(64))
BEGIN
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_ileti VARCHAR(512) DEFAULT NULL;   -- MariaDB iletileri en çok 512 karakter
  DECLARE v_gecti BOOLEAN;
  DECLARE v_sayi, v_i, v_no INT DEFAULT 0;
  DECLARE v_metin VARCHAR(512);
  -- Yordamın ROLLBACK TO SAVEPOINT'i, transaction'a katılmayan sonuç tablosu yüzünden 1196 uyarısı ekler.
  -- Uyarı asıl hatanın önüne geçebildiği için 1196 dışındaki ilk koşul alınır.
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS v_sayi = NUMBER;
    SET v_i = 1;
    WHILE v_i <= v_sayi AND v_errno = 0 DO
      GET DIAGNOSTICS CONDITION v_i v_no = MYSQL_ERRNO, v_metin = MESSAGE_TEXT;
      IF v_no <> 1196 THEN SET v_errno = v_no, v_ileti = v_metin; END IF;
      SET v_i = v_i + 1;
    END WHILE;
  END;

  SET @t_sql = p_sql;
  PREPARE t_cumle FROM @t_sql;
  IF v_errno = 0 THEN
    EXECUTE t_cumle;
    DEALLOCATE PREPARE t_cumle;
  END IF;

  SET v_gecti = (v_errno = p_beklenen)
            AND (p_nesne IS NULL
                 OR LOCATE(CONCAT('`', p_nesne, '`'), v_ileti) > 0
                 OR LOCATE(CONCAT('''', p_nesne, ''''), v_ileti) > 0);

  INSERT INTO test_sonuc (test, aciklama, beklenen, gelen, sonuc, ileti)
  VALUES (p_test, p_aciklama, p_beklenen, v_errno, IF(v_gecti, 'GEÇTİ', 'KALDI'),
          IF(v_gecti, NULL, CONCAT(IF(p_nesne IS NULL, '', CONCAT('beklenen nesne: ', p_nesne, ' · ')),
                                   COALESCE(v_ileti, 'hata yok'))));
END //

CREATE PROCEDURE t_kabul(IN p_test VARCHAR(10), IN p_aciklama VARCHAR(120), IN p_sql TEXT)
BEGIN
  CALL t_hata(p_test, p_aciklama, p_sql, 0, NULL);
END //

-- Fikstür müşterisinin adresinden fikstür restoranına 'alindi' durumunda sipariş açar; kimliği @sp'ye yazar.
-- Sipariş zamanı 2 saat öncedir. V5'teki başlangıç, bölge ve ücret tetikleyicileriyle de uyumludur.
CREATE PROCEDURE t_siparis(IN p_kurye INT)
BEGIN
  INSERT INTO siparis (musteri_id, adres_id, restoran_id, kurye_id, siparis_zamani, teslimat_ucreti)
  VALUES (@m1, @a1, @r1, p_kurye, NOW() - INTERVAL 2 HOUR, 15.00);
  SET @sp = LAST_INSERT_ID();
END //

-- @sp siparişini izinli geçişlerle teslim eder (alindi → hazirlaniyor → yolda → teslim_edildi).
CREATE PROCEDURE t_teslim_et()
BEGIN
  UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp;
  UPDATE siparis SET durum = 'yolda'        WHERE siparis_id = @sp;
  UPDATE siparis SET durum = 'teslim_edildi', teslim_zamani = NOW() - INTERVAL 1 HOUR
   WHERE siparis_id = @sp;
END //

-- p_kosul doğru (1) ise test geçer. Değer testleri içindir: hata vermemesi gereken bir işlemin sonucunu denetler
-- (ör. toplam tutarın güncellenmesi). Koşul hata verirse ya da NULL dönerse test KALDI olur.
CREATE PROCEDURE t_dogru(IN p_test VARCHAR(10), IN p_aciklama VARCHAR(120), IN p_kosul TEXT)
BEGIN
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_ileti VARCHAR(512) DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_ileti = MESSAGE_TEXT;

  SET @t_kosul = NULL;
  SET @t_sql = CONCAT('SET @t_kosul = (', p_kosul, ')');
  PREPARE t_cumle FROM @t_sql;
  IF v_errno = 0 THEN
    EXECUTE t_cumle;
    DEALLOCATE PREPARE t_cumle;
  END IF;

  INSERT INTO test_sonuc (test, aciklama, beklenen, gelen, sonuc, ileti)
  VALUES (p_test, p_aciklama, 1, COALESCE(@t_kosul, -1), IF(v_errno = 0 AND @t_kosul = 1, 'GEÇTİ', 'KALDI'),
          IF(v_errno = 0 AND @t_kosul = 1, NULL,
             COALESCE(v_ileti, CONCAT('koşul sağlanmadı: ', p_kosul))));
END //

DELIMITER ;

-- ================================================================ Fikstür
-- Adlar "(test)" ile biter; V3'teki gerçek verilerle UNIQUE çakışması olmaz.

START TRANSACTION;

INSERT INTO il (ad) VALUES ('İl (test)');                                 SET @il1 = LAST_INSERT_ID();
INSERT INTO ilce (il_id, ad) VALUES (@il1, 'İlçe A (test)');              SET @ic1 = LAST_INSERT_ID();
INSERT INTO ilce (il_id, ad) VALUES (@il1, 'İlçe B (test)');              SET @ic2 = LAST_INSERT_ID();
INSERT INTO mahalle (ilce_id, ad) VALUES (@ic1, 'Mahalle A (test)');      SET @mh1 = LAST_INSERT_ID();

-- İki restoran: r1 her gün açık ve mh1'e teslimat yapar; r2 "başka restoran" testleri içindir.
INSERT INTO restoran (ad, telefon, asgari_sepet_tutari) VALUES ('Restoran 1 (test)', '02120000001', 0);  SET @r1 = LAST_INSERT_ID();
INSERT INTO restoran (ad, telefon, asgari_sepet_tutari) VALUES ('Restoran 2 (test)', '02120000002', 0);  SET @r2 = LAST_INSERT_ID();
INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis)
SELECT @r1, g.gun, '00:00:00', '23:59:59'
  FROM (SELECT 1 AS gun UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4
        UNION ALL SELECT 5 UNION ALL SELECT 6) AS g;                      -- pazar (7) T-18a'da eklenir
INSERT INTO teslimat_bolgesi (restoran_id, mahalle_id, teslimat_ucreti, tahmini_sure_dk)
VALUES (@r1, @mh1, 15.00, 30);

INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Döner (test)', 150.00, 'tekil', 200);
SET @u1 = LAST_INSERT_ID();
INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Ayran (test)',  30.00, 'tekil', 300);
SET @u2 = LAST_INSERT_ID();
INSERT INTO urun (restoran_id, ad, fiyat, tur, kisi_sayisi)   VALUES (@r1, 'Döner Menü (test)', 170.00, 'menu', 1);
SET @mn1 = LAST_INSERT_ID();
INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r2, 'Pide (test)',  120.00, 'tekil', 350);
SET @u3 = LAST_INSERT_ID();

INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (@r1, 'Sos (test)', 0, 2);  SET @g1 = LAST_INSERT_ID();
INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (@r2, 'Sos (test)', 0, 2);  SET @g2 = LAST_INSERT_ID();

INSERT INTO musteri (eposta, ad, soyad) VALUES ('musteri1@kural-testi.test', 'Ayşe', 'Test');  SET @m1 = LAST_INSERT_ID();
INSERT INTO musteri (eposta, ad, soyad) VALUES ('musteri2@kural-testi.test', 'Mehmet', 'Test');  SET @m2 = LAST_INSERT_ID();
INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan)
VALUES (@m1, @mh1, 'Ev', 'Test Sk. No:1', TRUE);                          SET @a1 = LAST_INSERT_ID();
INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan)
VALUES (@m2, @mh1, 'Ev', 'Test Sk. No:2', FALSE);                         SET @a2 = LAST_INSERT_ID();

INSERT INTO kurye (ad, telefon) VALUES ('Kurye (test)', '05000000000');   SET @k1 = LAST_INSERT_ID();

-- ================================================================ İK-06: ürün tek restorana ait, restoranda ad tekil

CALL t_kabul('T-06a', 'Restorana yeni ürün eklenir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Lahmacun (test)', 80, 'tekil', 150)");
CALL t_hata ('T-06b', 'Aynı restoranda aynı adlı ikinci ürün reddedilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Döner (test)', 160, 'tekil', 200)", 1062, 'uq_urun_restoran_ad');
CALL t_hata ('T-06c', 'Olmayan restorana ürün reddedilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (-1, 'Hayalet (test)', 10, 'tekil', 100)", 1452, 'fk_urun_restoran');
CALL t_kabul('T-06d', 'Aynı ad başka restoranda kullanılabilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r2, 'Döner (test)', 140, 'tekil', 200)");

-- ================================================================ İK-07: yalnız menünün bileşeni olur, kendini içeremez
-- Dolaylı döngü (T-07c) V5'teki tetikleyiciyle K3'te sınanacak.

CALL t_kabul('T-07a', 'Menüye aynı restoranın tekil ürünleri eklenir',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) VALUES (@mn1, @u1, @r1, 1), (@mn1, @u2, @r1, 1)");
CALL t_hata ('T-07b', 'Menü kendisini bileşen olarak içeremez',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) VALUES (@mn1, @mn1, @r1, 1)", 4025, 'ck_menu_icerik_kendisi');
CALL t_hata ('T-07d', 'Tekil ürüne bileşen eklenemez',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) VALUES (@u1, @u2, @r1, 1)", 1452, 'fk_menu_icerik_menu');
CALL t_hata ('T-07e', 'Bileşeni olan menü tekil ürüne çevrilemez',
  "UPDATE urun SET tur = 'tekil', porsiyon_gram = 500, kisi_sayisi = NULL WHERE urun_id = @mn1", 1451, 'fk_menu_icerik_menu');

-- ================================================================ İK-08: tutarlar negatif olamaz, miktarlar en az 1

CALL t_kabul('T-08a', 'Sıfır fiyat ve sıfır teslimat ücreti kabul edilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'İkram Çay (test)', 0, 'tekil', 100)");
CALL t_hata ('T-08b', 'Negatif ürün fiyatı reddedilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Eksi (test)', -1, 'tekil', 100)", 4025, 'ck_urun_fiyat');
CALL t_siparis(NULL);
CALL t_hata ('T-08c', 'Sipariş kaleminde sıfır miktar reddedilir',
  "INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp, 1, @r1, @u1, 0, 150)", 4025, 'ck_siparis_kalemi_miktar');
CALL t_hata ('T-08d', 'Negatif seçenek ek fiyatı reddedilir',
  "INSERT INTO secenek (grup_id, ad, ek_fiyat) VALUES (@g1, 'Eksi sos (test)', -5)", 4025, 'ck_secenek_ek_fiyat');
CALL t_hata ('T-08e', 'Menüde sıfır bileşen miktarı reddedilir',
  "UPDATE menu_icerik SET miktar = 0 WHERE menu_id = @mn1 AND bilesen_id = @u1", 4025, 'ck_menu_icerik_miktar');
CALL t_hata ('T-08f', 'Negatif asgari sepet tutarı reddedilir',
  "UPDATE restoran SET asgari_sepet_tutari = -10 WHERE restoran_id = @r1", 4025, 'ck_restoran_asgari_sepet');
CALL t_hata ('T-08g', 'Sıfır dakikalık teslim süresi reddedilir',
  "UPDATE teslimat_bolgesi SET tahmini_sure_dk = 0 WHERE restoran_id = @r1 AND mahalle_id = @mh1", 4025, 'ck_teslimat_bolgesi_sure');

-- ================================================================ İK-09: 0 ≤ en az ≤ en çok, en çok ≥ 1
-- Seçenek sayısı denetimi (T-09c) K3'te.

CALL t_kabul('T-09a', 'Geçerli sınırlı seçenek grubu eklenir (tam 1 seçim)',
  "INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (@r1, 'Boyut (test)', 1, 1)");
CALL t_hata ('T-09b', 'En az, en çoktan büyük olamaz',
  "INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (@r1, 'Ters (test)', 3, 2)", 4025, 'ck_secenek_grubu_sinir');
CALL t_hata ('T-09d', 'En çok sıfır olamaz',
  "INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (@r1, 'Boş (test)', 0, 0)", 4025, 'ck_secenek_grubu_sinir');

-- ================================================================ İK-10: kalemdeki ürün siparişin restoranına ait

CALL t_kabul('T-10a', 'Siparişe kendi restoranının ürünü eklenir',
  "INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp, 1, @r1, @u1, 2, 150)");
CALL t_hata ('T-10b', 'Siparişe başka restoranın ürünü eklenemez',
  "INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp, 2, @r1, @u3, 1, 120)", 1452, 'fk_siparis_kalemi_urun');
CALL t_hata ('T-10c', 'Kalemin restoranı siparişinkinden farklı olamaz',
  "INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp, 3, @r2, @u3, 1, 120)", 1452, 'fk_siparis_kalemi_siparis');

-- ================================================================ İK-12: teslim zamanı sipariş zamanından sonra
-- Siparişler 'alindi' ile açılır, izinli geçişlerle ilerletilir; ihlal son UPDATE'tedir (K3 uyumu).

CALL t_siparis(@k1);
CALL t_kabul('T-12a', 'Sipariş zamanından sonra teslim kabul edilir', "CALL t_teslim_et()");
CALL t_siparis(@k1);
UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp;
UPDATE siparis SET durum = 'yolda'        WHERE siparis_id = @sp;
CALL t_hata ('T-12b', 'Sipariş zamanından önce teslim reddedilir',
  "UPDATE siparis SET durum = 'teslim_edildi', teslim_zamani = siparis_zamani - INTERVAL 1 HOUR WHERE siparis_id = @sp", 4025, 'ck_siparis_zaman');

-- ================================================================ İK-13: yolda / teslim edildi siparişin kuryesi olur

CALL t_siparis(NULL);
UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp;
CALL t_hata ('T-13b', 'Kuryesiz sipariş yola çıkamaz',
  "UPDATE siparis SET durum = 'yolda' WHERE siparis_id = @sp", 4025, 'ck_siparis_kurye');
CALL t_kabul('T-13a', 'Kurye atanınca sipariş yola çıkar',
  "UPDATE siparis SET durum = 'yolda', kurye_id = @k1 WHERE siparis_id = @sp");
CALL t_hata ('T-13c', 'Yoldaki siparişin kuryesi kaldırılamaz',
  "UPDATE siparis SET kurye_id = NULL WHERE siparis_id = @sp", 4025, 'ck_siparis_kurye');

-- ================================================================ İK-14: e-posta tekil (büyük/küçük harf duyarsız)

CALL t_kabul('T-14a', 'Yeni e-postayla müşteri kaydolur',
  "INSERT INTO musteri (eposta, ad, soyad) VALUES ('yeni@kural-testi.test', 'Ali', 'Test')");
CALL t_hata ('T-14b', 'Aynı e-posta ikinci kez kullanılamaz',
  "INSERT INTO musteri (eposta, ad, soyad) VALUES ('musteri1@kural-testi.test', 'Veli', 'Test')", 1062, 'uq_musteri_eposta');
CALL t_hata ('T-14c', 'Yalnız harf büyüklüğü farklı e-posta da reddedilir',
  "INSERT INTO musteri (eposta, ad, soyad) VALUES ('MUSTERI1@Kural-Testi.TEST', 'Veli', 'Test')", 1062, 'uq_musteri_eposta');

-- ================================================================ İK-15: puan 1–5
-- Değerlendirmeler teslim edilmiş, 7 günü geçmemiş siparişe yazılır (K3'teki İK-05 tetikleyicisiyle uyum).

CALL t_siparis(@k1);  CALL t_teslim_et();
CALL t_kabul('T-15a', 'Puanı 5 olan değerlendirme kabul edilir',
  "INSERT INTO degerlendirme (siparis_id, puan, yorum) VALUES (@sp, 5, 'Sıcak geldi')");
CALL t_siparis(@k1);  CALL t_teslim_et();
CALL t_hata ('T-15b', 'Puan 6 reddedilir',
  "INSERT INTO degerlendirme (siparis_id, puan) VALUES (@sp, 6)", 4025, 'ck_degerlendirme_puan');
CALL t_hata ('T-15c', 'Puan 0 reddedilir',
  "INSERT INTO degerlendirme (siparis_id, puan) VALUES (@sp, 0)", 4025, 'ck_degerlendirme_puan');

-- ================================================================ İK-17: teslim adresi siparişi verenin adresi

CALL t_kabul('T-17a', 'Müşteri kendi adresine sipariş verir',
  "INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti) VALUES (@m1, @a1, @r1, NOW() - INTERVAL 1 HOUR, 15)");
CALL t_hata ('T-17b', 'Başka müşterinin adresine sipariş verilemez',
  "INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti) VALUES (@m1, @a2, @r1, NOW() - INTERVAL 1 HOUR, 15)", 1452, 'fk_siparis_adres');

-- ================================================================ İK-18: günde tek çalışma saati, açılış ≠ kapanış

CALL t_kabul('T-18a', 'Gece yarısını geçen saat (18:00–02:00) kabul edilir',
  "INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis) VALUES (@r1, 7, '18:00', '02:00')");
CALL t_hata ('T-18b', 'Aynı güne ikinci çalışma saati reddedilir',
  "INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis) VALUES (@r1, 1, '10:00', '14:00')", 1062, 'PRIMARY');
CALL t_hata ('T-18c', 'Açılış ve kapanış aynı olamaz',
  "INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis) VALUES (@r2, 1, '09:00', '09:00')", 4025, 'ck_calisma_saati_ayni');
CALL t_hata ('T-18d', 'Geçersiz gün numarası (8) reddedilir',
  "INSERT INTO calisma_saati (restoran_id, gun, acilis, kapanis) VALUES (@r2, 8, '09:00', '22:00')", 4025, 'ck_calisma_saati_gun');

-- ================================================================ İK-20 (V10): il → ilçe → mahalle

CALL t_kabul('T-20a', 'İlçeye bağlı mahalle eklenir',
  "INSERT INTO mahalle (ilce_id, ad) VALUES (@ic2, 'Mahalle B (test)')");
CALL t_hata ('T-20b', 'Olmayan ilçeye mahalle reddedilir',
  "INSERT INTO mahalle (ilce_id, ad) VALUES (-1, 'Sahipsiz (test)')", 1452, 'fk_mahalle_ilce');
CALL t_hata ('T-20c', 'Aynı ilçede aynı adlı ikinci mahalle reddedilir',
  "INSERT INTO mahalle (ilce_id, ad) VALUES (@ic1, 'Mahalle A (test)')", 1062, 'uq_mahalle_ilce_ad');
CALL t_kabul('T-20d', 'Aynı mahalle adı başka ilçede kullanılabilir',
  "INSERT INTO mahalle (ilce_id, ad) VALUES (@ic2, 'Mahalle A (test)')");
CALL t_hata ('T-20e', 'Olmayan mahalleye adres reddedilir',
  "INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres) VALUES (@m1, -1, 'İş', 'Yok Sk.')", 1452, 'fk_adres_mahalle');
CALL t_hata ('T-20f', 'Mahallesi olan ilçe silinemez',
  "DELETE FROM ilce WHERE ilce_id = @ic1", 1451, 'fk_mahalle_ilce');

-- ================================================================ İK-21: ürüne yalnız kendi restoranının seçenek grubu

CALL t_kabul('T-21a', 'Ürüne kendi restoranının grubu bağlanır',
  "INSERT INTO urun_secenek_grubu (urun_id, grup_id, restoran_id) VALUES (@u1, @g1, @r1)");
CALL t_hata ('T-21b', 'Ürüne başka restoranın grubu bağlanamaz',
  "INSERT INTO urun_secenek_grubu (urun_id, grup_id, restoran_id) VALUES (@u1, @g2, @r1)", 1452, 'fk_urun_secenek_grubu_grup');

-- ================================================================ İK-22: geçerli durum; teslim zamanı ancak teslimde dolu

CALL t_siparis(@k1);
CALL t_kabul('T-22a', 'Geçerli duruma geçiş kabul edilir',
  "UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp");
CALL t_hata ('T-22b', 'Tanımsız durum reddedilir',
  "UPDATE siparis SET durum = 'kayip' WHERE siparis_id = @sp", 1452, 'fk_siparis_durum');
UPDATE siparis SET durum = 'yolda' WHERE siparis_id = @sp;
CALL t_hata ('T-22c', 'Teslim zamanı olmadan "teslim edildi" reddedilir',
  "UPDATE siparis SET durum = 'teslim_edildi' WHERE siparis_id = @sp", 4025, 'ck_siparis_durum_teslim');
CALL t_hata ('T-22d', 'Teslim edilmemiş siparişe teslim zamanı yazılamaz',
  "UPDATE siparis SET teslim_zamani = NOW() WHERE siparis_id = @sp", 4025, 'ck_siparis_durum_teslim');

-- ================================================================ İK-24: en çok bir varsayılan adres

CALL t_hata ('T-24b', 'İkinci varsayılan adres reddedilir',
  "INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan) VALUES (@m1, @mh1, 'İş', 'Test Sk. No:3', TRUE)", 1062, 'uq_adres_varsayilan');
CALL t_kabul('T-24c', 'Birden çok varsayılan olmayan adres kabul edilir',
  "INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan) VALUES (@m1, @mh1, 'İş', 'Test Sk. No:4', FALSE), (@m1, @mh1, 'Yazlık', 'Test Sk. No:5', FALSE)");
CALL t_kabul('T-24a', 'Varsayılan adresi olmayan müşteri varsayılan adres ekler',
  "INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan) VALUES (@m2, @mh1, 'İş', 'Test Sk. No:6', TRUE)");

-- ================================================================ İK-25: ürün ya tekil ya menü

CALL t_kabul('T-25a', 'Kişi sayılı menü eklenir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, kisi_sayisi) VALUES (@r1, 'Aile Menü (test)', 400, 'menu', 4)");
CALL t_hata ('T-25b', 'Geçersiz tür reddedilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Paket (test)', 50, 'paket', 100)", 4025, 'ck_urun_tur');
CALL t_hata ('T-25c', 'Türü boş ürün reddedilir',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram) VALUES (@r1, 'Belirsiz (test)', 50, NULL, 100)", 1048, 'tur');
CALL t_hata ('T-25d', 'Menüde porsiyon gramajı olamaz',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram, kisi_sayisi) VALUES (@r1, 'Karışık (test)', 50, 'menu', 100, 1)", 4025, 'ck_urun_alt_sinif');
CALL t_hata ('T-25e', 'Tekil ürünün porsiyon gramajı boş olamaz',
  "INSERT INTO urun (restoran_id, ad, fiyat, tur) VALUES (@r1, 'Gramajsız (test)', 50, 'tekil')", 4025, 'ck_urun_alt_sinif');

-- ================================================================ İK-27: menü bileşenleri aynı restoranın ürünleri

CALL t_kabul('T-27a', 'Menüye aynı restoranın menüsü eklenir (iç içe menü)',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) SELECT urun_id, @mn1, @r1, 2 FROM urun WHERE restoran_id = @r1 AND ad = 'Aile Menü (test)'");
CALL t_hata ('T-27b', 'Menüye başka restoranın ürünü eklenemez',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) VALUES (@mn1, @u3, @r1, 1)", 1452, 'fk_menu_icerik_bilesen');

-- ================================================================ K3: tetikleyici, fonksiyon ve yordamlarla sağlanan kurallar
-- Bu bölüm V5 kurulu olmalıdır. Tetikleyiciler fiyatı, teslimat ücretini, toplamı ve değerlendirme zamanını kendisi
-- yazar (KG-32): eklemede gönderilen değerler yok sayılır. Tarihli sipariş anları +03:00 yerel saattir (KG-18).

-- K3 fikstürü: teslimat bölgesi dışında bir mahalle ve adres; yordamla eklenen iki seçenek grubu.
INSERT INTO mahalle (ilce_id, ad) VALUES (@ic2, 'Mahalle C (test)');      SET @mh2 = LAST_INSERT_ID();
INSERT INTO adres (musteri_id, mahalle_id, baslik, acik_adres, varsayilan)
VALUES (@m1, @mh2, 'Yazlık', 'Test Sk. No:9', FALSE);                     SET @a3 = LAST_INSERT_ID();

-- ---------------------------------------------------------------- İK-09: seçenek sayısı (yordam ve tetikleyici)

CALL t_kabul('T-09e', 'Seçenek grubu seçenekleriyle yordamla eklenir',
  "CALL sp_secenek_grubu_ekle(@r1, 'Sos K3 (test)', 0, 2, '[{""ad"": ""Acı (test)"", ""ek_fiyat"": 5}, {""ad"": ""Ketçap (test)""}, {""ad"": ""Mayonez (test)""}]', @gS)");
CALL t_kabul('T-09f', 'Zorunlu tek seçimli grup yordamla eklenir',
  "CALL sp_secenek_grubu_ekle(@r1, 'Boyut K3 (test)', 1, 1, '[{""ad"": ""Küçük (test)""}, {""ad"": ""Büyük (test)"", ""ek_fiyat"": 10}]', @gB)");
CALL t_hata ('T-09c', 'En çok, gruptaki seçenek sayısını aşamaz (yordam)',
  "CALL sp_secenek_grubu_ekle(@r1, 'Eksik (test)', 0, 3, '[{""ad"": ""Tek (test)""}]', @gX)", 45009, NULL);
CALL t_dogru('T-09g', 'Reddedilen yordam grubu yarım bırakmaz',
  "NOT EXISTS (SELECT 1 FROM secenek_grubu WHERE restoran_id = @r1 AND ad = 'Eksik (test)')");
CALL t_hata ('T-09h', 'Seçenek silinince en çok sayısının altına inilemez (3 seçenek, en çok 2)',
  "DELETE FROM secenek WHERE grup_id = @gS AND ad IN ('Ketçap (test)', 'Mayonez (test)')", 45009, NULL);

SET @sAci    = (SELECT secenek_id FROM secenek WHERE grup_id = @gS AND ad = 'Acı (test)');
SET @sKetcap = (SELECT secenek_id FROM secenek WHERE grup_id = @gS AND ad = 'Ketçap (test)');
SET @sMayo   = (SELECT secenek_id FROM secenek WHERE grup_id = @gS AND ad = 'Mayonez (test)');
SET @sBuyuk  = (SELECT secenek_id FROM secenek WHERE grup_id = @gB AND ad = 'Büyük (test)');
INSERT INTO urun_secenek_grubu (urun_id, grup_id, restoran_id) VALUES (@u1, @gS, @r1), (@u2, @gB, @r1);

-- ---------------------------------------------------------------- İK-01: menü fiyatı ≤ bileşen toplamı

CALL t_kabul('T-01a', 'Bileşen toplamını aşmayan menü yordamla eklenir',
  "CALL sp_menu_ekle(@r1, 'K3 Menü (test)', NULL, 170, 1, CONCAT('[{""urun_id"": ', @u1, '}, {""urun_id"": ', @u2, '}]'), @mk3)");
CALL t_hata ('T-01b', 'Menü fiyatı bileşen toplamını aşamaz',
  "CALL sp_menu_ekle(@r1, 'Pahalı Menü (test)', NULL, 500, 1, CONCAT('[{""urun_id"": ', @u1, '}, {""urun_id"": ', @u2, '}]'), @mx)", 45001, NULL);
CALL t_dogru('T-01d', 'Reddedilen menü yarım kalmaz (ürün ve bileşen satırı yok)',
  "NOT EXISTS (SELECT 1 FROM urun WHERE restoran_id = @r1 AND ad = 'Pahalı Menü (test)')");
CALL t_hata ('T-01c', 'Bileşenin fiyatı düşünce menü fiyatı toplamı aşamaz',
  "UPDATE urun SET fiyat = 10 WHERE urun_id = @u2", 45001, NULL);
CALL t_hata ('T-01e', 'Menünün son bileşeni silinemez',
  "DELETE FROM menu_icerik WHERE menu_id = @mk3", 45001, NULL);

-- ---------------------------------------------------------------- İK-07: dolaylı döngü

CALL t_hata ('T-07c', 'Menü, bileşenleri üzerinden kendisini içeremez (dolaylı döngü)',
  "INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar) SELECT @mn1, urun_id, @r1, 1 FROM urun WHERE restoran_id = @r1 AND ad = 'Aile Menü (test)'", 45007, NULL);

-- ---------------------------------------------------------------- İK-03: çalışma saati, bölge, asgari sepet
-- r1 pazartesi–cumartesi 00:00–23:59:59, pazar 18:00–02:00 açıktır (T-18a).

INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti)
VALUES (@m1, @a1, @r1, '2026-12-22 12:00:00', 0);                       SET @sp3a = LAST_INSERT_ID();   -- salı öğlen
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp3a, 1, @r1, @u1, 1, 0);
CALL t_kabul('T-03a', 'Açık saatte, bölge içinde, asgari üstünde sipariş onaylanır', "CALL sp_siparis_onayla(@sp3a)");

INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti)
VALUES (@m1, @a1, @r1, '2026-12-27 10:00:00', 0);                       SET @sp3b = LAST_INSERT_ID();   -- pazar sabah
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp3b, 1, @r1, @u1, 1, 0);
CALL t_hata ('T-03b', 'Restoranın kapalı olduğu saatte sipariş onaylanmaz', "CALL sp_siparis_onayla(@sp3b)", 45003, NULL);

CALL t_hata ('T-03c', 'Teslimat bölgesi dışındaki adrese sipariş verilemez',
  "INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti) VALUES (@m1, @a3, @r1, NOW() - INTERVAL 1 HOUR, 0)", 45003, NULL);

UPDATE restoran SET asgari_sepet_tutari = 1000 WHERE restoran_id = @r1;
CALL t_hata ('T-03d', 'Asgari sepet tutarının altındaki sipariş onaylanmaz', "CALL sp_siparis_onayla(@sp3a)", 45003, NULL);
UPDATE restoran SET asgari_sepet_tutari = 0 WHERE restoran_id = @r1;

INSERT INTO siparis (musteri_id, adres_id, restoran_id, siparis_zamani, teslimat_ucreti)
VALUES (@m1, @a1, @r1, '2026-12-28 01:00:00', 0);                       SET @sp3e = LAST_INSERT_ID();   -- pazartesi 01:00
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp3e, 1, @r1, @u1, 1, 0);
CALL t_kabul('T-03e', 'Gece yarısını geçen saatte (pazar 18:00–02:00) sipariş onaylanır (KG-06)', "CALL sp_siparis_onayla(@sp3e)");

-- ---------------------------------------------------------------- İK-26: en az bir kalem

CALL t_kabul('T-26a', 'Kalemi olan sipariş onaylanır', "CALL sp_siparis_onayla(@sp3e)");
CALL t_siparis(NULL);  SET @sp26 = @sp;
CALL t_hata ('T-26b', 'Kalemsiz sipariş onaylanmaz', "CALL sp_siparis_onayla(@sp26)", 45026, NULL);
CALL t_hata ('T-26c', 'Siparişin son kalemi silinemez',
  "DELETE FROM siparis_kalemi WHERE siparis_id = @sp3e AND kalem_no = 1", 45026, NULL);

-- ---------------------------------------------------------------- İK-02: seçim sayısı; İK-11: seçenek ürüne bağlı gruptan

CALL t_siparis(NULL);  SET @sp2 = @sp;
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat)
VALUES (@sp2, 1, @r1, @u2, 1, 0), (@sp2, 2, @r1, @u1, 1, 0);
CALL t_kabul('T-02a', 'Gruptan izin verilen sayıda seçim yapılır',
  "INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik) VALUES (@sp2, 1, @sBuyuk, 0), (@sp2, 2, @sAci, 0), (@sp2, 2, @sKetcap, 0)");
CALL t_kabul('T-02d', 'Zorunlu grubu seçilmiş sipariş onaylanır', "CALL sp_siparis_onayla(@sp2)");
CALL t_hata ('T-02b', 'Gruptan en çok sayısından fazla seçim yapılamaz',
  "INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik) VALUES (@sp2, 2, @sMayo, 0)", 45002, NULL);

CALL t_siparis(NULL);  SET @sp2c = @sp;
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp2c, 1, @r1, @u2, 1, 0);
CALL t_hata ('T-02c', 'Zorunlu gruptan seçim yapılmamış sipariş onaylanmaz', "CALL sp_siparis_onayla(@sp2c)", 45002, NULL);

CALL t_kabul('T-11a', 'Ürüne bağlı gruptan seçenek seçilir',
  "INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik) VALUES (@sp2c, 1, @sBuyuk, 0)");
CALL t_hata ('T-11b', 'Ürüne bağlı olmayan gruptan seçenek seçilemez',
  "INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik) VALUES (@sp2c, 1, @sAci, 0)", 45011, NULL);

-- ---------------------------------------------------------------- İK-16: saklanan toplam tutar
-- Toplam = teslimat ücreti (bölgeden 15) + Σ miktar × (birim fiyat + ek fiyatlar).

CALL t_siparis(NULL);  SET @sp16 = @sp;
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp16, 1, @r1, @u1, 2, 0);
CALL t_dogru('T-16a', 'Kalem eklenince toplam güncellenir (15 + 2 × 150)',
  "(SELECT toplam_tutar FROM siparis WHERE siparis_id = @sp16) = 315.00");
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp16, 2, @r1, @u2, 1, 0);
INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik) VALUES (@sp16, 2, @sBuyuk, 0);
CALL t_dogru('T-16d', 'Seçenek eklenince ek fiyatı toplama girer (315 + 30 + 10)',
  "(SELECT toplam_tutar FROM siparis WHERE siparis_id = @sp16) = 355.00");
DELETE FROM siparis_kalemi WHERE siparis_id = @sp16 AND kalem_no = 1;
CALL t_dogru('T-16b', 'Kalem silinince toplam güncellenir (15 + 40)',
  "(SELECT toplam_tutar FROM siparis WHERE siparis_id = @sp16) = 55.00");
UPDATE siparis SET toplam_tutar = 1 WHERE siparis_id = @sp16;
CALL t_dogru('T-16c', 'Elle yazılan toplam yok sayılır, doğrusu kalır',
  "(SELECT toplam_tutar FROM siparis WHERE siparis_id = @sp16) = 55.00");

-- ---------------------------------------------------------------- İK-04: sipariş anındaki fiyat

CALL t_siparis(NULL);  SET @sp4 = @sp;
INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat) VALUES (@sp4, 1, @r1, @u1, 1, 1.00);
CALL t_dogru('T-04c', 'İstemcinin yazdığı birim fiyat yok sayılır, ürünün fiyatı kopyalanır',
  "(SELECT birim_fiyat FROM siparis_kalemi WHERE siparis_id = @sp4 AND kalem_no = 1) = 150.00");
UPDATE urun SET fiyat = 165 WHERE urun_id = @u1;
CALL t_dogru('T-04a', 'Ürün fiyatı değişince eski kalemin fiyatı aynı kalır',
  "(SELECT birim_fiyat FROM siparis_kalemi WHERE siparis_id = @sp4 AND kalem_no = 1) = 150.00");
CALL t_hata ('T-04b', 'Kalemin birim fiyatı değiştirilemez',
  "UPDATE siparis_kalemi SET birim_fiyat = 1 WHERE siparis_id = @sp4 AND kalem_no = 1", 45004, NULL);
UPDATE urun SET fiyat = 150 WHERE urun_id = @u1;

-- ---------------------------------------------------------------- İK-19: durum makinesi ve geçmiş (V3)

CALL t_siparis(@k1);  SET @sp19 = @sp;
CALL t_dogru('T-19d', 'Yeni sipariş geçmişe "alındı" olarak yazılır',
  "(SELECT COUNT(*) FROM siparis_durum_gecmisi WHERE siparis_id = @sp19 AND durum = 'alindi') = 1");
UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp19;
CALL t_dogru('T-19a', 'İzinli geçiş yapılır ve geçmişe yazılır',
  "(SELECT COUNT(*) FROM siparis_durum_gecmisi WHERE siparis_id = @sp19) = 2 AND EXISTS (SELECT 1 FROM siparis_durum_gecmisi WHERE siparis_id = @sp19 AND durum = 'hazirlaniyor')");
UPDATE siparis SET durum = 'yolda' WHERE siparis_id = @sp19;
UPDATE siparis SET durum = 'teslim_edildi', teslim_zamani = NOW() - INTERVAL 1 HOUR WHERE siparis_id = @sp19;
CALL t_hata ('T-19b', 'İzinsiz geçiş yapılamaz (teslim edildi → alındı)',
  "UPDATE siparis SET durum = 'alindi' WHERE siparis_id = @sp19", 45019, NULL);
CALL t_hata ('T-19c', 'Sipariş "alındı" dışında bir durumla başlayamaz',
  "INSERT INTO siparis (musteri_id, adres_id, restoran_id, durum, siparis_zamani, teslimat_ucreti) VALUES (@m1, @a1, @r1, 'hazirlaniyor', NOW() - INTERVAL 1 HOUR, 15)", 45019, NULL);
CALL t_hata ('T-19e', 'Durum geçmişi değiştirilemez',
  "UPDATE siparis_durum_gecmisi SET zaman = NOW() WHERE siparis_id = @sp19 AND durum = 'alindi'", 45019, NULL);

-- ---------------------------------------------------------------- İK-05: değerlendirme koşulları

CALL t_kabul('T-05a', 'Teslimden sonraki 7 gün içinde değerlendirme yapılır',
  "INSERT INTO degerlendirme (siparis_id, puan, yorum) VALUES (@sp19, 4, 'Zamanında geldi')");
CALL t_hata ('T-05d', 'Aynı sipariş ikinci kez değerlendirilemez',
  "INSERT INTO degerlendirme (siparis_id, puan) VALUES (@sp19, 5)", 1062, 'uq_degerlendirme_siparis');
CALL t_siparis(NULL);  SET @sp5b = @sp;
CALL t_hata ('T-05b', 'Teslim edilmemiş sipariş değerlendirilemez',
  "INSERT INTO degerlendirme (siparis_id, puan) VALUES (@sp5b, 5)", 45005, NULL);
INSERT INTO siparis (musteri_id, adres_id, restoran_id, kurye_id, siparis_zamani, teslimat_ucreti)
VALUES (@m1, @a1, @r1, @k1, NOW() - INTERVAL 10 DAY, 0);                SET @sp5c = LAST_INSERT_ID();
UPDATE siparis SET durum = 'hazirlaniyor' WHERE siparis_id = @sp5c;
UPDATE siparis SET durum = 'yolda'        WHERE siparis_id = @sp5c;
UPDATE siparis SET durum = 'teslim_edildi', teslim_zamani = NOW() - INTERVAL 9 DAY WHERE siparis_id = @sp5c;
CALL t_hata ('T-05c', 'Teslimden 7 gün geçmişse değerlendirme yapılamaz',
  "INSERT INTO degerlendirme (siparis_id, puan) VALUES (@sp5c, 5)", 45005, NULL);

-- ---------------------------------------------------------------- İK-23: sipariş anındaki teslimat ücreti

CALL t_siparis(NULL);  SET @sp23 = @sp;
UPDATE teslimat_bolgesi SET teslimat_ucreti = 25 WHERE restoran_id = @r1 AND mahalle_id = @mh1;
CALL t_dogru('T-23a', 'Restoran ücreti değişince eski siparişin ücreti aynı kalır',
  "(SELECT teslimat_ucreti FROM siparis WHERE siparis_id = @sp23) = 15.00");
CALL t_hata ('T-23b', 'Siparişteki teslimat ücreti değiştirilemez',
  "UPDATE siparis SET teslimat_ucreti = 0 WHERE siparis_id = @sp23", 45023, NULL);
CALL t_siparis(NULL);
CALL t_dogru('T-23c', 'Yeni siparişe bölgenin güncel ücreti yazılır (gönderilen 15 yok sayılır)',
  "(SELECT teslimat_ucreti FROM siparis WHERE siparis_id = @sp) = 25.00");
UPDATE teslimat_bolgesi SET teslimat_ucreti = 15 WHERE restoran_id = @r1 AND mahalle_id = @mh1;

-- ---------------------------------------------------------------- İK-28: siparişte kullanılmış adres

CALL t_kabul('T-28a', 'Siparişi olmayan adresin mahallesi değişir',
  "UPDATE adres SET mahalle_id = @mh2 WHERE adres_id = @a2");
CALL t_hata ('T-28b', 'Siparişte kullanılmış adresin mahallesi değişmez',
  "UPDATE adres SET mahalle_id = @mh2 WHERE adres_id = @a1", 45028, NULL);

-- ================================================================ Sonuç

ROLLBACK;                                                     -- fikstür ve test verisi geri alınır

SELECT test, aciklama, beklenen, gelen, sonuc,
       ileti AS kalma_nedeni
  FROM test_sonuc ORDER BY sira;

SELECT COUNT(*)                          AS toplam_test,
       SUM(sonuc = 'GEÇTİ')              AS gecen,
       SUM(sonuc = 'KALDI')              AS kalan,
       COUNT(DISTINCT LEFT(test, 4))     AS sinanan_kural
  FROM test_sonuc;

SET @t_kalan = (SELECT COUNT(*) FROM test_sonuc WHERE sonuc = 'KALDI');

DROP PROCEDURE t_hata;
DROP PROCEDURE t_kabul;
DROP PROCEDURE t_siparis;
DROP PROCEDURE t_teslim_et;
DROP PROCEDURE t_dogru;
DROP TEMPORARY TABLE test_sonuc;

DELIMITER //
BEGIN NOT ATOMIC
  IF @t_kalan > 0 THEN
    SIGNAL SQLSTATE '45999'
      SET MESSAGE_TEXT = 'Kural testlerinden en az biri KALDI; yukarıdaki sonuç tablosuna bakın.';
  END IF;
END //
DELIMITER ;
