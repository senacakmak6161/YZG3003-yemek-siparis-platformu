"""MariaDB hatalarını hata numarası ve kısıt adına göre anlaşılır Türkçe iletilere çevirir (M4).

Kurallar veritabanında sağlanır (KG-26); uygulama kuralı tekrar denetlemez, yalnız reddin nedenini
kullanıcıya anlatır. Hata numaraları docs/kural_izlenebilirlik.md ile aynıdır:
    4025 CHECK · 1062 UNIQUE/PK · 1452 FK (üst kayıt yok) · 1451 FK (alt kayıt var) · 1048 NOT NULL
    450NN tetikleyici/yordam (İK-NN)
"""

import re

import mariadb


class UygulamaHatasi(Exception):
    """Uygulamanın kendi ürettiği, kullanıcıya olduğu gibi gösterilen hata."""


CHECK_ILETILERI = {
    "ck_restoran_asgari_sepet": "Asgari sepet tutarı negatif olamaz (İK-08).",
    "ck_calisma_saati_gun": "Gün 1 (pazartesi) ile 7 (pazar) arasında olmalı.",
    "ck_calisma_saati_aralik": "Saat 00:00 ile 23:59 arasında olmalı.",
    "ck_calisma_saati_ayni": "Açılış ve kapanış saati aynı olamaz (İK-18).",
    "ck_teslimat_bolgesi_ucret": "Teslimat ücreti negatif olamaz (İK-08).",
    "ck_teslimat_bolgesi_sure": "Tahmini teslim süresi en az 1 dakika olmalı (İK-08).",
    "ck_urun_fiyat": "Ürün fiyatı negatif olamaz (İK-08).",
    "ck_urun_porsiyon": "Porsiyon gramajı en az 1 olmalı (İK-08).",
    "ck_urun_kisi": "Menünün kişi sayısı en az 1 olmalı (İK-08).",
    "ck_urun_tur": "Ürün türü 'tekil' ya da 'menu' olmalı (İK-25).",
    "ck_urun_alt_sinif": "Tekil üründe yalnız porsiyon gramajı, menüde yalnız kişi sayısı girilir (İK-25).",
    "ck_menu_icerik_kendisi": "Bir menü kendisini içeremez (İK-07).",
    "ck_menu_icerik_tur": "Yalnız menü türündeki ürünlere bileşen eklenebilir (İK-07).",
    "ck_menu_icerik_miktar": "Menüdeki bileşen miktarı en az 1 olmalı (İK-08).",
    "ck_secenek_grubu_sinir": "Seçenek grubunda 0 ≤ en az ≤ en çok ve en çok ≥ 1 olmalı (İK-09).",
    "ck_secenek_ek_fiyat": "Seçeneğin ek fiyatı negatif olamaz (İK-08).",
    "ck_adres_varsayilan": "Varsayılan adres alanı yalnız evet ya da hayır olabilir.",
    "ck_siparis_zaman": "Teslim zamanı sipariş zamanından sonra olmalı (İK-12).",
    "ck_siparis_kurye": "Yola çıkan ya da teslim edilen siparişin bir kuryesi olmalı (İK-13).",
    "ck_siparis_durum_teslim": "Teslim zamanı yalnız teslim edilmiş siparişte girilir (İK-22).",
    "ck_siparis_teslimat_ucreti": "Teslimat ücreti negatif olamaz (İK-08).",
    "ck_siparis_toplam": "Sipariş toplamı negatif olamaz.",
    "ck_siparis_kalemi_miktar": "Sipariş kalemindeki miktar en az 1 olmalı (İK-08).",
    "ck_siparis_kalemi_fiyat": "Birim fiyat negatif olamaz (İK-08).",
    "ck_kalem_secenek_fiyat": "Seçeneğin ek fiyatı negatif olamaz (İK-08).",
    "ck_degerlendirme_puan": "Puan 1 ile 5 arasında olmalı (İK-15).",
}

UNIQUE_ILETILERI = {
    "uq_il_ad": "Bu adla bir il zaten kayıtlı.",
    "uq_ilce_il_ad": "Bu ilde aynı adlı bir ilçe zaten var (İK-20).",
    "uq_mahalle_ilce_ad": "Bu ilçede aynı adlı bir mahalle zaten var (İK-20).",
    "uq_urun_restoran_ad": "Bu restoranda aynı adlı bir ürün zaten var (İK-06).",
    "uq_musteri_eposta": "Bu e-posta adresiyle kayıtlı bir müşteri zaten var (İK-14).",
    "uq_adres_varsayilan": "Müşterinin zaten bir varsayılan adresi var (İK-24).",
    "uq_degerlendirme_siparis": "Bu sipariş zaten değerlendirilmiş (İK-05).",
    "PRIMARY": "Bu kayıt zaten var.",
}

