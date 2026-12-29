"""Yemek sipariş platformu: komut satırı uygulaması (M4).

Çalıştırma (depo kök dizininden):
    python modul/uygulama/yemek.py
Bağlantı ayarları için modul/uygulama/README.md dosyasına bakın.
"""

import sys
from decimal import Decimal, InvalidOperation

import mariadb

import islemler as i
from hatalar import UygulamaHatasi, turkce_hata
from vt import havuz

DURUMLAR = ["hazirlaniyor", "yolda", "teslim_edildi", "iptal"]


# ---------------------------------------------------------------- girdi ve çıktı yardımcıları

def tablo(satirlar, sutunlar=None):
    if not satirlar:
        print("  (kayıt yok)")
        return
    sutunlar = sutunlar or list(satirlar[0].keys())
    metin = [[("" if s[k] is None else str(s[k])) for k in sutunlar] for s in satirlar]
    genislik = [max(len(k), *(len(r[j]) for r in metin)) for j, k in enumerate(sutunlar)]
    print("  " + "  ".join(k.ljust(genislik[j]) for j, k in enumerate(sutunlar)))
    print("  " + "  ".join("-" * g for g in genislik))
    for r in metin:
        print("  " + "  ".join(r[j].ljust(genislik[j]) for j in range(len(sutunlar))))


def sor(metin, bos_olabilir=False):
    while True:
        deger = input(f"{metin}: ").strip()
        if deger or bos_olabilir:
            return deger
        print("  Bu alan boş bırakılamaz.")


def sor_sayi(metin, bos_olabilir=False):
    while True:
        deger = sor(metin, bos_olabilir)
        if deger == "" and bos_olabilir:
            return None
        if deger.lstrip("-").isdigit():
            return int(deger)
        print("  Lütfen bir tam sayı girin.")


def sor_tutar(metin):
    while True:
        try:
            return Decimal(sor(metin).replace(",", "."))
        except InvalidOperation:
            print("  Lütfen bir tutar girin (ör. 149,90).")


def musteri_sec():
    musteri = i.musteri_bul(sor("E-posta adresiniz"))
    print(f"  Hoş geldiniz, {musteri['ad']} {musteri['soyad']}.")
    return musteri["musteri_id"]


def adres_sec(musteri_id):
    adresler = i.musteri_adresleri(musteri_id)
    if not adresler:
        raise UygulamaHatasi("Kayıtlı adresiniz yok.")
    tablo(adresler, ["adres_id", "baslik", "mahalle", "ilce", "acik_adres"])
    return sor_sayi("Adres numarası (adres_id)")


# ---------------------------------------------------------------- kullanım durumları

def kd_restoranlar():
    musteri_id = musteri_sec()
    adres_id = adres_sec(musteri_id)
    tablo(i.restoranlari_listele(adres_id))


def kd_menu():
    restoran_id = sor_sayi("Restoran numarası (restoran_id)")
    tablo(i.menuyu_goster(restoran_id), ["urun_id", "ad", "tur", "fiyat", "icerik", "secenekler"])


def kd_siparis_ver():
    musteri_id = musteri_sec()
    adres_id = adres_sec(musteri_id)
    restoran_id = sor_sayi("Restoran numarası (restoran_id)")
    tablo(i.menuyu_goster(restoran_id), ["urun_id", "ad", "tur", "fiyat"])

    kalemler = []
    print("  Ürünleri tek tek ekleyin; bitirmek için ürün numarasını boş bırakın.")
    while True:
        urun_id = sor_sayi(f"{len(kalemler) + 1}. ürün numarası", bos_olabilir=True)
        if urun_id is None:
            break
        miktar = sor_sayi("  Miktar")
        secenekler = []
        mevcut = i.urun_secenekleri(urun_id)
        if mevcut:
            tablo(mevcut)
            secim = sor("  Seçenek numaraları (virgülle; yoksa boş)", bos_olabilir=True)
            secenekler = [int(s) for s in secim.replace(" ", "").split(",") if s.isdigit()]
        kalemler.append((urun_id, miktar, secenekler))

    siparis_id = i.siparis_ver(musteri_id, adres_id, restoran_id, kalemler)
    print(f"  ✔ Siparişiniz alındı. Sipariş numarası: {siparis_id}")


