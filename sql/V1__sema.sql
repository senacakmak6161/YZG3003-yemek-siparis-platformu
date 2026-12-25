-- V1__sema.sql: tablolar, veri tipleri, birincil anahtarlar (Ç3, Ç5)
-- MariaDB 12.3 LTS. UNIQUE, CHECK ve FK kısıtları V2__kisitlar.sql dosyasındadır.
-- ER'den tablolara dönüşümün adımları: docs/iliskisel_sema.md
--
-- Ortak kararlar:
--   * Tutarlar DECIMAL(10,2). Miktar gibi sayılar işaretli tiptedir; negatif değeri tip değil CHECK reddeder.
--   * Zamanlar TIMESTAMP: MariaDB değeri UTC saklar, oturumun saat diliminde gösterir (KG-18).
--   * Metinler utf8mb4_turkish_ci. E-posta ve kod sütunları ASCII'dir (KG-19).
--   * MariaDB birincil anahtarı her zaman PRIMARY adıyla saklar; pk_ adları belgeleme içindir (KG-22).

SET NAMES utf8mb4;

-- ---------------------------------------------------------------- Adres hiyerarşisi (İK-20)

CREATE TABLE il (
  il_id INT NOT NULL AUTO_INCREMENT,
  ad    VARCHAR(50) NOT NULL,
  CONSTRAINT pk_il PRIMARY KEY (il_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE ilce (
  ilce_id INT NOT NULL AUTO_INCREMENT,
  il_id   INT NOT NULL,
  ad      VARCHAR(50) NOT NULL,
  CONSTRAINT pk_ilce PRIMARY KEY (ilce_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE mahalle (
  mahalle_id INT NOT NULL AUTO_INCREMENT,
  ilce_id    INT NOT NULL,
  ad         VARCHAR(80) NOT NULL,
  CONSTRAINT pk_mahalle PRIMARY KEY (mahalle_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- ---------------------------------------------------------------- Restoran

CREATE TABLE restoran (
  restoran_id         INT NOT NULL AUTO_INCREMENT,
  ad                  VARCHAR(100) NOT NULL,
  telefon             VARCHAR(20) NOT NULL,                -- müşterinin restorana ulaşması için (KG-28)
  asgari_sepet_tutari DECIMAL(10,2) NOT NULL DEFAULT 0,
  CONSTRAINT pk_restoran PRIMARY KEY (restoran_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- Çok değerli bileşik nitelik. Bileşik PK, günde tek kaydı sağlar (İK-18).
CREATE TABLE calisma_saati (
  restoran_id INT NOT NULL,
  gun         TINYINT NOT NULL COMMENT '1 = pazartesi … 7 = pazar (WEEKDAY() + 1)',
  acilis      TIME NOT NULL,
  kapanis     TIME NOT NULL COMMENT 'kapanis < acilis ise kapanış ertesi gündür (KG-06)',
  CONSTRAINT pk_calisma_saati PRIMARY KEY (restoran_id, gun)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N TESLIMAT_YAPAR
CREATE TABLE teslimat_bolgesi (
  restoran_id     INT NOT NULL,
  mahalle_id      INT NOT NULL,
  teslimat_ucreti DECIMAL(10,2) NOT NULL,
  tahmini_sure_dk SMALLINT NOT NULL,
  CONSTRAINT pk_teslimat_bolgesi PRIMARY KEY (restoran_id, mahalle_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- ---------------------------------------------------------------- Ürün, menü ve seçenekler

-- TEKIL_URUN / MENU uzmanlaşması tür sütunlu tek tablodadır (KG-16).
CREATE TABLE urun (
  urun_id       INT NOT NULL AUTO_INCREMENT,
  restoran_id   INT NOT NULL,
  ad            VARCHAR(100) NOT NULL,
  aciklama      VARCHAR(500) NULL,
  fiyat         DECIMAL(10,2) NOT NULL,
  tur           VARCHAR(5) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL COMMENT 'tekil | menu',
  porsiyon_gram SMALLINT NULL COMMENT 'yalnız tekil üründe dolu',
  kisi_sayisi   TINYINT NULL COMMENT 'yalnız menüde dolu',
  CONSTRAINT pk_urun PRIMARY KEY (urun_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N öz-ilişki ICERIR (ürün ağacı). restoran_id ve menu_tur yalnız bileşik FK'ler içindir:
-- iki uç aynı restorandadır (İK-27) ve içeren ürün menü türündedir (İK-07) (KG-17).
CREATE TABLE menu_icerik (
  menu_id     INT NOT NULL,
  bilesen_id  INT NOT NULL,
  restoran_id INT NOT NULL,
  menu_tur    VARCHAR(5) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL DEFAULT 'menu',
  miktar      SMALLINT NOT NULL DEFAULT 1,
  CONSTRAINT pk_menu_icerik PRIMARY KEY (menu_id, bilesen_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE secenek_grubu (
  grup_id     INT NOT NULL AUTO_INCREMENT,
  restoran_id INT NOT NULL,
  ad          VARCHAR(50) NOT NULL,
  en_az       TINYINT NOT NULL DEFAULT 0,
  en_cok      TINYINT NOT NULL DEFAULT 1,
  CONSTRAINT pk_secenek_grubu PRIMARY KEY (grup_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE secenek (
  secenek_id INT NOT NULL AUTO_INCREMENT,
  grup_id    INT NOT NULL,
  ad         VARCHAR(50) NOT NULL,
  ek_fiyat   DECIMAL(10,2) NOT NULL DEFAULT 0,
  CONSTRAINT pk_secenek PRIMARY KEY (secenek_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N BAGLI. restoran_id iki bileşik FK'de ortaktır: ürün ve grup aynı restorandadır (İK-21).
CREATE TABLE urun_secenek_grubu (
  urun_id     INT NOT NULL,
  grup_id     INT NOT NULL,
  restoran_id INT NOT NULL,
  CONSTRAINT pk_urun_secenek_grubu PRIMARY KEY (urun_id, grup_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- ---------------------------------------------------------------- Müşteri ve kurye

CREATE TABLE musteri (
  musteri_id INT NOT NULL AUTO_INCREMENT,
  eposta     VARCHAR(254) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
  ad         VARCHAR(50) NOT NULL,
  soyad      VARCHAR(50) NOT NULL,
  CONSTRAINT pk_musteri PRIMARY KEY (musteri_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- Çok değerli nitelik
CREATE TABLE musteri_telefon (
  musteri_id INT NOT NULL,
  telefon    VARCHAR(20) NOT NULL,
  CONSTRAINT pk_musteri_telefon PRIMARY KEY (musteri_id, telefon)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- varsayilan_musteri_id: yalnız varsayılan adreste dolu; UNIQUE ile koşullu benzersizlik (İK-24, KG-11).
CREATE TABLE adres (
  adres_id              INT NOT NULL AUTO_INCREMENT,
  musteri_id            INT NOT NULL,
  mahalle_id            INT NOT NULL,
  baslik                VARCHAR(30) NOT NULL,
  acik_adres            VARCHAR(255) NOT NULL,
  varsayilan            BOOLEAN NOT NULL DEFAULT FALSE,
  varsayilan_musteri_id INT GENERATED ALWAYS AS (IF(varsayilan, musteri_id, NULL)) VIRTUAL,
  CONSTRAINT pk_adres PRIMARY KEY (adres_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE kurye (
  kurye_id INT NOT NULL AUTO_INCREMENT,
  ad       VARCHAR(100) NOT NULL,
  telefon  VARCHAR(20) NOT NULL,
  CONSTRAINT pk_kurye PRIMARY KEY (kurye_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- ---------------------------------------------------------------- Sipariş durum makinesi (İK-19)

CREATE TABLE siparis_durumu (
  durum_kodu VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL,
  ad         VARCHAR(30) NOT NULL,
  CONSTRAINT pk_siparis_durumu PRIMARY KEY (durum_kodu)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N öz-ilişki IZINLI_GECIS
CREATE TABLE durum_gecisi (
  eski_durum VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL,
  yeni_durum VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL,
  CONSTRAINT pk_durum_gecisi PRIMARY KEY (eski_durum, yeni_durum)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- ---------------------------------------------------------------- Sipariş

-- toplam_tutar saklanan türetilmiş değerdir (KG-05, KG-09); V5'teki tetikleyiciler güncel tutar (İK-16).
-- teslimat_ucreti sipariş anının kopyasıdır (İK-23).
CREATE TABLE siparis (
  siparis_id      INT NOT NULL AUTO_INCREMENT,
  musteri_id      INT NOT NULL,
  adres_id        INT NOT NULL,
  restoran_id     INT NOT NULL,
  kurye_id        INT NULL,
  durum           VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL DEFAULT 'alindi',
  siparis_zamani  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  teslim_zamani   TIMESTAMP NULL DEFAULT NULL,
  teslimat_ucreti DECIMAL(10,2) NOT NULL,
  toplam_tutar    DECIMAL(10,2) NOT NULL DEFAULT 0,
  CONSTRAINT pk_siparis PRIMARY KEY (siparis_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N DURUM_GECMISI. Geçişler döngüsüz olduğundan sipariş bir duruma en çok bir kez girer (KG-14).
CREATE TABLE siparis_durum_gecmisi (
  siparis_id INT NOT NULL,
  durum      VARCHAR(20) CHARACTER SET ascii COLLATE ascii_nopad_bin NOT NULL,
  zaman      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_siparis_durum_gecmisi PRIMARY KEY (siparis_id, durum)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- Zayıf varlık: kısmi anahtar kalem_no. birim_fiyat sipariş anının kopyasıdır (İK-04).
CREATE TABLE siparis_kalemi (
  siparis_id  INT NOT NULL,
  kalem_no    SMALLINT NOT NULL,
  restoran_id INT NOT NULL,
  urun_id     INT NOT NULL,
  miktar      SMALLINT NOT NULL DEFAULT 1,
  birim_fiyat DECIMAL(10,2) NOT NULL,
  CONSTRAINT pk_siparis_kalemi PRIMARY KEY (siparis_id, kalem_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

-- M:N SECILEN. ek_fiyat_anlik sipariş anının kopyasıdır (İK-04).
CREATE TABLE kalem_secenek (
  siparis_id     INT NOT NULL,
  kalem_no       SMALLINT NOT NULL,
  secenek_id     INT NOT NULL,
  ek_fiyat_anlik DECIMAL(10,2) NOT NULL,
  CONSTRAINT pk_kalem_secenek PRIMARY KEY (siparis_id, kalem_no, secenek_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;

CREATE TABLE degerlendirme (
  degerlendirme_id INT NOT NULL AUTO_INCREMENT,
  siparis_id       INT NOT NULL,
  puan             TINYINT NOT NULL,
  yorum            VARCHAR(1000) NULL,
  zaman            TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_degerlendirme PRIMARY KEY (degerlendirme_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_turkish_ci;
