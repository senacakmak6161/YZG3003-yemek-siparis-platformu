-- V2__kisitlar.sql: UNIQUE, CHECK ve FK kısıtları, durum makinesinin tanımı (Ç5)
-- MariaDB 12.3 LTS. V1__sema.sql'den sonra çalışır.
-- FK eylemlerinin gerekçesi: docs/karar_gunlugu.md, KG-20 (ON DELETE) ve KG-21 (ON UPDATE).

SET NAMES utf8mb4;

-- ================================================================ 1. UNIQUE

ALTER TABLE il
  ADD CONSTRAINT uq_il_ad UNIQUE (ad);

ALTER TABLE ilce
  ADD CONSTRAINT uq_ilce_il_ad UNIQUE (il_id, ad);                                -- İK-20

ALTER TABLE mahalle
  ADD CONSTRAINT uq_mahalle_ilce_ad UNIQUE (ilce_id, ad);                         -- İK-20

ALTER TABLE urun
  ADD CONSTRAINT uq_urun_restoran_ad UNIQUE (restoran_id, ad),                    -- İK-06
  ADD CONSTRAINT uq_urun_restoran_urun UNIQUE (restoran_id, urun_id),             -- bileşik FK hedefi (İK-10, 21, 27)
  ADD CONSTRAINT uq_urun_restoran_urun_tur UNIQUE (restoran_id, urun_id, tur);    -- bileşik FK hedefi (İK-07)

ALTER TABLE secenek_grubu
  ADD CONSTRAINT uq_secenek_grubu_restoran_grup UNIQUE (restoran_id, grup_id);    -- bileşik FK hedefi (İK-21)

ALTER TABLE musteri
  ADD CONSTRAINT uq_musteri_eposta UNIQUE (eposta);                               -- İK-14

ALTER TABLE adres
  ADD CONSTRAINT uq_adres_musteri_adres UNIQUE (musteri_id, adres_id),            -- bileşik FK hedefi (İK-17)
  ADD CONSTRAINT uq_adres_varsayilan UNIQUE (varsayilan_musteri_id);              -- koşullu benzersizlik (İK-24)

ALTER TABLE siparis
  ADD CONSTRAINT uq_siparis_siparis_restoran UNIQUE (siparis_id, restoran_id);    -- bileşik FK hedefi (İK-10)

ALTER TABLE degerlendirme
  ADD CONSTRAINT uq_degerlendirme_siparis UNIQUE (siparis_id);                    -- İK-05

-- ================================================================ 2. CHECK

ALTER TABLE restoran
  ADD CONSTRAINT ck_restoran_asgari_sepet CHECK (asgari_sepet_tutari >= 0);       -- İK-08

ALTER TABLE calisma_saati
  ADD CONSTRAINT ck_calisma_saati_gun CHECK (gun BETWEEN 1 AND 7),
  ADD CONSTRAINT ck_calisma_saati_aralik CHECK (                                  -- TIME 24 saati aşan ve negatif değer de alır
        acilis  BETWEEN '00:00:00' AND '23:59:59'
    AND kapanis BETWEEN '00:00:00' AND '23:59:59'),
  ADD CONSTRAINT ck_calisma_saati_ayni CHECK (acilis <> kapanis);                 -- İK-18

ALTER TABLE teslimat_bolgesi
  ADD CONSTRAINT ck_teslimat_bolgesi_ucret CHECK (teslimat_ucreti >= 0),          -- İK-08
  ADD CONSTRAINT ck_teslimat_bolgesi_sure CHECK (tahmini_sure_dk >= 1);           -- İK-08

ALTER TABLE urun
  ADD CONSTRAINT ck_urun_fiyat CHECK (fiyat >= 0),                                -- İK-08
  ADD CONSTRAINT ck_urun_porsiyon CHECK (porsiyon_gram >= 1),                     -- İK-08
  ADD CONSTRAINT ck_urun_kisi CHECK (kisi_sayisi >= 1),                           -- İK-08
  ADD CONSTRAINT ck_urun_tur CHECK (tur IN ('tekil', 'menu')),                    -- İK-25
  ADD CONSTRAINT ck_urun_alt_sinif CHECK (                                        -- İK-25: her tür yalnız kendi niteliğini taşır
        (tur <> 'tekil' OR (porsiyon_gram IS NOT NULL AND kisi_sayisi IS NULL))
    AND (tur <> 'menu'  OR (kisi_sayisi IS NOT NULL AND porsiyon_gram IS NULL)));