FK_EKSIK_ILETILERI = {  # 1452: bağlanılan kayıt yok
    "fk_urun_restoran": "Böyle bir restoran yok (İK-06).",
    "fk_menu_icerik_menu": "Bileşen yalnız aynı restoranın menüsüne eklenebilir (İK-07, İK-27).",
    "fk_menu_icerik_bilesen": "Menüye yalnız aynı restoranın ürünleri eklenebilir (İK-27).",
    "fk_urun_secenek_grubu_urun": "Ürün bu restorana ait değil (İK-21).",
    "fk_urun_secenek_grubu_grup": "Ürüne yalnız aynı restoranın seçenek grupları bağlanabilir (İK-21).",
    "fk_adres_mahalle": "Böyle bir mahalle yok (İK-20).",
    "fk_mahalle_ilce": "Böyle bir ilçe yok (İK-20).",
    "fk_ilce_il": "Böyle bir il yok (İK-20).",
    "fk_siparis_musteri": "Böyle bir müşteri yok.",
    "fk_siparis_adres": "Sipariş yalnız müşterinin kendi adreslerinden birine verilebilir (İK-17).",
    "fk_siparis_restoran": "Böyle bir restoran yok.",
    "fk_siparis_kurye": "Böyle bir kurye yok.",
    "fk_siparis_durum": "Geçersiz sipariş durumu (İK-22).",
    "fk_siparis_kalemi_siparis": "Kalemin restoranı siparişin restoranıyla aynı olmalı (İK-10).",
    "fk_siparis_kalemi_urun": "Siparişe yalnız aynı restoranın ürünleri eklenebilir (İK-10).",
    "fk_kalem_secenek_secenek": "Böyle bir seçenek yok.",
    "fk_degerlendirme_siparis": "Böyle bir sipariş yok.",
}

FK_KULLANIMDA_ILETILERI = {  # 1451: silinmek ya da değiştirilmek istenen kaydı kullanan kayıtlar var
    "fk_siparis_musteri": "Siparişi olan müşteri silinemez.",
    "fk_siparis_adres": "Siparişte kullanılmış adres silinemez.",
    "fk_siparis_restoran": "Siparişi olan restoran silinemez.",
    "fk_siparis_kurye": "Sipariş taşımış kurye silinemez.",
    "fk_siparis_kalemi_urun": "Satılmış ürün silinemez.",
    "fk_kalem_secenek_secenek": "Siparişte seçilmiş seçenek silinemez.",
    "fk_menu_icerik_bilesen": "Bir menünün bileşeni olan ürün silinemez.",
    "fk_menu_icerik_menu": "Bileşeni olan menünün türü değiştirilemez (İK-07).",
    "fk_urun_restoran": "Ürünü olan restoran silinemez.",
    "fk_mahalle_ilce": "Mahallesi olan ilçe silinemez (İK-20).",
    "fk_ilce_il": "İlçesi olan il silinemez (İK-20).",
}

SUTUN_ADLARI = {"tur": "ürün türü", "ad": "ad", "eposta": "e-posta", "fiyat": "fiyat", "puan": "puan"}


def _ad(desen, ileti):
    eslesme = re.search(desen, ileti or "")
    return eslesme.group(1) if eslesme else None


def turkce_hata(hata):
    """Bir hatayı kullanıcıya gösterilecek Türkçe iletiye çevirir."""
    if isinstance(hata, UygulamaHatasi):
        return str(hata)
    if not isinstance(hata, mariadb.Error):
        return f"Beklenmeyen hata: {hata}"

    no = getattr(hata, "errno", None)
    ileti = str(hata)

    if no == 4025:
        ad = _ad(r"CONSTRAINT `([^`]+)`", ileti)
        return CHECK_ILETILERI.get(ad, f"Girilen değer bir kuralı çiğniyor ({ad}).")
    if no == 1062:
        ad = _ad(r"for key '(?:[^'.]+\.)?([^']+)'", ileti)
        return UNIQUE_ILETILERI.get(ad, "Bu kayıt zaten var.")
    if no == 1452:
        ad = _ad(r"CONSTRAINT `([^`]+)`", ileti)
        return FK_EKSIK_ILETILERI.get(ad, "Bağlanılan kayıt bulunamadı.")
    if no == 1451:
        ad = _ad(r"CONSTRAINT `([^`]+)`", ileti)
        return FK_KULLANIMDA_ILETILERI.get(ad, "Bu kaydı kullanan başka kayıtlar olduğu için işlem yapılamaz.")
    if no == 1048:
        sutun = _ad(r"Column '([^']+)'", ileti)
        return f"'{SUTUN_ADLARI.get(sutun, sutun)}' boş bırakılamaz."
    if no is not None and 45001 <= no <= 45099:
        # Tetikleyici ve yordamlar (V5) iletilerini zaten Türkçe yazar; kural numarasını ekleriz.
        metin = ileti.split(": ", 1)[-1] if ileti.startswith("(") else ileti
        return f"{metin} (İK-{no - 45000:02d})"
    if no in (2002, 2003, 2005):
        return "Veritabanı sunucusuna bağlanılamadı. MariaDB çalışıyor mu?"
    if no == 1045:
        return "Veritabanı kullanıcı adı ya da parolası hatalı."
    if no == 1049:
        return "Veritabanı bulunamadı. Önce kur.sql ile kurulum yapın."
    return f"Veritabanı hatası {no}: {ileti}"
