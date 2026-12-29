"""Kullanım durumları (M4). Bütün sorgular parametrelidir: değerler SQL metnine eklenmez, ? ile gönderilir.

Okuyan:     1 restoranları listele · 2 menüyü göster · 4 sipariş geçmişi
Değiştiren: 3 sipariş ver (çok adımlı, tek transaction) · 5 sipariş durumunu ilerlet
            6 değerlendirme yap · 7 restorana ürün ekle
"""

import json
from hatalar import UygulamaHatasi
from vt import islem, sorgu


# ---------------------------------------------------------------- yardımcı

def musteri_bul(eposta):
    satirlar = sorgu("SELECT musteri_id, ad, soyad FROM musteri WHERE eposta = ?", (eposta,))
    if not satirlar:
        raise UygulamaHatasi("Bu e-posta adresiyle kayıtlı müşteri yok.")
    return satirlar[0]


def musteri_adresleri(musteri_id):
    return sorgu(
        """SELECT a.adres_id, a.baslik, a.acik_adres, m.ad AS mahalle, c.ad AS ilce, a.varsayilan
             FROM adres a
             JOIN mahalle m ON m.mahalle_id = a.mahalle_id
             JOIN ilce c    ON c.ilce_id    = m.ilce_id
            WHERE a.musteri_id = ?
            ORDER BY a.varsayilan DESC, a.adres_id""",
        (musteri_id,),
    )


# ---------------------------------------------------------------- 1. restoranları listele

def restoranlari_listele(adres_id, an=None):
    """Adresin mahallesine teslimat yapan restoranlar; şu an açık olup olmadıkları (KG-06 yorumu).

    an verilmezse saat, bilgisayarın saat diliminden bağımsız olsun diye veritabanından (+03:00) alınır."""
    if an is None:
        an = sorgu("SELECT NOW() AS an")[0]["an"]
    return sorgu(
        """SELECT r.restoran_id, r.ad, tb.teslimat_ucreti, tb.tahmini_sure_dk, r.asgari_sepet_tutari,
                  CASE WHEN EXISTS (
                         SELECT 1 FROM calisma_saati cs
                          WHERE cs.restoran_id = r.restoran_id
                            AND cs.gun = WEEKDAY(?) + 1
                            AND ((cs.acilis < cs.kapanis AND TIME(?) >= cs.acilis AND TIME(?) < cs.kapanis)
                              OR (cs.kapanis < cs.acilis AND TIME(?) >= cs.acilis)))
                       OR EXISTS (                       -- dünün gece yarısını geçen kaydı (KG-06)
                         SELECT 1 FROM calisma_saati cs
                          WHERE cs.restoran_id = r.restoran_id
                            AND cs.gun = WEEKDAY(? - INTERVAL 1 DAY) + 1
                            AND cs.kapanis < cs.acilis AND TIME(?) < cs.kapanis)
                       THEN 'açık' ELSE 'kapalı' END AS durum
             FROM adres a
             JOIN teslimat_bolgesi tb ON tb.mahalle_id = a.mahalle_id
             JOIN restoran r          ON r.restoran_id = tb.restoran_id
            WHERE a.adres_id = ?
            ORDER BY durum, tb.tahmini_sure_dk""",
        (an, an, an, an, an, an, adres_id),
    )


# ---------------------------------------------------------------- 2. menüyü göster

def menuyu_goster(restoran_id):
    urunler = sorgu(
        """SELECT u.urun_id, u.ad, u.tur, u.fiyat,
                  (SELECT GROUP_CONCAT(CONCAT(mi.miktar, ' × ', b.ad) ORDER BY b.ad SEPARATOR ', ')
                     FROM menu_icerik mi JOIN urun b ON b.urun_id = mi.bilesen_id
                    WHERE mi.menu_id = u.urun_id) AS icerik,
                  (SELECT GROUP_CONCAT(CONCAT(g.ad, ' (', g.en_az, '–', g.en_cok, ')') ORDER BY g.ad SEPARATOR ', ')
                     FROM urun_secenek_grubu ug JOIN secenek_grubu g ON g.grup_id = ug.grup_id
                    WHERE ug.urun_id = u.urun_id) AS secenekler
             FROM urun u
            WHERE u.restoran_id = ?
            ORDER BY u.tur DESC, u.ad""",
        (restoran_id,),
    )
    if not urunler:
        raise UygulamaHatasi("Bu restoranın menüsünde ürün yok ya da restoran bulunamadı.")
    return urunler