ALTER TABLE menu_icerik
  ADD CONSTRAINT ck_menu_icerik_kendisi CHECK (menu_id <> bilesen_id),            -- İK-07
  ADD CONSTRAINT ck_menu_icerik_tur CHECK (menu_tur = 'menu'),                    -- İK-07
  ADD CONSTRAINT ck_menu_icerik_miktar CHECK (miktar >= 1);                       -- İK-08

ALTER TABLE secenek_grubu
  ADD CONSTRAINT ck_secenek_grubu_sinir CHECK (en_az >= 0 AND en_az <= en_cok AND en_cok >= 1);  -- İK-09

ALTER TABLE secenek
  ADD CONSTRAINT ck_secenek_ek_fiyat CHECK (ek_fiyat >= 0);                       -- İK-08

ALTER TABLE adres
  ADD CONSTRAINT ck_adres_varsayilan CHECK (varsayilan IN (0, 1));                -- BOOLEAN = TINYINT(1), 2 de alır

ALTER TABLE durum_gecisi
  ADD CONSTRAINT ck_durum_gecisi_farkli CHECK (eski_durum <> yeni_durum);

ALTER TABLE siparis
  ADD CONSTRAINT ck_siparis_zaman CHECK (teslim_zamani > siparis_zamani),         -- İK-12 (teslim_zamani NULL ise geçer)
  ADD CONSTRAINT ck_siparis_kurye CHECK (                                         -- İK-13
       durum NOT IN ('yolda', 'teslim_edildi') OR kurye_id IS NOT NULL),
  ADD CONSTRAINT ck_siparis_durum_teslim CHECK (                                  -- İK-22: ancak ve ancak
       (durum = 'teslim_edildi') = (teslim_zamani IS NOT NULL)),
  ADD CONSTRAINT ck_siparis_teslimat_ucreti CHECK (teslimat_ucreti >= 0),         -- İK-08
  ADD CONSTRAINT ck_siparis_toplam CHECK (toplam_tutar >= 0);

ALTER TABLE siparis_kalemi
  ADD CONSTRAINT ck_siparis_kalemi_no CHECK (kalem_no >= 1),
  ADD CONSTRAINT ck_siparis_kalemi_miktar CHECK (miktar >= 1),                    -- İK-08
  ADD CONSTRAINT ck_siparis_kalemi_fiyat CHECK (birim_fiyat >= 0);                -- İK-08

ALTER TABLE kalem_secenek
  ADD CONSTRAINT ck_kalem_secenek_fiyat CHECK (ek_fiyat_anlik >= 0);              -- İK-08

ALTER TABLE degerlendirme
  ADD CONSTRAINT ck_degerlendirme_puan CHECK (puan BETWEEN 1 AND 5);              -- İK-15

-- ================================================================ 3. FOREIGN KEY

