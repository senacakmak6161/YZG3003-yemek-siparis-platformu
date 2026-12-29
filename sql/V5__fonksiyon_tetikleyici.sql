-- V5__fonksiyon_tetikleyici.sql: bildirimsel kısıtla sağlanamayan kurallar (Ç8, K3)
-- MariaDB 12.3 LTS. V4'ten sonra çalışır; var olan satırları denetlemez (onu tests/veri_denetimi.sql yapar).
--
-- Ortak kararlar (KG-30 – KG-33):
--   * Kural reddi: SIGNAL SQLSTATE '45000', MYSQL_ERRNO = 450NN (İK-NN). İletiye kural numarası yazılmaz, onu uygulama ekler.
--   * BEFORE tetikleyicileri CHECK, FK ve UNIQUE'ten önce çalışır. Bir satır o kısıtlardan birini de çiğniyorsa
--     tetikleyici denetimi atlar ve reddi kısıta bırakır; "kısıta bırakılır" notları bunu gösterir.
--   * Yordamlar çağıranın transaction'ını bozmaz: açık transaction yoksa kendileri açıp kapatır, varsa SAVEPOINT kullanır.
--   * Aynı olaya bağlı tetikleyiciler bu dosyadaki sırayla çalışır.
--   * Her olay için ayrı tetikleyici yazılır. MariaDB 12'nin "INSERT OR UPDATE" biçimindeki INSERTING koşulu 12.3.4'te
--     sunucuyu çökertiyor (KG-33).

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

DELIMITER //

-- ================================================================ 1. Fonksiyonlar

-- Restoran verilen anda açık mı? p_an Türkiye yerel saatidir (+03:00). Aralık [açılış, kapanış) biçimindedir;
-- kapanis < acilis ise kayıt ertesi günün kapanış saatine kadar sürer (İK-18, KG-06).
CREATE FUNCTION fn_restoran_acik_mi(p_restoran_id INT, p_an DATETIME)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
  DECLARE v_saat TIME    DEFAULT TIME(p_an);
  DECLARE v_gun  TINYINT DEFAULT WEEKDAY(p_an) + 1;
  DECLARE v_dun  TINYINT DEFAULT WEEKDAY(p_an - INTERVAL 1 DAY) + 1;

  RETURN EXISTS (
    SELECT 1
      FROM calisma_saati c
     WHERE c.restoran_id = p_restoran_id
       AND (   (c.gun = v_gun AND c.acilis < c.kapanis AND v_saat >= c.acilis AND v_saat < c.kapanis)
            OR (c.gun = v_gun AND c.kapanis < c.acilis AND v_saat >= c.acilis)
            OR (c.gun = v_dun AND c.kapanis < c.acilis AND v_saat < c.kapanis)));      -- dünden taşan aralık
END //