def urun_secenekleri(urun_id):
    return sorgu(
        """SELECT s.secenek_id, g.ad AS grup, s.ad, s.ek_fiyat
             FROM urun_secenek_grubu ug
             JOIN secenek s ON s.grup_id = ug.grup_id
             JOIN secenek_grubu g ON g.grup_id = ug.grup_id
            WHERE ug.urun_id = ?
            ORDER BY g.ad, s.ad""",
        (urun_id,),
    )


# ---------------------------------------------------------------- 3. sipariş ver (tek transaction)

def siparis_ver(musteri_id, adres_id, restoran_id, kalemler):
    """Sipariş ve kalemlerini tek transaction'da ekler. Herhangi bir adım hata verirse hiçbir satır kalmaz.

    kalemler: [(urun_id, miktar, [secenek_id, ...]), ...]
    Fiyatlar kullanıcıdan alınmaz; sipariş anındaki değerler veritabanından kopyalanır (İK-04, İK-23).
    Toplam tutar veritabanında tetikleyiciyle hesaplanır (İK-16, KG-05).
    """
    if not kalemler:
        raise UygulamaHatasi("Sipariş en az bir kalem içermeli (İK-26).")

    with islem() as cur:
        cur.execute(
            """SELECT tb.teslimat_ucreti
                 FROM adres a JOIN teslimat_bolgesi tb ON tb.mahalle_id = a.mahalle_id
                WHERE a.adres_id = ? AND tb.restoran_id = ?""",
            (adres_id, restoran_id),
        )
        satir = cur.fetchone()
        if satir is None:
            raise UygulamaHatasi("Restoran bu adresin mahallesine teslimat yapmıyor (İK-03).")
        teslimat_ucreti = satir[0]

        cur.execute(
            """INSERT INTO siparis (musteri_id, adres_id, restoran_id, teslimat_ucreti)
               VALUES (?, ?, ?, ?)""",
            (musteri_id, adres_id, restoran_id, teslimat_ucreti),
        )
        siparis_id = cur.lastrowid

        for kalem_no, (urun_id, miktar, secenek_idler) in enumerate(kalemler, start=1):
            cur.execute(
                """INSERT INTO siparis_kalemi (siparis_id, kalem_no, restoran_id, urun_id, miktar, birim_fiyat)
                   SELECT ?, ?, ?, u.urun_id, ?, u.fiyat FROM urun u WHERE u.urun_id = ?""",
                (siparis_id, kalem_no, restoran_id, miktar, urun_id),
            )
            if cur.rowcount != 1:
                raise UygulamaHatasi(f"{kalem_no}. kalemdeki ürün bulunamadı.")
            for secenek_id in secenek_idler:
                cur.execute(
                    """INSERT INTO kalem_secenek (siparis_id, kalem_no, secenek_id, ek_fiyat_anlik)
                       SELECT ?, ?, s.secenek_id, s.ek_fiyat FROM secenek s WHERE s.secenek_id = ?""",
                    (siparis_id, kalem_no, secenek_id),
                )
                if cur.rowcount != 1:
                    raise UygulamaHatasi(f"{kalem_no}. kalemdeki seçenek bulunamadı.")

        # Son adım: bütün satırlar eklendikten sonra denetlenebilen kurallar (çalışma saati ve asgari sepet İK-03,
        # zorunlu seçim İK-02, en az bir kalem İK-26). Reddederse islem() bütün siparişi geri alır (KG-31).
        cur.execute("CALL sp_siparis_onayla(?)", (siparis_id,))
    return siparis_id


# ---------------------------------------------------------------- 4. sipariş geçmişi