-- Adres hiyerarşisi (İK-20)
ALTER TABLE ilce
  ADD CONSTRAINT fk_ilce_il FOREIGN KEY (il_id)
    REFERENCES il (il_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE mahalle
  ADD CONSTRAINT fk_mahalle_ilce FOREIGN KEY (ilce_id)
    REFERENCES ilce (ilce_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Restoran
ALTER TABLE calisma_saati
  ADD CONSTRAINT fk_calisma_saati_restoran FOREIGN KEY (restoran_id)
    REFERENCES restoran (restoran_id) ON DELETE CASCADE ON UPDATE RESTRICT;

ALTER TABLE teslimat_bolgesi
  ADD CONSTRAINT fk_teslimat_bolgesi_restoran FOREIGN KEY (restoran_id)
    REFERENCES restoran (restoran_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_teslimat_bolgesi_mahalle FOREIGN KEY (mahalle_id)
    REFERENCES mahalle (mahalle_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Ürün, menü ve seçenekler
ALTER TABLE urun
  ADD CONSTRAINT fk_urun_restoran FOREIGN KEY (restoran_id)                       -- İK-06
    REFERENCES restoran (restoran_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE menu_icerik
  ADD CONSTRAINT fk_menu_icerik_menu FOREIGN KEY (restoran_id, menu_id, menu_tur) -- İK-07, İK-27
    REFERENCES urun (restoran_id, urun_id, tur) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_menu_icerik_bilesen FOREIGN KEY (restoran_id, bilesen_id)     -- İK-27
    REFERENCES urun (restoran_id, urun_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE secenek_grubu
  ADD CONSTRAINT fk_secenek_grubu_restoran FOREIGN KEY (restoran_id)              -- İK-21
    REFERENCES restoran (restoran_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE secenek
  ADD CONSTRAINT fk_secenek_grup FOREIGN KEY (grup_id)
    REFERENCES secenek_grubu (grup_id) ON DELETE CASCADE ON UPDATE RESTRICT;

ALTER TABLE urun_secenek_grubu
  ADD CONSTRAINT fk_urun_secenek_grubu_urun FOREIGN KEY (restoran_id, urun_id)    -- İK-21
    REFERENCES urun (restoran_id, urun_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_urun_secenek_grubu_grup FOREIGN KEY (restoran_id, grup_id)    -- İK-21
    REFERENCES secenek_grubu (restoran_id, grup_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Müşteri
ALTER TABLE musteri_telefon
  ADD CONSTRAINT fk_musteri_telefon_musteri FOREIGN KEY (musteri_id)
    REFERENCES musteri (musteri_id) ON DELETE CASCADE ON UPDATE RESTRICT;

ALTER TABLE adres
  ADD CONSTRAINT fk_adres_musteri FOREIGN KEY (musteri_id)
    REFERENCES musteri (musteri_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_adres_mahalle FOREIGN KEY (mahalle_id)                        -- İK-20
    REFERENCES mahalle (mahalle_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Durum makinesi (İK-19)
ALTER TABLE durum_gecisi
  ADD CONSTRAINT fk_durum_gecisi_eski FOREIGN KEY (eski_durum)
    REFERENCES siparis_durumu (durum_kodu) ON DELETE RESTRICT ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_durum_gecisi_yeni FOREIGN KEY (yeni_durum)
    REFERENCES siparis_durumu (durum_kodu) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Sipariş
ALTER TABLE siparis
  ADD CONSTRAINT fk_siparis_musteri FOREIGN KEY (musteri_id)
    REFERENCES musteri (musteri_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_adres FOREIGN KEY (musteri_id, adres_id)              -- İK-17
    REFERENCES adres (musteri_id, adres_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_restoran FOREIGN KEY (restoran_id)
    REFERENCES restoran (restoran_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_kurye FOREIGN KEY (kurye_id)
    REFERENCES kurye (kurye_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_durum FOREIGN KEY (durum)                             -- İK-19, İK-22
    REFERENCES siparis_durumu (durum_kodu) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE siparis_durum_gecmisi
  ADD CONSTRAINT fk_siparis_durum_gecmisi_siparis FOREIGN KEY (siparis_id)
    REFERENCES siparis (siparis_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_durum_gecmisi_durum FOREIGN KEY (durum)
    REFERENCES siparis_durumu (durum_kodu) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE siparis_kalemi
  ADD CONSTRAINT fk_siparis_kalemi_siparis FOREIGN KEY (siparis_id, restoran_id)  -- İK-10
    REFERENCES siparis (siparis_id, restoran_id) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_siparis_kalemi_urun FOREIGN KEY (restoran_id, urun_id)        -- İK-10
    REFERENCES urun (restoran_id, urun_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE kalem_secenek
  ADD CONSTRAINT fk_kalem_secenek_kalem FOREIGN KEY (siparis_id, kalem_no)
    REFERENCES siparis_kalemi (siparis_id, kalem_no) ON DELETE CASCADE ON UPDATE RESTRICT,
  ADD CONSTRAINT fk_kalem_secenek_secenek FOREIGN KEY (secenek_id)
    REFERENCES secenek (secenek_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE degerlendirme
  ADD CONSTRAINT fk_degerlendirme_siparis FOREIGN KEY (siparis_id)
    REFERENCES siparis (siparis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- ================================================================ 4. Durum makinesinin tanımı (İK-19, İK-22, KG-23)
-- Bu satırlar örnek veri değil, kuralın kendisidir; V3__veri.sql bunları yeniden eklemez.

INSERT INTO siparis_durumu (durum_kodu, ad) VALUES
  ('alindi',        'Alındı'),
  ('hazirlaniyor',  'Hazırlanıyor'),
  ('yolda',         'Yolda'),
  ('teslim_edildi', 'Teslim edildi'),
  ('iptal',         'İptal');

INSERT INTO durum_gecisi (eski_durum, yeni_durum) VALUES
  ('alindi',       'hazirlaniyor'),
  ('hazirlaniyor', 'yolda'),
  ('yolda',        'teslim_edildi'),
  ('alindi',       'iptal'),
  ('hazirlaniyor', 'iptal'),
  ('yolda',        'iptal');