def kd_gecmis():
    tablo(i.siparis_gecmisi(musteri_sec()))


def kd_durum():
    siparis_id = sor_sayi("Sipariş numarası")
    for n, d in enumerate(DURUMLAR, start=1):
        print(f"  {n}) {d}")
    yeni = DURUMLAR[sor_sayi("Yeni durum") - 1]
    kurye_id = sor_sayi("Kurye numarası (yola çıkarken; yoksa boş)", bos_olabilir=True) if yeni == "yolda" else None
    i.durumu_ilerlet(siparis_id, yeni, kurye_id)
    print(f"  ✔ Sipariş {siparis_id} artık '{yeni}' durumunda.")


def kd_degerlendir():
    musteri_id = musteri_sec()
    siparis_id = sor_sayi("Sipariş numarası")
    puan = sor_sayi("Puan (1–5)")
    yorum = sor("Yorum (isteğe bağlı)", bos_olabilir=True)
    i.degerlendir(musteri_id, siparis_id, puan, yorum)
    print("  ✔ Değerlendirmeniz kaydedildi.")


def kd_urun_ekle():
    restoran_id = sor_sayi("Restoran numarası (restoran_id)")
    ad = sor("Ürün adı")
    fiyat = sor_tutar("Fiyat (TL)")
    tur = sor("Tür (tekil / menu)")
    porsiyon = kisi = None
    bilesenler = []
    if tur == "menu":
        kisi = sor_sayi("Kişi sayısı")
        print("  Menünün bileşenleri (bitirmek için ürün numarasını boş bırakın):")
        while True:
            b_id = sor_sayi(f"  {len(bilesenler) + 1}. bileşenin ürün numarası", bos_olabilir=True)
            if b_id is None:
                break
            bilesenler.append((b_id, sor_sayi("     Miktar")))
    else:
        porsiyon = sor_sayi("Porsiyon gramajı")
    urun_id = i.urun_ekle(restoran_id, ad, fiyat, tur, porsiyon, kisi, bilesenler)
    print(f"  ✔ Ürün eklendi. Ürün numarası: {urun_id}")


MENU = [
    ("Mahallemdeki restoranları listele", kd_restoranlar),
    ("Restoranın menüsünü göster", kd_menu),
    ("Sipariş ver", kd_siparis_ver),
    ("Sipariş geçmişim", kd_gecmis),
    ("Sipariş durumunu ilerlet (restoran / kurye)", kd_durum),
    ("Siparişimi değerlendir", kd_degerlendir),
    ("Restorana ürün ekle (restoran)", kd_urun_ekle),
]


def baglan(deneme_sayisi=3):
    """Parolayı menüden önce sorar ve bağlantıyı dener; yanlış parolada yeniden sorar."""
    for deneme in range(1, deneme_sayisi + 1):
        try:
            havuz()
            return True
        except mariadb.Error as hata:
            print(f"  ✘ {turkce_hata(hata)}")
            if getattr(hata, "errno", None) != 1045 or deneme == deneme_sayisi:
                return False
            print("  Parolayı yeniden yazın (yazarken ekranda bir şey görünmez).")
    return False


def main():
    print("=== Yemek Sipariş Platformu ===")
    print("Veritabanına bağlanılıyor. Parola yazılırken ekranda bir şey görünmez; yazıp Enter'a basın.")
    if not baglan():
        sys.exit(1)
    print("  ✔ Bağlantı kuruldu.")
    while True:
        print()
        for n, (ad, _) in enumerate(MENU, start=1):
            print(f" {n}) {ad}")
        print(" 0) Çıkış")
        secim = input("Seçiminiz: ").strip()
        if secim == "0":
            return
        if not secim.isdigit() or not 1 <= int(secim) <= len(MENU):
            print("  Geçersiz seçim.")
            continue
        try:
            MENU[int(secim) - 1][1]()
        except (UygulamaHatasi, mariadb.Error) as hata:
            print(f"  ✘ {turkce_hata(hata)}")
        except (KeyboardInterrupt, EOFError):
            print("\n  İşlem iptal edildi.")


if __name__ == "__main__":
    try:
        main()
    except mariadb.Error as hata:
        print(f"✘ {turkce_hata(hata)}")
        sys.exit(1)
    except (KeyboardInterrupt, EOFError):
        print()