def siparis_gecmisi(musteri_id):
    return sorgu(
        """SELECT s.siparis_id, DATE_FORMAT(s.siparis_zamani, '%d.%m.%Y %H:%i') AS zaman,
                  r.ad AS restoran, r.telefon AS restoran_tel, d.ad AS durum,
                  COUNT(k.kalem_no) AS kalem, s.toplam_tutar
             FROM siparis s
             JOIN restoran r        ON r.restoran_id = s.restoran_id
             JOIN siparis_durumu d  ON d.durum_kodu  = s.durum
             LEFT JOIN siparis_kalemi k ON k.siparis_id = s.siparis_id
            WHERE s.musteri_id = ?
            GROUP BY s.siparis_id, s.siparis_zamani, r.ad, r.telefon, d.ad, s.toplam_tutar
            ORDER BY s.siparis_zamani DESC
            LIMIT 20""",
        (musteri_id,),
    )


# ---------------------------------------------------------------- 5. sipariş durumunu ilerlet

def durumu_ilerlet(siparis_id, yeni_durum, kurye_id=None):
    """İzinli geçişi ve kurye / teslim zamanı kurallarını veritabanı denetler (İK-13, İK-19, İK-22)."""
    with islem() as cur:
        if yeni_durum == "teslim_edildi":
            cur.execute(
                "UPDATE siparis SET durum = ?, teslim_zamani = CURRENT_TIMESTAMP WHERE siparis_id = ?",
                (yeni_durum, siparis_id),
            )
        elif kurye_id is not None:
            cur.execute(
                "UPDATE siparis SET durum = ?, kurye_id = ? WHERE siparis_id = ?",
                (yeni_durum, kurye_id, siparis_id),
            )
        else:
            cur.execute("UPDATE siparis SET durum = ? WHERE siparis_id = ?", (yeni_durum, siparis_id))
        if cur.rowcount == 0:
            raise UygulamaHatasi("Sipariş bulunamadı ya da zaten bu durumda.")


# ---------------------------------------------------------------- 6. değerlendirme yap

def degerlendir(musteri_id, siparis_id, puan, yorum):
    with islem() as cur:
        cur.execute("SELECT musteri_id FROM siparis WHERE siparis_id = ?", (siparis_id,))
        satir = cur.fetchone()
        if satir is None or satir[0] != musteri_id:
            raise UygulamaHatasi("Yalnız kendi siparişinizi değerlendirebilirsiniz (İK-05).")
        cur.execute(
            "INSERT INTO degerlendirme (siparis_id, puan, yorum) VALUES (?, ?, ?)",
            (siparis_id, puan, yorum or None),
        )


# ---------------------------------------------------------------- 7. restorana ürün ekle

def urun_ekle(restoran_id, ad, fiyat, tur, porsiyon_gram=None, kisi_sayisi=None, bilesenler=None):
    """Tekil ürünü doğrudan ekler. Menü, bileşenleriyle birlikte sp_menu_ekle yordamıyla eklenir: menü fiyatının
    bileşen toplamını aşmaması (İK-01) ancak bütün bileşenler eklendikten sonra denetlenebilir (KG-30).

    bilesenler: menü için [(urun_id, miktar), ...]
    """
    with islem() as cur:
        if tur == "menu":
            if not bilesenler:
                raise UygulamaHatasi("Menü en az bir bileşen içermeli (İK-01).")
            cur.execute(
                "CALL sp_menu_ekle(?, ?, NULL, ?, ?, ?, @menu_id)",
                (restoran_id, ad, fiyat, kisi_sayisi,
                 json.dumps([{"urun_id": u, "miktar": m} for u, m in bilesenler])),
            )
            cur.execute("SELECT @menu_id")
            return cur.fetchone()[0]
        cur.execute(
            """INSERT INTO urun (restoran_id, ad, fiyat, tur, porsiyon_gram, kisi_sayisi)
               VALUES (?, ?, ?, ?, ?, ?)""",
            (restoran_id, ad, fiyat, tur, porsiyon_gram, kisi_sayisi),
        )
        return cur.lastrowid