-- Siparişin ara toplamı: Σ miktar × (birim fiyat + seçilen seçeneklerin ek fiyatları). Teslimat ücreti hariçtir (İK-16, KG-09).
CREATE FUNCTION fn_ara_toplam(p_siparis_id INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  RETURN (
    SELECT COALESCE(SUM(k.miktar * (k.birim_fiyat + COALESCE(s.ek, 0))), 0)
      FROM siparis_kalemi k
      LEFT JOIN (SELECT kalem_no, SUM(ek_fiyat_anlik) AS ek
                   FROM kalem_secenek
                  WHERE siparis_id = p_siparis_id
                  GROUP BY kalem_no) s ON s.kalem_no = k.kalem_no
     WHERE k.siparis_id = p_siparis_id);
END //

-- Restoranın, adresin mahallesine uyguladığı teslimat ücreti; mahalle bölgede değilse NULL (İK-03, İK-23).
CREATE FUNCTION fn_bolge_ucreti(p_restoran_id INT, p_adres_id INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  RETURN (
    SELECT tb.teslimat_ucreti
      FROM adres a JOIN teslimat_bolgesi tb ON tb.mahalle_id = a.mahalle_id
     WHERE a.adres_id = p_adres_id AND tb.restoran_id = p_restoran_id);
END //

-- Restoran bu adrese teslimat yapıyor mu? Restoran ya da adres hiç yoksa TRUE döner: ret FK'lere bırakılır.
CREATE FUNCTION fn_bolge_uygun_mu(p_restoran_id INT, p_adres_id INT)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
  RETURN fn_bolge_ucreti(p_restoran_id, p_adres_id) IS NOT NULL
      OR NOT EXISTS (SELECT 1 FROM restoran WHERE restoran_id = p_restoran_id)
      OR NOT EXISTS (SELECT 1 FROM adres    WHERE adres_id    = p_adres_id);
END //

-- ================================================================ 2. Ürün ağacı (İK-01, İK-07)

-- İK-07: menüye, yeni bileşenden aşağı inerek ulaşılabiliyorsa ekleme döngü kurar.
-- Doğrudan kendini içerme ck_menu_icerik_kendisi kısıtına bırakılır.
CREATE TRIGGER trg_menu_icerik_bi_dongu BEFORE INSERT ON menu_icerik
FOR EACH ROW
BEGIN
  IF NEW.menu_id <> NEW.bilesen_id AND EXISTS (
       WITH RECURSIVE alt_urun (urun_id) AS (
         SELECT bilesen_id FROM menu_icerik WHERE menu_id = NEW.bilesen_id
         UNION                                               -- UNION yinelenenleri atar, özyineleme her zaman biter
         SELECT mi.bilesen_id
           FROM alt_urun a JOIN menu_icerik mi ON mi.menu_id = a.urun_id)
       SELECT 1 FROM alt_urun WHERE urun_id = NEW.menu_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45007,
      MESSAGE_TEXT = 'Menü, bileşenleri üzerinden kendisini içeremez.';
  END IF;
END //

-- Bileşenin hangi menüde olduğu ve hangi ürün olduğu değişmez; yoksa döngü ve fiyat denetimi atlanabilirdi.
CREATE TRIGGER trg_menu_icerik_bu_sabit BEFORE UPDATE ON menu_icerik
FOR EACH ROW
BEGIN
  IF NEW.menu_id <> OLD.menu_id OR NEW.bilesen_id <> OLD.bilesen_id THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45007,
      MESSAGE_TEXT = 'Menü satırında yalnız miktar değiştirilebilir; bileşeni değiştirmek için yenisini ekleyip eskisini silin.';
  END IF;
END //

-- İK-01: miktar azalınca menü fiyatı yeni toplamı aşmamalı. Miktar < 1 ise ck_menu_icerik_miktar kısıtına bırakılır.
CREATE TRIGGER trg_menu_icerik_bu_fiyat BEFORE UPDATE ON menu_icerik
FOR EACH ROW
BEGIN
  IF NEW.miktar < OLD.miktar AND NEW.miktar >= 1
     AND (SELECT fiyat FROM urun WHERE urun_id = NEW.menu_id)
         > (SELECT SUM(b.fiyat * IF(mi.bilesen_id = NEW.bilesen_id, NEW.miktar, mi.miktar))
              FROM menu_icerik mi JOIN urun b ON b.urun_id = mi.bilesen_id
             WHERE mi.menu_id = NEW.menu_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Bileşen miktarı azalınca menü fiyatı bileşenlerinin toplamını aşıyor.';
  END IF;
END //

-- İK-01: bileşen silinince menü fiyatı kalan toplamı aşmamalı; menü bileşensiz de kalamaz.
-- Menünün kendisi silinirken satırlar CASCADE ile gider ve bu tetikleyici çalışmaz (KG-20).
CREATE TRIGGER trg_menu_icerik_bd_fiyat BEFORE DELETE ON menu_icerik
FOR EACH ROW
BEGIN
  DECLARE v_kalan  INT;
  DECLARE v_toplam DECIMAL(12,2);

  SELECT COUNT(*), COALESCE(SUM(b.fiyat * mi.miktar), 0)
    INTO v_kalan, v_toplam
    FROM menu_icerik mi JOIN urun b ON b.urun_id = mi.bilesen_id
   WHERE mi.menu_id = OLD.menu_id AND mi.bilesen_id <> OLD.bilesen_id;

  IF v_kalan = 0 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Menünün son bileşeni silinemez.';
  ELSEIF (SELECT fiyat FROM urun WHERE urun_id = OLD.menu_id) > v_toplam THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Bileşen silinince menü fiyatı kalan bileşenlerin toplamını aşıyor.';
  END IF;
END //

-- İK-01: fiyat değişikliği iki yönden denetlenir: ürün menüyse kendi bileşenlerine karşı (artış),
-- bir menünün doğrudan bileşeniyse o menünün fiyatına karşı (azalış) (KG-07).
CREATE TRIGGER trg_urun_bu_menu_fiyat BEFORE UPDATE ON urun
FOR EACH ROW
BEGIN
  IF NEW.fiyat > OLD.fiyat
     AND NEW.fiyat > (SELECT SUM(b.fiyat * mi.miktar)        -- bileşeni yoksa NULL: denetim geçer
                        FROM menu_icerik mi JOIN urun b ON b.urun_id = mi.bilesen_id
                       WHERE mi.menu_id = NEW.urun_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Menü fiyatı, bileşenlerinin ayrı ayrı fiyatları toplamını aşamaz.';
  END IF;

  IF NEW.fiyat < OLD.fiyat AND NEW.fiyat >= 0                -- negatif fiyat ck_urun_fiyat kısıtına bırakılır
     AND EXISTS (
       SELECT 1
         FROM menu_icerik benim
         JOIN urun m         ON m.urun_id  = benim.menu_id
         JOIN menu_icerik mi ON mi.menu_id = m.urun_id
         JOIN urun b         ON b.urun_id  = mi.bilesen_id
        WHERE benim.bilesen_id = NEW.urun_id
        GROUP BY m.urun_id, m.fiyat
       HAVING m.fiyat > SUM(IF(b.urun_id = NEW.urun_id, NEW.fiyat, b.fiyat) * mi.miktar))
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Fiyat düşünce, bu ürünü içeren bir menünün fiyatı bileşenlerinin toplamını aşıyor.';
  END IF;
END //

-- ================================================================ 3. Seçenek grupları (İK-09)
-- Yeni grup seçenekleriyle birlikte sp_secenek_grubu_ekle ile eklenir; sonraki değişiklikleri bu tetikleyiciler korur.

CREATE TRIGGER trg_secenek_bd_sayi BEFORE DELETE ON secenek
FOR EACH ROW
BEGIN
  IF (SELECT COUNT(*) FROM secenek WHERE grup_id = OLD.grup_id) - 1
     < (SELECT en_cok FROM secenek_grubu WHERE grup_id = OLD.grup_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45009,
      MESSAGE_TEXT = 'Seçenek silinince grupta en çok seçim sayısından az seçenek kalıyor.';
  END IF;
END //

CREATE TRIGGER trg_secenek_bu_grup BEFORE UPDATE ON secenek
FOR EACH ROW
BEGIN
  IF NEW.grup_id <> OLD.grup_id THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45009,
      MESSAGE_TEXT = 'Seçenek başka bir gruba taşınamaz.';
  END IF;
END //

-- en_az > en_cok ise ck_secenek_grubu_sinir kısıtına bırakılır.
CREATE TRIGGER trg_secenek_grubu_bu_sayi BEFORE UPDATE ON secenek_grubu
FOR EACH ROW
BEGIN
  IF NEW.en_cok > OLD.en_cok AND NEW.en_az <= NEW.en_cok
     AND NEW.en_cok > (SELECT COUNT(*) FROM secenek WHERE grup_id = NEW.grup_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45009,
      MESSAGE_TEXT = 'En çok seçim sayısı gruptaki seçenek sayısını aşamaz.';
  END IF;
END //

-- ================================================================ 4. Sipariş (İK-03, İK-16, İK-19, İK-23)

CREATE TRIGGER trg_siparis_bi_baslangic BEFORE INSERT ON siparis
FOR EACH ROW
BEGIN
  IF NEW.durum <> 'alindi' THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45019,
      MESSAGE_TEXT = 'Yeni sipariş "alındı" durumunda başlar.';
  END IF;
END //

-- Tanımsız durum fk_siparis_durum kısıtına bırakılır.
CREATE TRIGGER trg_siparis_bu_gecis BEFORE UPDATE ON siparis
FOR EACH ROW
BEGIN
  IF NEW.durum <> OLD.durum
     AND EXISTS     (SELECT 1 FROM siparis_durumu WHERE durum_kodu = NEW.durum)
     AND NOT EXISTS (SELECT 1 FROM durum_gecisi WHERE eski_durum = OLD.durum AND yeni_durum = NEW.durum)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45019,
      MESSAGE_TEXT = 'Sipariş bu durumdan istenen duruma geçemez.';
  END IF;
END //

-- İK-03 (bölge): adresin mahallesi restoranın teslimat bölgesinde olmalı. Olmayan adres ve restoran FK'lere bırakılır.
CREATE TRIGGER trg_siparis_bi_bolge BEFORE INSERT ON siparis
FOR EACH ROW
BEGIN
  IF NOT fn_bolge_uygun_mu(NEW.restoran_id, NEW.adres_id) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45003,
      MESSAGE_TEXT = 'Restoran bu adresin mahallesine teslimat yapmıyor.';
  END IF;
END //

CREATE TRIGGER trg_siparis_bu_bolge BEFORE UPDATE ON siparis
FOR EACH ROW
BEGIN
  IF (NEW.adres_id <> OLD.adres_id OR NEW.restoran_id <> OLD.restoran_id)
     AND NOT fn_bolge_uygun_mu(NEW.restoran_id, NEW.adres_id)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45003,
      MESSAGE_TEXT = 'Restoran bu adresin mahallesine teslimat yapmıyor.';
  END IF;
END //

-- İK-23: teslimat ücreti sipariş anında bölge kaydından kopyalanır; istemcinin gönderdiği değer kullanılmaz.
-- Adres ya da restoran yalnız 'alindi' durumunda değişebilir ve yeni bölgenin ücreti alınır; bunun dışında ücret değiştirilemez.
CREATE TRIGGER trg_siparis_bi_teslimat_ucreti BEFORE INSERT ON siparis
FOR EACH ROW
BEGIN
  SET NEW.teslimat_ucreti = COALESCE(fn_bolge_ucreti(NEW.restoran_id, NEW.adres_id), NEW.teslimat_ucreti, 0);
END //

CREATE TRIGGER trg_siparis_bu_teslimat_ucreti BEFORE UPDATE ON siparis
FOR EACH ROW
BEGIN
  IF NEW.adres_id <> OLD.adres_id OR NEW.restoran_id <> OLD.restoran_id THEN
    IF OLD.durum <> 'alindi' THEN
      SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45023,
        MESSAGE_TEXT = 'Hazırlanmaya başlayan siparişin adresi ve restoranı değiştirilemez.';
    END IF;
    SET NEW.teslimat_ucreti = COALESCE(fn_bolge_ucreti(NEW.restoran_id, NEW.adres_id), OLD.teslimat_ucreti);
  ELSEIF NEW.teslimat_ucreti <> OLD.teslimat_ucreti THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45023,
      MESSAGE_TEXT = 'Siparişteki teslimat ücreti sipariş anındaki değeridir, değiştirilemez.';
  END IF;
END //

-- İK-05, İK-19: zamanlar kaydedildikten sonra değişmez; yoksa teslim zamanı ileri alınarak 7 gün kuralı aşılabilir ve
-- durum geçmişi siparişle çelişirdi. Boş teslim zamanının dolması ya da boşaltılması ck_siparis_durum_teslim kısıtına bırakılır.
CREATE TRIGGER trg_siparis_bu_zaman BEFORE UPDATE ON siparis
FOR EACH ROW
BEGIN
  IF NEW.siparis_zamani <> OLD.siparis_zamani OR NEW.teslim_zamani <> OLD.teslim_zamani THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45019,
      MESSAGE_TEXT = 'Sipariş ve teslim zamanı kaydedildikten sonra değiştirilemez.';
  END IF;
END //

-- İK-16: saklanan toplam her zaman burada hesaplanır; istemcinin yazdığı değer kullanılmaz (KG-05, KG-09).
CREATE TRIGGER trg_siparis_bi_toplam BEFORE INSERT ON siparis
FOR EACH ROW
BEGIN
  SET NEW.toplam_tutar = NEW.teslimat_ucreti;                -- henüz kalemi yok
END //

CREATE TRIGGER trg_siparis_bu_toplam BEFORE UPDATE ON siparis
FOR EACH ROW
BEGIN
  SET NEW.toplam_tutar = NEW.teslimat_ucreti + fn_ara_toplam(OLD.siparis_id);
END //

-- İK-19 (V3): başlangıç durumu ve her geçiş zaman damgasıyla günlüğe yazılır. Teslim kaydının zamanı teslim zamanıdır.
CREATE TRIGGER trg_siparis_ai_gecmis AFTER INSERT ON siparis
FOR EACH ROW
BEGIN
  INSERT INTO siparis_durum_gecmisi (siparis_id, durum, zaman)
  VALUES (NEW.siparis_id, NEW.durum, NEW.siparis_zamani);
END //

CREATE TRIGGER trg_siparis_au_gecmis AFTER UPDATE ON siparis
FOR EACH ROW
BEGIN
  IF NEW.durum <> OLD.durum THEN
    INSERT INTO siparis_durum_gecmisi (siparis_id, durum, zaman)
    VALUES (NEW.siparis_id, NEW.durum, IF(NEW.durum = 'teslim_edildi', NEW.teslim_zamani, CURRENT_TIMESTAMP));
  END IF;
END //

-- Günlük kaydı düzeltilemez ve tek başına silinemez. Sipariş silinirken satırlar CASCADE ile gider.
CREATE TRIGGER trg_siparis_durum_gecmisi_bu_sabit BEFORE UPDATE ON siparis_durum_gecmisi
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45019, MESSAGE_TEXT = 'Durum geçmişi değiştirilemez.';
END //

CREATE TRIGGER trg_siparis_durum_gecmisi_bd_sabit BEFORE DELETE ON siparis_durum_gecmisi
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45019, MESSAGE_TEXT = 'Durum geçmişi silinemez.';
END //

-- ================================================================ 5. Sipariş kalemi (İK-04, İK-16, İK-26)

-- İK-04: birim fiyat sipariş anında üründen kopyalanır. Olmayan ürün fk_siparis_kalemi_urun kısıtına bırakılır.
CREATE TRIGGER trg_siparis_kalemi_bi_fiyat BEFORE INSERT ON siparis_kalemi
FOR EACH ROW
BEGIN
  SET NEW.birim_fiyat = COALESCE((SELECT fiyat FROM urun WHERE urun_id = NEW.urun_id), NEW.birim_fiyat, 0);
END //

CREATE TRIGGER trg_siparis_kalemi_bu_sabit BEFORE UPDATE ON siparis_kalemi
FOR EACH ROW
BEGIN
  IF NEW.siparis_id <> OLD.siparis_id OR NEW.urun_id <> OLD.urun_id OR NEW.birim_fiyat <> OLD.birim_fiyat THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45004,
      MESSAGE_TEXT = 'Kalemin siparişi, ürünü ve sipariş anındaki birim fiyatı değiştirilemez.';
  END IF;
END //

-- İK-26: siparişin son kalemi silinemez. Sipariş silinirken kalemler CASCADE ile gider, bu tetikleyici çalışmaz.
CREATE TRIGGER trg_siparis_kalemi_bd_son BEFORE DELETE ON siparis_kalemi
FOR EACH ROW
BEGIN
  IF NOT EXISTS (SELECT 1 FROM siparis_kalemi WHERE siparis_id = OLD.siparis_id AND kalem_no <> OLD.kalem_no) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45026,
      MESSAGE_TEXT = 'Siparişin son kalemi silinemez; siparişi iptal edin.';
  END IF;
END //

-- İK-16: kalem değişince siparişin toplamı yeniden hesaplanır.
CREATE TRIGGER trg_siparis_kalemi_ai_toplam AFTER INSERT ON siparis_kalemi
FOR EACH ROW
BEGIN
  UPDATE siparis SET toplam_tutar = teslimat_ucreti + fn_ara_toplam(siparis_id) WHERE siparis_id = NEW.siparis_id;
END //

CREATE TRIGGER trg_siparis_kalemi_au_toplam AFTER UPDATE ON siparis_kalemi
FOR EACH ROW
BEGIN
  UPDATE siparis SET toplam_tutar = teslimat_ucreti + fn_ara_toplam(siparis_id) WHERE siparis_id = NEW.siparis_id;
END //

CREATE TRIGGER trg_siparis_kalemi_ad_toplam AFTER DELETE ON siparis_kalemi
FOR EACH ROW
BEGIN
  UPDATE siparis SET toplam_tutar = teslimat_ucreti + fn_ara_toplam(siparis_id) WHERE siparis_id = OLD.siparis_id;
END //

-- ================================================================ 6. Kalemde seçilen seçenekler (İK-02, İK-04, İK-11, İK-16)

-- İK-11: seçenek, kalemdeki ürüne bağlı bir gruptan olmalı. Olmayan kalem ve seçenek FK'lere bırakılır.
CREATE TRIGGER trg_kalem_secenek_bi_grup BEFORE INSERT ON kalem_secenek
FOR EACH ROW
BEGIN
  IF EXISTS (
       SELECT 1
         FROM siparis_kalemi k
         JOIN secenek s ON s.secenek_id = NEW.secenek_id
         LEFT JOIN urun_secenek_grubu usg ON usg.urun_id = k.urun_id AND usg.grup_id = s.grup_id
        WHERE k.siparis_id = NEW.siparis_id AND k.kalem_no = NEW.kalem_no AND usg.grup_id IS NULL)
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45011,
      MESSAGE_TEXT = 'Seçenek, bu ürüne bağlı bir seçenek grubunda değil.';
  END IF;
END //

-- İK-02 (en çok): kalemde aynı gruptan en çok en_cok seçim yapılır. Aynı seçeneğin tekrarı PK'ye bırakılır.
CREATE TRIGGER trg_kalem_secenek_bi_en_cok BEFORE INSERT ON kalem_secenek
FOR EACH ROW
BEGIN
  DECLARE v_grup   INT;
  DECLARE v_en_cok TINYINT;

  SELECT g.grup_id, g.en_cok INTO v_grup, v_en_cok
    FROM secenek s JOIN secenek_grubu g ON g.grup_id = s.grup_id
   WHERE s.secenek_id = NEW.secenek_id;

  IF NOT EXISTS (SELECT 1 FROM kalem_secenek
                  WHERE siparis_id = NEW.siparis_id AND kalem_no = NEW.kalem_no AND secenek_id = NEW.secenek_id)
     AND (SELECT COUNT(*)
            FROM kalem_secenek ks JOIN secenek s ON s.secenek_id = ks.secenek_id
           WHERE ks.siparis_id = NEW.siparis_id AND ks.kalem_no = NEW.kalem_no AND s.grup_id = v_grup) >= v_en_cok
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45002,
      MESSAGE_TEXT = 'Bu seçenek grubundan en çok seçim sayısı aşılıyor.';
  END IF;
END //

-- İK-04: ek fiyat sipariş anında seçenekten kopyalanır.
CREATE TRIGGER trg_kalem_secenek_bi_fiyat BEFORE INSERT ON kalem_secenek
FOR EACH ROW
BEGIN
  SET NEW.ek_fiyat_anlik = COALESCE((SELECT ek_fiyat FROM secenek WHERE secenek_id = NEW.secenek_id), NEW.ek_fiyat_anlik, 0);
END //

CREATE TRIGGER trg_kalem_secenek_bu_sabit BEFORE UPDATE ON kalem_secenek
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45004,
    MESSAGE_TEXT = 'Seçim ve sipariş anındaki ek fiyatı değiştirilemez; seçimi silip yeniden ekleyin.';
END //

-- İK-16
CREATE TRIGGER trg_kalem_secenek_ai_toplam AFTER INSERT ON kalem_secenek
FOR EACH ROW
BEGIN
  UPDATE siparis SET toplam_tutar = teslimat_ucreti + fn_ara_toplam(siparis_id) WHERE siparis_id = NEW.siparis_id;
END //

CREATE TRIGGER trg_kalem_secenek_ad_toplam AFTER DELETE ON kalem_secenek
FOR EACH ROW
BEGIN
  UPDATE siparis SET toplam_tutar = teslimat_ucreti + fn_ara_toplam(siparis_id) WHERE siparis_id = OLD.siparis_id;
END //

-- ================================================================ 7. Değerlendirme (İK-05)

-- Zamanı veritabanı yazar; yoksa istemci eski bir zaman göndererek 7 gün kuralını aşabilirdi.
-- Bir kez olması uq_degerlendirme_siparis ile sağlanır; olmayan sipariş fk_degerlendirme_siparis kısıtına bırakılır.
CREATE TRIGGER trg_degerlendirme_bi_kosul BEFORE INSERT ON degerlendirme
FOR EACH ROW
BEGIN
  DECLARE v_durum  VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin;
  DECLARE v_teslim TIMESTAMP DEFAULT NULL;

  SET NEW.zaman = CURRENT_TIMESTAMP;
  SELECT durum, teslim_zamani INTO v_durum, v_teslim FROM siparis WHERE siparis_id = NEW.siparis_id;

  IF v_durum <> 'teslim_edildi' OR NEW.zaman < v_teslim THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45005,
      MESSAGE_TEXT = 'Yalnız teslim edilmiş sipariş değerlendirilebilir.';
  ELSEIF NEW.zaman > v_teslim + INTERVAL 7 DAY THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45005,
      MESSAGE_TEXT = 'Değerlendirme süresi (teslimden sonra 7 gün) doldu.';
  END IF;
END //

-- Puan ve yorum düzeltilebilir; değerlendirmenin siparişi ve zamanı değişmez.
CREATE TRIGGER trg_degerlendirme_bu_sabit BEFORE UPDATE ON degerlendirme
FOR EACH ROW
BEGIN
  IF NEW.siparis_id <> OLD.siparis_id OR NEW.zaman <> OLD.zaman THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45005,
      MESSAGE_TEXT = 'Değerlendirmenin siparişi ve zamanı değiştirilemez.';
  END IF;
END //

-- ================================================================ 8. Adres (İK-28)

CREATE TRIGGER trg_adres_bu_mahalle BEFORE UPDATE ON adres
FOR EACH ROW
BEGIN
  IF NEW.mahalle_id <> OLD.mahalle_id AND EXISTS (SELECT 1 FROM siparis WHERE adres_id = OLD.adres_id) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45028,
      MESSAGE_TEXT = 'Siparişte kullanılmış adresin mahallesi değiştirilemez; yeni bir adres ekleyin.';
  END IF;
END //

-- ================================================================ 9. Yordamlar

-- Menüyü bileşenleriyle birlikte ekler (İK-01). Hata olursa hiçbir satır kalmaz.
--   CALL sp_menu_ekle(1, 'Döner Menü', NULL, 170.00, 1, '[{"urun_id": 5, "miktar": 1}, {"urun_id": 9, "miktar": 2}]', @menu_id);
CREATE PROCEDURE sp_menu_ekle(
  IN  p_restoran_id INT,
  IN  p_ad          VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci,
  IN  p_aciklama    VARCHAR(500) CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci,
  IN  p_fiyat       DECIMAL(10,2),
  IN  p_kisi_sayisi TINYINT,
  IN  p_bilesenler  JSON,
  OUT p_menu_id     INT)
MODIFIES SQL DATA
BEGIN
  DECLARE v_kendi_islemi BOOLEAN DEFAULT (@@in_transaction = 0 AND @@autocommit = 1);
  DECLARE v_toplam DECIMAL(12,2);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    -- Kilitlenme (1213) gibi hatalar bütün transaction'ı geri alır; o zaman SAVEPOINT de kalmaz.
    IF v_kendi_islemi THEN ROLLBACK;
    ELSEIF @@in_transaction = 1 THEN ROLLBACK TO SAVEPOINT sp_menu_ekle;
    END IF;
    RESIGNAL;
  END;

  IF v_kendi_islemi THEN START TRANSACTION; ELSE SAVEPOINT sp_menu_ekle; END IF;

  INSERT INTO urun (restoran_id, ad, aciklama, fiyat, tur, kisi_sayisi)
  VALUES (p_restoran_id, p_ad, p_aciklama, p_fiyat, 'menu', p_kisi_sayisi);
  SET p_menu_id = LAST_INSERT_ID();

  INSERT INTO menu_icerik (menu_id, bilesen_id, restoran_id, miktar)
  SELECT p_menu_id, j.urun_id, p_restoran_id, j.miktar
    FROM JSON_TABLE(p_bilesenler, '$[*]' COLUMNS (
           urun_id VARCHAR(50) PATH '$.urun_id',             -- metin okunur, dönüşümü INSERT yapar: JSON_TABLE geçersiz
           miktar  VARCHAR(50) PATH '$.miktar' DEFAULT '1' ON EMPTY)) j;   -- sayıyı sessizce değiştirir, INSERT reddeder

  SELECT SUM(b.fiyat * mi.miktar) INTO v_toplam
    FROM menu_icerik mi JOIN urun b ON b.urun_id = mi.bilesen_id
   WHERE mi.menu_id = p_menu_id;

  IF v_toplam IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Menü en az bir bileşen içermeli.';
  ELSEIF p_fiyat > v_toplam THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45001,
      MESSAGE_TEXT = 'Menü fiyatı, bileşenlerinin ayrı ayrı fiyatları toplamını aşamaz.';
  END IF;

  IF v_kendi_islemi THEN COMMIT; ELSE RELEASE SAVEPOINT sp_menu_ekle; END IF;
END //

-- Seçenek grubunu seçenekleriyle birlikte ekler (İK-09). Hata olursa hiçbir satır kalmaz.
--   CALL sp_secenek_grubu_ekle(1, 'Boyut', 1, 1, '[{"ad": "Küçük"}, {"ad": "Büyük", "ek_fiyat": 20.00}]', @grup_id);
CREATE PROCEDURE sp_secenek_grubu_ekle(
  IN  p_restoran_id INT,
  IN  p_ad          VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci,
  IN  p_en_az       TINYINT,
  IN  p_en_cok      TINYINT,
  IN  p_secenekler  JSON,
  OUT p_grup_id     INT)
MODIFIES SQL DATA
BEGIN
  DECLARE v_kendi_islemi BOOLEAN DEFAULT (@@in_transaction = 0 AND @@autocommit = 1);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    -- Kilitlenme (1213) gibi hatalar bütün transaction'ı geri alır; o zaman SAVEPOINT de kalmaz.
    IF v_kendi_islemi THEN ROLLBACK;
    ELSEIF @@in_transaction = 1 THEN ROLLBACK TO SAVEPOINT sp_secenek_grubu_ekle;
    END IF;
    RESIGNAL;
  END;

  IF v_kendi_islemi THEN START TRANSACTION; ELSE SAVEPOINT sp_secenek_grubu_ekle; END IF;

  INSERT INTO secenek_grubu (restoran_id, ad, en_az, en_cok) VALUES (p_restoran_id, p_ad, p_en_az, p_en_cok);
  SET p_grup_id = LAST_INSERT_ID();

  INSERT INTO secenek (grup_id, ad, ek_fiyat)
  SELECT p_grup_id, j.ad, j.ek_fiyat
    FROM JSON_TABLE(p_secenekler, '$[*]' COLUMNS (
           ad       VARCHAR(255) CHARACTER SET utf8mb4 PATH '$.ad',        -- uzun ad kesilmez, INSERT reddeder (1406)
           ek_fiyat VARCHAR(50) PATH '$.ek_fiyat' DEFAULT '0' ON EMPTY)) j;

  -- ck_secenek_grubu_sinir en_cok ≥ 1 istediği için bu denetim "en az bir seçenek" kuralını da kapsar.
  IF p_en_cok > (SELECT COUNT(*) FROM secenek WHERE grup_id = p_grup_id) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45009,
      MESSAGE_TEXT = 'En çok seçim sayısı gruptaki seçenek sayısını aşamaz.';
  END IF;

  IF v_kendi_islemi THEN COMMIT; ELSE RELEASE SAVEPOINT sp_secenek_grubu_ekle; END IF;
END //

-- Siparişi onaylar: ancak bütün kalemler ve seçimler eklendikten sonra denetlenebilen kurallar (İK-02 en az, İK-03, İK-26).
-- Siparişi ekleyen transaction'ın son adımı olarak, COMMIT'ten önce çağrılır. Hiçbir satırı değiştirmez;
-- kural çiğnenmişse hata verir, çağıran ROLLBACK yapar (KG-31).
--   START TRANSACTION;  INSERT siparis …;  INSERT siparis_kalemi …;  INSERT kalem_secenek …;
--   CALL sp_siparis_onayla(@siparis_id);  COMMIT;
CREATE PROCEDURE sp_siparis_onayla(IN p_siparis_id INT)
READS SQL DATA
BEGIN
  DECLARE v_restoran INT;
  DECLARE v_yerel    DATETIME;

  -- Sipariş anı, oturumun saat dilimi ne olursa olsun Türkiye saatine çevrilir (KG-18).
  SELECT restoran_id, CONVERT_TZ(siparis_zamani, @@session.time_zone, '+03:00')
    INTO v_restoran, v_yerel
    FROM siparis WHERE siparis_id = p_siparis_id;

  IF v_restoran IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45026,
      MESSAGE_TEXT = 'Onaylanacak sipariş bulunamadı.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM siparis_kalemi WHERE siparis_id = p_siparis_id) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45026,
      MESSAGE_TEXT = 'Sipariş en az bir kalem içermeli.';
  END IF;

  IF NOT fn_restoran_acik_mi(v_restoran, v_yerel) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45003,
      MESSAGE_TEXT = 'Restoran sipariş saatinde kapalı.';
  END IF;

  IF fn_ara_toplam(p_siparis_id) < (SELECT asgari_sepet_tutari FROM restoran WHERE restoran_id = v_restoran) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45003,
      MESSAGE_TEXT = 'Sipariş tutarı restoranın asgari sepet tutarının altında.';
  END IF;

  IF EXISTS (
       SELECT 1
         FROM siparis_kalemi k
         JOIN urun_secenek_grubu usg ON usg.urun_id = k.urun_id
         JOIN secenek_grubu g        ON g.grup_id   = usg.grup_id
        WHERE k.siparis_id = p_siparis_id
          AND g.en_az > (SELECT COUNT(*)
                           FROM kalem_secenek ks JOIN secenek s ON s.secenek_id = ks.secenek_id
                          WHERE ks.siparis_id = k.siparis_id AND ks.kalem_no = k.kalem_no AND s.grup_id = g.grup_id))
  THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = 45002,
      MESSAGE_TEXT = 'Bir üründe zorunlu seçenek grubundan en az seçim yapılmamış.';
  END IF;
END //

DELIMITER ;
