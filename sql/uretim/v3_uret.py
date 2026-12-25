#!/usr/bin/env python3
"""V3__veri.sql üretim betiği (Ç6).

Çalıştırma (depo kök dizininden):
    python sql/uretim/v3_uret.py            -> sql/V3__veri.sql dosyasını yeniden yazar

Betik yalnız Python'un standart kitaplığını kullanır ve sabit tohumla (TOHUM) çalışır: her çalıştırmada
aynı dosyayı üretir. Bütün veri sentetiktir: kişi adları ad/soyad listelerinden rastgele eşlenir, telefonlar
atanmamış 0500 / 0200 önekleriyle, e-postalar ayrılmış .test alan adıyla üretilir, sokak adları uydurmadır.
İl ve ilçe adları gerçek coğrafi adlardır (kişisel veri değildir).

Üretilen veri, K2'deki kısıtların yanında K3'te tetikleyici ve yordamlarla sağlanacak kurallara da uyar
(İK-01, 02, 03, 04, 05, 09, 11, 16, 19, 23, 26): V5 bu veriden sonra kurulduğu için veri baştan doğru olmalıdır.
Denetim: tests/veri_denetimi.sql (her kural için ihlal sayısı 0 olmalı).
"""

import datetime as dt
import os
import random
from decimal import Decimal, ROUND_HALF_UP

TOHUM = 3003
SIMDI = dt.datetime(2026, 12, 25, 12, 0, 0)          # verinin "şimdi"si (yerel saat, +03:00)
BASLANGIC = dt.date(2025, 6, 1)                      # ilk sipariş günü
ZAM_TARIHI = dt.datetime(2026, 10, 1, 0, 0, 0)       # bazı ürünlere zam: öncesindeki kalemler eski fiyatla (İK-04)
HEDEF_SIPARIS = 1500

rnd = random.Random(TOHUM)
CIKTI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "V3__veri.sql")


def para(x):
    return Decimal(x).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


# ============================================================ 1. Adres hiyerarşisi (İK-20)
# Büyük üç şehirde restoran ve müşteri yoğun; öbür illerde yalnız birkaç müşteri adresi var
# (teslimat yapan restoran olmadığı için bu müşterilerin hiç siparişi olmaz: uç durum).
ILLER = {
    "İstanbul": ["Kadıköy", "Beşiktaş", "Üsküdar", "Şişli", "Ataşehir"],
    "Ankara": ["Çankaya", "Keçiören", "Yenimahalle"],
    "İzmir": ["Konak", "Karşıyaka", "Bornova"],
    "Trabzon": ["Ortahisar", "Akçaabat"],
    "Bursa": ["Nilüfer", "Osmangazi"],
    "Antalya": ["Muratpaşa", "Konyaaltı"],
    "Adana": ["Seyhan", "Çukurova"],
    "Konya": ["Selçuklu", "Meram"],
    "Eskişehir": ["Odunpazarı", "Tepebaşı"],
    "Samsun": ["Atakum", "İlkadım"],
    "Kayseri": ["Melikgazi", "Kocasinan"],
    "Gaziantep": ["Şahinbey", "Şehitkamil"],
    "Mersin": ["Yenişehir", "Mezitli"],
    "Denizli": ["Pamukkale", "Merkezefendi"],
    "Sakarya": ["Adapazarı", "Serdivan"],
    "Kocaeli": ["İzmit", "Gebze"],
    "Muğla": ["Bodrum", "Menteşe"],
    "Rize": ["Merkez", "Ardeşen"],
    "Erzurum": ["Yakutiye", "Palandöken"],
    "Edirne": ["Merkez", "Keşan"],
}
BUYUK = ("İstanbul", "Ankara", "İzmir")
MAHALLE_ADLARI = ["Cumhuriyet", "Atatürk", "Yenimahalle", "Bahçelievler", "Fatih", "Gazi", "Kültür",
                  "Barış", "Yıldız", "Çamlık", "Güzeltepe", "Esentepe", "Pınarbaşı", "Hürriyet"]

iller, ilceler, mahalleler = [], [], []          # (id, ad), (id, il_id, ad), (id, ilce_id, ad)
ilce_il = {}
mahalle_ilce = {}
for il_ad, ilce_adlari in ILLER.items():
    il_id = len(iller) + 1
    iller.append((il_id, il_ad))
    for ilce_ad in ilce_adlari:
        ilce_id = len(ilceler) + 1
        ilceler.append((ilce_id, il_id, ilce_ad))
        ilce_il[ilce_id] = il_id
        sayi = 4 if il_ad in BUYUK else 2
        for m_ad in rnd.sample(MAHALLE_ADLARI, sayi):
            mahalle_id = len(mahalleler) + 1
            mahalleler.append((mahalle_id, ilce_id, m_ad))
            mahalle_ilce[mahalle_id] = ilce_id

il_adi = {i: a for i, a in iller}
ilce_mahalleleri = {}
for m_id, ic_id, _ in mahalleler:
    ilce_mahalleleri.setdefault(ic_id, []).append(m_id)
buyuk_ilceler = [ic for ic, il, _ in ilceler if il_adi[il] in BUYUK]
il_ilceleri = {}
for ic, il, _ in ilceler:
    il_ilceleri.setdefault(il, []).append(ic)

# ============================================================ 2. Restoranlar, menüler, seçenekler
# Mutfak şablonları: (tekil ürünler [(ad, fiyat, gram)], seçenek grupları [(ad, en_az, en_cok, [(seçenek, ek)]), hangi ürünlere]).
SABLONLAR = {
    "Döner": dict(
        tekil=[("Tavuk Döner Dürüm", 140, 250), ("Et Döner Dürüm", 210, 250), ("İskender", 320, 400),
               ("Tavuk Pilav Üstü", 170, 350), ("Ayran", 30, 300), ("Patates Kızartması", 70, 200),
               ("Kola", 45, 330), ("Sütlaç", 80, 200)],
        gruplar=[("Sos", 0, 2, [("Acı sos", 5), ("Mayonez", 0), ("Ketçap", 0)], ["Tavuk Döner Dürüm", "Et Döner Dürüm"]),
                 ("Ayran boyu", 1, 1, [("Küçük", 0), ("Büyük", 15)], ["Ayran"])],
        menuler=[("Tavuk Dürüm Menü", 1, [("Tavuk Döner Dürüm", 1), ("Patates Kızartması", 1), ("Ayran", 1)])]),
    "Pide": dict(
        tekil=[("Kıymalı Pide", 190, 350), ("Kaşarlı Pide", 180, 320), ("Kuşbaşılı Pide", 240, 380),
               ("Lahmacun", 75, 150), ("Karışık Pide", 230, 400), ("Ayran", 30, 300),
               ("Şalgam", 35, 300), ("Künefe", 150, 220)],
        gruplar=[("Ekstra", 0, 3, [("Yumurta", 15), ("Kaşar", 25), ("Sucuk", 35), ("Tereyağı", 10)],
                  ["Kıymalı Pide", "Kaşarlı Pide", "Kuşbaşılı Pide", "Karışık Pide"]),
                 ("Acılık", 1, 1, [("Acısız", 0), ("Az acılı", 0), ("Acılı", 0)], ["Lahmacun"])],
        menuler=[("Lahmacun Menü", 1, [("Lahmacun", 2), ("Ayran", 1)])]),
    "Burger": dict(
        tekil=[("Klasik Burger", 230, 280), ("Cheeseburger", 260, 300), ("Tavuk Burger", 210, 260),
               ("Patates Kızartması", 75, 200), ("Soğan Halkası", 85, 180), ("Kola", 50, 330),
               ("Limonata", 60, 330), ("Brownie", 110, 120)],
        gruplar=[("Pişme derecesi", 1, 1, [("Orta", 0), ("İyi pişmiş", 0)], ["Klasik Burger", "Cheeseburger"]),
                 ("Ekstra", 0, 3, [("Cheddar", 25), ("Karamelize soğan", 20), ("Füme et", 45)],
                  ["Klasik Burger", "Cheeseburger", "Tavuk Burger"]),
                 ("Sos", 0, 2, [("Barbekü", 0), ("Ranch", 10), ("Acı sos", 5)], ["Patates Kızartması", "Soğan Halkası"])],
        menuler=[("Burger Menü", 1, [("Klasik Burger", 1), ("Patates Kızartması", 1), ("Kola", 1)]),
                 ("Tavuk Burger Menü", 1, [("Tavuk Burger", 1), ("Patates Kızartması", 1), ("Limonata", 1)])]),
    "Pizza": dict(
        tekil=[("Margherita", 220, 450), ("Karışık Pizza", 280, 520), ("Sucuklu Pizza", 260, 500),
               ("Sebzeli Pizza", 240, 480), ("Sarımsaklı Ekmek", 70, 150), ("Kola", 45, 330),
               ("Tiramisu", 130, 150)],
        gruplar=[("Hamur", 1, 1, [("İnce", 0), ("Klasik", 0), ("Kalın", 15)],
                  ["Margherita", "Karışık Pizza", "Sucuklu Pizza", "Sebzeli Pizza"]),
                 ("Ekstra", 0, 3, [("Mozzarella", 30), ("Mantar", 20), ("Zeytin", 15), ("Jalapeno", 15)],
                  ["Margherita", "Karışık Pizza", "Sucuklu Pizza", "Sebzeli Pizza"])],
        menuler=[("İkili Pizza Menü", 2, [("Karışık Pizza", 1), ("Margherita", 1), ("Kola", 2)])]),
    "Ev yemekleri": dict(
        tekil=[("Kuru Fasulye", 140, 350), ("Pilav", 60, 250), ("Mercimek Çorbası", 70, 300),
               ("Karnıyarık", 170, 350), ("Tavuk Sote", 180, 350), ("Cacık", 50, 200),
               ("Ayran", 25, 300), ("Fırın Sütlaç", 75, 200)],
        gruplar=[("Porsiyon", 1, 1, [("Yarım", 0), ("Tam", 40)], ["Kuru Fasulye", "Karnıyarık", "Tavuk Sote"])],
        menuler=[("Fasulye Pilav Menü", 1, [("Kuru Fasulye", 1), ("Pilav", 1), ("Cacık", 1)])]),
    "Köfte": dict(
        tekil=[("Izgara Köfte", 260, 250), ("Köfte Ekmek", 160, 220), ("Piyaz", 80, 250),
               ("Közlenmiş Biber", 40, 100), ("Ayran", 30, 300), ("Kola", 45, 330), ("İrmik Helvası", 90, 180)],
        gruplar=[("Garnitür", 0, 2, [("Pilav", 20), ("Patates", 20), ("Közlenmiş domates", 10)], ["Izgara Köfte"])],
        menuler=[("Köfte Menü", 1, [("Izgara Köfte", 1), ("Piyaz", 1), ("Ayran", 1)])]),
    "Tatlı": dict(
        tekil=[("Baklava", 180, 250), ("Fıstıklı Sarma", 210, 250), ("Kazandibi", 90, 200),
               ("Profiterol", 110, 200), ("Türk Kahvesi", 60, 80), ("Çay", 20, 100)],
        gruplar=[("Kahve şekeri", 1, 1, [("Sade", 0), ("Orta", 0), ("Şekerli", 0)], ["Türk Kahvesi"])],
        menuler=[("Tatlı Tabağı", 2, [("Baklava", 1), ("Kazandibi", 1), ("Çay", 2)])]),
    "Kahvaltı": dict(
        tekil=[("Serpme Kahvaltı", 450, 900), ("Menemen", 140, 300), ("Sucuklu Yumurta", 160, 250),
               ("Simit", 25, 120), ("Gözleme", 120, 250), ("Çay", 20, 100), ("Portakal Suyu", 80, 300)],
        gruplar=[("Gözleme içi", 1, 1, [("Peynirli", 0), ("Patatesli", 0), ("Kıymalı", 20)], ["Gözleme"])],
        menuler=[("Kahvaltı Tabağı", 1, [("Menemen", 1), ("Simit", 2), ("Çay", 2)])]),
}

# (ad, şablon, ilçe sırası büyük ilçeler listesinde, asgari, saat türü)
#   saat türü: g = gündüz 10–22, a = akşam 11–23, n = gece 18–02 (KG-06), k = kahvaltı 07–15, p = pazar kapalı
RESTORAN_TANIM = [
    ("Lezzet Döner", "Döner", 0, 100, "a"), ("Gece Pide", "Pide", 0, 150, "n"), ("Moda Burger", "Burger", 0, 200, "a"),
    ("Kadıköy Ev Sofrası", "Ev yemekleri", 0, 100, "p"), ("Boğaz Pizza", "Pizza", 1, 200, "a"),
    ("Beşiktaş Köftecisi", "Köfte", 1, 150, "g"), ("Sabah Kahvaltı Evi", "Kahvaltı", 1, 150, "k"),
    ("Üsküdar Tatlıcısı", "Tatlı", 2, 100, "g"), ("Çamlıca Döner", "Döner", 2, 0, "n"), ("Şişli Burger", "Burger", 3, 250, "a"),
    ("Ataşehir Pide Salonu", "Pide", 4, 150, "g"), ("Ataşehir Pizza", "Pizza", 4, 200, "n"),
    ("Kızılay Döner", "Döner", 5, 100, "a"), ("Çankaya Köfte", "Köfte", 5, 150, "p"), ("Tunalı Burger", "Burger", 5, 200, "n"),
    ("Keçiören Ev Yemekleri", "Ev yemekleri", 6, 100, "g"), ("Yenimahalle Pide", "Pide", 7, 100, "a"),
    ("Alsancak Pizza", "Pizza", 8, 200, "a"), ("Konak Tatlı Evi", "Tatlı", 8, 0, "g"), ("Karşıyaka Döner", "Döner", 9, 100, "n"),
    ("Bostanlı Kahvaltı", "Kahvaltı", 9, 150, "k"), ("Bornova Burger", "Burger", 10, 200, "a"),
    ("Bornova Ev Lokantası", "Ev yemekleri", 10, 100, "p"),
    # Uç durumlar:
    ("Kenar Mahalle Köftecisi", "Köfte", 10, 150, "g"),   # yalnız siparişi olmayan bir mahalleye teslimat yapar
    ("Yeni Açılan Lokanta", None, 0, 0, "g"),             # ürünü ve teslimat bölgesi henüz yok, siparişi yok
]

SAAT = {
    "g": {g: ("10:00:00", "22:00:00") for g in range(1, 8)},
    "a": {g: ("11:00:00", "23:00:00") for g in range(1, 8)},
    "n": {g: ("18:00:00", "02:00:00") for g in range(1, 8)},
    "k": {g: ("07:00:00", "15:00:00") for g in range(1, 8)},
    "p": {g: ("11:00:00", "21:00:00") for g in range(1, 7)},   # pazar (7) kaydı yok: kapalı
}

restoranlar, calisma, bolgeler = [], [], []
urunler, menu_icerik, gruplar, secenekler, urun_grup = [], [], [], [], []
restoran_urunleri = {}            # restoran_id -> [urun_id] (sipariş edilebilir)
urun = {}                         # urun_id -> dict
grup = {}                         # grup_id -> dict
urun_gruplari = {}                # urun_id -> [grup_id]
grup_secenekleri = {}             # grup_id -> [secenek_id]
secenek_fiyat = {}
restoran_saat = {}
restoran_bolge = {}               # restoran_id -> {mahalle_id: (ucret, sure)}
restoran_asgari = {}

# Kenar mahalle köftecisinin teslimat yaptığı mahalle: büyük şehirlerde ama hiç müşterinin oturmadığı mahalle.
KENAR_MAHALLE = ilce_mahalleleri[buyuk_ilceler[10]][3]


def urun_ekle(r_id, ad, fiyat, tur, gram=None, kisi=None, aciklama=None):
    u_id = len(urunler) + 1
    urunler.append((u_id, r_id, ad, aciklama, para(fiyat), tur, gram, kisi))
    urun[u_id] = dict(r=r_id, ad=ad, fiyat=para(fiyat), tur=tur, eski_fiyat=None)
    restoran_urunleri.setdefault(r_id, []).append(u_id)
    return u_id


def menu_fiyati(bilesenler, oran):
    """İK-01: menü fiyatı ≤ Σ(doğrudan bileşen fiyatı × miktar); iç menünün kendi satış fiyatı kullanılır (KG-07)."""
    toplam = sum(urun[b]["fiyat"] * m for b, m in bilesenler)
    fiyat = (toplam * Decimal(oran) / 5).to_integral_value(rounding="ROUND_FLOOR") * 5
    return min(para(fiyat), toplam)


ACIKLAMALAR = ["Günlük taze hazırlanır.", "Şefin önerisi.", "Bol porsiyon.", "Odun ateşinde.", None, None, None]

for r_ad, sablon_ad, ilce_sira, asgari, saat in RESTORAN_TANIM:
    r_id = len(restoranlar) + 1
    restoranlar.append((r_id, r_ad, f"0200 000 {r_id:02d} {rnd.randint(10, 99)}", para(asgari)))
    restoran_asgari[r_id] = para(asgari)
    restoran_saat[r_id] = SAAT[saat]
    for gun, (ac, ka) in SAAT[saat].items():
        calisma.append((r_id, gun, ac, ka))

    if sablon_ad is None:
        continue
    ilce_id = buyuk_ilceler[ilce_sira]

    # Teslimat bölgeleri: kendi ilçesinin mahalleleri ve aynı ildeki bir komşu ilçenin iki mahallesi.
    b = {}
    if r_ad == "Kenar Mahalle Köftecisi":
        b[KENAR_MAHALLE] = (para(10), 25)
    else:
        for m in ilce_mahalleleri[ilce_id]:
            if m == KENAR_MAHALLE:
                continue
            b[m] = (para(rnd.choice([0, 10, 15, 15, 20])), rnd.choice([20, 25, 30, 35]))
        komsular = [ic for ic in il_ilceleri[ilce_il[ilce_id]] if ic != ilce_id]
        komsu = rnd.choice(komsular)
        for m in [x for x in ilce_mahalleleri[komsu] if x != KENAR_MAHALLE][:2]:
            b[m] = (para(rnd.choice([20, 25, 30])), rnd.choice([40, 45, 50, 60]))
    restoran_bolge[r_id] = b
    for m, (ucret, sure) in sorted(b.items()):
        bolgeler.append((r_id, m, ucret, sure))

    s = SABLONLAR[sablon_ad]
    ad_id = {}
    for ad, fiyat, gram in s["tekil"]:
        f = Decimal(fiyat) * Decimal(rnd.choice(["0.9", "1.0", "1.0", "1.1"]))
        f = (f / 5).to_integral_value() * 5
        ad_id[ad] = urun_ekle(r_id, ad, f, "tekil", gram=gram, aciklama=rnd.choice(ACIKLAMALAR))

    for g_ad, en_az, en_cok, secs, hedefler in s["gruplar"]:
        g_id = len(gruplar) + 1
        gruplar.append((g_id, r_id, g_ad, en_az, en_cok))
        grup[g_id] = dict(r=r_id, en_az=en_az, en_cok=en_cok)
        for sec_ad, ek in secs:
            sec_id = len(secenekler) + 1
            secenekler.append((sec_id, g_id, sec_ad, para(ek)))
            grup_secenekleri.setdefault(g_id, []).append(sec_id)
            secenek_fiyat[sec_id] = para(ek)
        for h in hedefler:
            urun_grup.append((ad_id[h], g_id, r_id))
            urun_gruplari.setdefault(ad_id[h], []).append(g_id)

    for m_ad, kisi, bilesen in s["menuler"]:
        bl = [(ad_id[b_ad], m) for b_ad, m in bilesen]
        m_id = urun_ekle(r_id, m_ad, menu_fiyati(bl, rnd.choice(["0.85", "0.9"])), "menu", kisi=kisi)
        ad_id[m_ad] = m_id
        for b_id, m in bl:
            menu_icerik.append((m_id, b_id, r_id, m))

    # Uç durum: 4 düzeyli menü ağacı (İK-01, İK-07) ve fiyatı bileşen toplamına tam eşit menü (İK-01 sınırı).
    if r_ad == "Moda Burger":
        ikili = [(ad_id["Burger Menü"], 2), (ad_id["Soğan Halkası"], 1)]
        ikili_id = urun_ekle(r_id, "İkili Burger Menü", menu_fiyati(ikili, "0.9"), "menu", kisi=2)
        for b_id, m in ikili:
            menu_icerik.append((ikili_id, b_id, r_id, m))
        parti = [(ikili_id, 2), (ad_id["Tavuk Burger Menü"], 1), (ad_id["Brownie"], 4)]
        parti_id = urun_ekle(r_id, "Parti Paketi", menu_fiyati(parti, "0.85"), "menu", kisi=5,
                             aciklama="Parti Paketi → İkili Burger Menü → Burger Menü → Klasik Burger: 4 düzeyli ağaç.")
        for b_id, m in parti:
            menu_icerik.append((parti_id, b_id, r_id, m))
        esit = [(ad_id["Cheeseburger"], 1), (ad_id["Kola"], 1)]
        esit_id = urun_ekle(r_id, "Cheeseburger Kola İkilisi", sum(urun[b]["fiyat"] * m for b, m in esit), "menu", kisi=1,
                            aciklama="İndirimsiz: fiyat bileşen toplamına eşit.")
        for b_id, m in esit:
            menu_icerik.append((esit_id, b_id, r_id, m))
    # Uç durum: ücretsiz ikram ürünü (fiyat 0, İK-08 sınırı).
    if r_ad == "Üsküdar Tatlıcısı":
        urun_ekle(r_id, "İkram Lokum", 0, "tekil", gram=30, aciklama="Siparişe ücretsiz eklenir.")

# İK-04: zam. Seçilen ürünlerin bugünkü fiyatı ZAM_TARIHI'nde arttı; öncesindeki kalemler eski fiyatı taşır.
# Menü fiyatı İK-01'i bugünkü fiyatlarla sağlar (bileşen zamlandıkça menü toplamı artar, kural bozulmaz).
for u_id in rnd.sample([u for u in urun if urun[u]["tur"] == "tekil" and urun[u]["fiyat"] >= 100], 12):
    urun[u_id]["eski_fiyat"] = para((urun[u_id]["fiyat"] * Decimal("0.85") / 5).to_integral_value() * 5)

# ============================================================ 3. Müşteriler, telefonlar, adresler, kuryeler
ADLAR = ["Ayşe", "Fatma", "Zeynep", "Elif", "Merve", "Emine", "Hatice", "Esra", "Büşra", "Selin", "Deniz", "Ece",
         "Defne", "İrem", "Gizem", "Sena", "Melis", "Ceren", "Mehmet", "Mustafa", "Ahmet", "Ali", "Hüseyin", "Hasan",
         "İbrahim", "Emre", "Burak", "Can", "Mert", "Kerem", "Onur", "Oğuz", "Yusuf", "Eren", "Kaan", "Barış"]
SOYADLAR = ["Yılmaz", "Kaya", "Demir", "Şahin", "Çelik", "Yıldız", "Yıldırım", "Öztürk", "Aydın", "Özdemir",
            "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt", "Özkan", "Şimşek", "Polat", "Erdem"]
SOKAKLAR = ["Lale", "Gül", "Menekşe", "Papatya", "Zambak", "Nergis", "Sümbül", "Akasya", "Çınar", "Ihlamur",
            "Kestane", "Defne", "Mimoza", "Orkide", "Leylak", "Manolya"]

N_MUSTERI = 320
musteriler, telefonlar, adresler = [], [], []
musteri_adresleri = {}
yerel_ad = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")
for m_id in range(1, N_MUSTERI + 1):
    ad, soyad = rnd.choice(ADLAR), rnd.choice(SOYADLAR)
    eposta = f"{ad}.{soyad}.{m_id}@ornek.test".translate(yerel_ad).lower()
    if m_id % 37 == 0:
        eposta = eposta.upper()                    # e-posta büyük harfle kaydedilmiş (İK-14 harmanlaması)
    musteriler.append((m_id, eposta, ad, soyad))

    tel_sayisi = rnd.choices([0, 1, 2], weights=[15, 70, 15])[0]   # telefonu olmayan ve iki telefonlu müşteriler
    numaralar = set()
    while len(numaralar) < tel_sayisi:
        numaralar.add(f"0500 {rnd.randint(100, 999)} {rnd.randint(10, 99)} {rnd.randint(10, 99)}")
    telefonlar += [(m_id, n) for n in sorted(numaralar)]

    if m_id > N_MUSTERI - 15:
        continue                                   # uç durum: adresi (ve siparişi) olmayan müşteri
    if m_id > N_MUSTERI - 35:
        ilce_secimi = rnd.choice([ic for ic, il, _ in ilceler if il_adi[il] not in BUYUK])   # teslimat yok
    else:
        ilce_secimi = rnd.choice(buyuk_ilceler)
    adres_sayisi = rnd.choices([1, 2, 3], weights=[65, 28, 7])[0]
    varsayilan_var = rnd.random() < 0.85           # bazı müşterilerin varsayılan adresi yok (İK-24'te "en çok bir")
    for k in range(adres_sayisi):
        if k == 0:
            mahalle_secimi = rnd.choice([m for m in ilce_mahalleleri[ilce_secimi] if m != KENAR_MAHALLE])
        else:
            mahalle_secimi = rnd.choice([m for m, ic, _ in mahalleler
                                         if ilce_il[ic] == ilce_il[ilce_secimi] and m != KENAR_MAHALLE])
        a_id = len(adresler) + 1
        baslik = ["Ev", "İş", "Yazlık"][k]
        acik = f"{rnd.choice(SOKAKLAR)} Sk. No:{rnd.randint(1, 120)} D:{rnd.randint(1, 20)}"
        adresler.append((a_id, m_id, mahalle_secimi, baslik, acik, 1 if (k == 0 and varsayilan_var) else 0))
        musteri_adresleri.setdefault(m_id, []).append(a_id)

adres_mahalle = {a[0]: a[2] for a in adresler}
adres_varsayilan = {a[0]: a[5] for a in adresler}

kuryeler = [(k, f"{rnd.choice(ADLAR)} {rnd.choice(SOYADLAR)}", f"0500 9{k:02d} {rnd.randint(10, 99)} {rnd.randint(10, 99)}")
            for k in range(1, 31)]

# ============================================================ 4. Siparişler
def acik_mi(r_id, an):
    """İK-03 / KG-06: an, restoranın çalışma saatleri içinde mi? Gece yarısını geçen aralık önceki güne aittir."""
    saatler = restoran_saat[r_id]
    t = an.time()
    gun = an.isoweekday()
    if gun in saatler:
        ac, ka = (dt.time.fromisoformat(x) for x in saatler[gun])
        if ka > ac and ac <= t < ka:
            return True
        if ka < ac and t >= ac:
            return True
    dun = (an - dt.timedelta(days=1)).isoweekday()
    if dun in saatler:
        ac, ka = (dt.time.fromisoformat(x) for x in saatler[dun])
        if ka < ac and t < ka:
            return True
    return False


SAAT_AGIRLIK = {h: w for h, w in zip(range(24), [3, 2, 1, 1, 1, 1, 1, 2, 4, 5, 5, 7, 12, 13, 9, 6, 6, 8, 12, 15, 14, 10, 7, 5])}


def siparis_ani(r_id, gun):
    """O gün restoran açıkken, saatlik yoğunluğa göre ağırlıklı bir an seçer; yoksa None."""
    adaylar = []
    for h in range(24):
        for dk in (0, 10, 20, 30, 40, 50):
            an = dt.datetime.combine(gun, dt.time(h, dk)) + dt.timedelta(minutes=rnd.randint(0, 9), seconds=rnd.randint(0, 59))
            if acik_mi(r_id, an) and an < SIMDI - dt.timedelta(minutes=5):
                adaylar.append(an)
    if not adaylar:
        return None
    return rnd.choices(adaylar, weights=[SAAT_AGIRLIK[a.hour] for a in adaylar])[0]


siparisler, kalemler, kalem_sec, gecmis, degerlendirmeler = [], [], [], [], []
YORUMLAR = ["Sıcak geldi, teşekkürler.", "Porsiyon doyurucuydu.", "Biraz geç geldi ama lezzetliydi.",
            "Kurye çok kibardı.", "Paketleme özenliydi.", "Soğuk geldi.", "Eksik ürün vardı.",
            "Her zamanki gibi güzel.", "Fiyatına göre iyi.", "Tavsiye ederim."]

# Müşteri sadakati: bazı müşteriler çok sık sipariş verir (müşteri tutma oranı raporu için).
siparis_veren = [m for m in musteri_adresleri
                 if any(r for r, b in restoran_bolge.items() if adres_mahalle[musteri_adresleri[m][0]] in b)]
sadakat = {m: rnd.choice([1, 1, 1, 2, 3, 6, 12]) for m in siparis_veren}
for m in rnd.sample(siparis_veren, 18):
    sadakat[m] = 0                                 # uç durum: adresi olduğu hâlde hiç sipariş vermeyen müşteri
populerlik = {r: rnd.choice([1, 2, 3, 5]) for r in restoran_bolge}


def kalemleri_uret(r_id, an):
    """Kalemleri ve seçeneklerini üretir; ara toplam asgari sepetin altına düşmez (İK-03, KG-09)."""
    secim = []
    ara = Decimal(0)
    kullanilan = set()
    hedef_kalem = rnd.choices([1, 2, 3, 4, 5], weights=[25, 35, 22, 12, 6])[0]
    while len(secim) < hedef_kalem or ara < restoran_asgari[r_id]:
        adaylar = [u for u in restoran_urunleri[r_id] if u not in kullanilan]
        if not adaylar:
            break
        u_id = rnd.choice(adaylar)
        kullanilan.add(u_id)
        bilgi = urun[u_id]
        fiyat = bilgi["eski_fiyat"] if (bilgi["eski_fiyat"] is not None and an < ZAM_TARIHI) else bilgi["fiyat"]
        miktar = rnd.choices([1, 2, 3], weights=[75, 20, 5])[0]
        secilen = []
        for g_id in urun_gruplari.get(u_id, []):
            g = grup[g_id]
            adet = rnd.randint(g["en_az"], min(g["en_cok"], len(grup_secenekleri[g_id])))   # İK-02
            secilen += rnd.sample(grup_secenekleri[g_id], adet)                          # İK-11: ürüne bağlı grup
        secim.append((u_id, miktar, fiyat, secilen))
        ara += miktar * (fiyat + sum(secenek_fiyat[s] for s in secilen))
    if ara < restoran_asgari[r_id]:
        return None
    return secim, ara


def siparis_ekle(m_id, a_id, r_id, an, son_durum=None, sabit_sureler=None):
    secim = kalemleri_uret(r_id, an)
    if secim is None:
        return None
    secim, ara = secim
    s_id = len(siparisler) + 1
    ucret = restoran_bolge[r_id][adres_mahalle[a_id]][0]                              # İK-23
    sureler = sabit_sureler or (rnd.randint(1, 8), rnd.randint(10, 30), rnd.randint(10, 35))
    t_alindi = an
    t_hazir = t_alindi + dt.timedelta(minutes=sureler[0], seconds=rnd.randint(0, 59))
    t_yolda = t_hazir + dt.timedelta(minutes=sureler[1], seconds=rnd.randint(0, 59))
    t_teslim = t_yolda + dt.timedelta(minutes=sureler[2], seconds=rnd.randint(0, 59))
    if son_durum is None:
        # Durum zamanlara göre belirlenir: hiçbir geçmiş kaydı verinin "şimdi"sinden sonra olamaz.
        sinir_an = SIMDI - dt.timedelta(minutes=1)
        if t_teslim <= sinir_an:
            son_durum = rnd.choices(["teslim_edildi", "iptal"], weights=[92, 8])[0]
        else:
            son_durum = [d for d, t in (("alindi", t_alindi), ("hazirlaniyor", t_hazir), ("yolda", t_yolda))
                         if t <= sinir_an][-1]

    yol = ["alindi"]
    if son_durum == "iptal":
        # İptal her ara durumdan olabilir (KG-14); iptal anı bir sonraki adımın zamanıdır.
        asama = rnd.choices(["alindi", "hazirlaniyor", "yolda"], weights=[50, 35, 15])[0]
        yol = {"alindi": ["alindi"], "hazirlaniyor": ["alindi", "hazirlaniyor"],
               "yolda": ["alindi", "hazirlaniyor", "yolda"]}[asama] + ["iptal"]
    else:
        sira = ["alindi", "hazirlaniyor", "yolda", "teslim_edildi"]
        yol = sira[:sira.index(son_durum) + 1]
    zamanlar = {"alindi": t_alindi, "hazirlaniyor": t_hazir, "yolda": t_yolda, "teslim_edildi": t_teslim}
    if son_durum == "iptal":
        onceki = yol[-2]
        sonraki = {"alindi": t_hazir, "hazirlaniyor": t_yolda, "yolda": t_teslim}[onceki]
        zamanlar["iptal"] = sonraki
    kurye = rnd.randint(1, len(kuryeler)) if "yolda" in yol else None             # İK-13
    teslim = t_teslim if son_durum == "teslim_edildi" else None                     # İK-12, İK-22
    toplam = ara + ucret                                                            # İK-16

    siparisler.append((s_id, m_id, a_id, r_id, kurye, son_durum, an, teslim, ucret, toplam))
    for d in yol:
        gecmis.append((s_id, d, zamanlar[d]))                                       # İK-19
    for k_no, (u_id, miktar, fiyat, secilen) in enumerate(secim, start=1):
        kalemler.append((s_id, k_no, r_id, u_id, miktar, fiyat))
        for sec in secilen:
            kalem_sec.append((s_id, k_no, sec, secenek_fiyat[sec]))
    if son_durum == "teslim_edildi" and rnd.random() < 0.4:                         # İK-05
        alt = teslim + dt.timedelta(minutes=10)
        sinir = min(teslim + dt.timedelta(days=7) - dt.timedelta(seconds=1), SIMDI)
        if sinir > alt:
            zaman = alt + (sinir - alt) * rnd.random() ** 3
            puan = rnd.choices([1, 2, 3, 4, 5], weights=[4, 5, 12, 30, 49])[0]
            yorum = rnd.choice(YORUMLAR) if rnd.random() < 0.55 else None
            degerlendirmeler.append((s_id, puan, yorum, zaman.replace(microsecond=0)))
    return s_id


def restoran_adaylari(a_id):
    return [r for r, b in restoran_bolge.items() if adres_mahalle[a_id] in b]


# 4a. Uç durumlar (ilk sipariş numaraları), sonra rastgele siparişler.
def ilk_adres(r_ad):
    r_id = next(r for r, ad, _, _ in restoranlar if ad == r_ad)
    for m in siparis_veren:
        if sadakat[m] == 0:
            continue
        for a in musteri_adresleri[m]:
            if adres_mahalle[a] in restoran_bolge[r_id]:
                return m, a, r_id
    raise RuntimeError(r_ad)


m, a, r = ilk_adres("Gece Pide")
# Yılbaşı gecesi: 31.12.2025 23:50'de verilip 01.01.2026'da teslim edilen sipariş (yıl sınırı).
siparis_ekle(m, a, r, dt.datetime(2025, 12, 31, 23, 50, 0), "teslim_edildi", (3, 12, 15))
# Gece yarısını geçen çalışma saatinde (18:00–02:00) gece yarısı tam 00:00:00'da ve kapanıştan hemen önce (KG-06).
siparis_ekle(m, a, r, dt.datetime(2026, 3, 16, 0, 0, 0), "teslim_edildi")
siparis_ekle(m, a, r, dt.datetime(2026, 3, 17, 1, 59, 0), "teslim_edildi")
# Açılış saatinde tam 18:00:00'da verilen sipariş.
siparis_ekle(m, a, r, dt.datetime(2026, 4, 2, 18, 0, 0), "teslim_edildi")
# Teslimden 7 gün geçmemiş, sınırdaki değerlendirme: teslim + 6 gün 23:59:59 (İK-05).
s = siparis_ekle(m, a, r, dt.datetime(2026, 5, 4, 20, 0, 0), "teslim_edildi", (2, 10, 15))
degerlendirmeler[:] = [d for d in degerlendirmeler if d[0] != s]
teslim_s = next(x[7] for x in siparisler if x[0] == s)
degerlendirmeler.append((s, 5, "Değerlendirme süresinin son saniyesi.", teslim_s + dt.timedelta(days=7) - dt.timedelta(seconds=1)))
# Zam gününden hemen önce ve hemen sonra verilen siparişler (İK-04: eski ve yeni fiyat).
m2, a2, r2 = ilk_adres("Lezzet Döner")
siparis_ekle(m2, a2, r2, dt.datetime(2026, 9, 30, 21, 30, 0), "teslim_edildi")
siparis_ekle(m2, a2, r2, dt.datetime(2026, 10, 1, 11, 0, 0), "teslim_edildi")
# Şu an yolda olan sipariş (kurye atanmış, henüz teslim edilmemiş).
siparis_ekle(m2, a2, r2, SIMDI - dt.timedelta(minutes=45), "yolda", (3, 12, 20))
# Her ara durumdan iptal edilen siparişler (İK-19).
for _ in range(3):
    siparis_ekle(m2, a2, r2, dt.datetime(2026, 11, 20, 13, 0, 0) + dt.timedelta(days=_), "iptal")

# 4b. Rastgele siparişler: zamanla artan sipariş sayısı (platform büyüyor).
gunler = [(BASLANGIC + dt.timedelta(days=i)) for i in range((SIMDI.date() - BASLANGIC).days + 1)]
gun_agirlik = [1 + 2 * i / len(gunler) for i in range(len(gunler))]
musteri_agirlik = [sadakat[m] for m in siparis_veren]
deneme = 0
while len(siparisler) < HEDEF_SIPARIS and deneme < HEDEF_SIPARIS * 20:
    deneme += 1
    m = rnd.choices(siparis_veren, weights=musteri_agirlik)[0]
    adresler_m = musteri_adresleri[m]
    a = adresler_m[0] if (adres_varsayilan[adresler_m[0]] and rnd.random() < 0.8) else rnd.choice(adresler_m)
    adaylar = restoran_adaylari(a)
    if not adaylar:
        continue
    r = rnd.choices(adaylar, weights=[populerlik[x] for x in adaylar])[0]
    gun = rnd.choices(gunler, weights=gun_agirlik)[0]
    an = siparis_ani(r, gun)
    if an is None:
        continue
    siparis_ekle(m, a, r, an)

# 4c. Şu an süren siparişler: son saatte verilmiş, alındı / hazırlanıyor / yolda durumunda.
for dakika in (3, 8, 12, 20, 28, 33, 45, 52, 60):
    for _ in range(30):
        m = rnd.choices(siparis_veren, weights=musteri_agirlik)[0]
        a = musteri_adresleri[m][0]
        an = SIMDI - dt.timedelta(minutes=dakika, seconds=rnd.randint(0, 59))
        adaylar = [x for x in restoran_adaylari(a) if acik_mi(x, an)]
        if adaylar:
            siparis_ekle(m, a, rnd.choice(adaylar), an)
            break

# ============================================================ 5. Denetim (üretimin kendi içinde)
assert len(siparisler) >= 1000 and len(kalemler) >= 1000
for s_id, m_id, a_id, r_id, kurye, durum, an, teslim, ucret, toplam in siparisler:
    assert acik_mi(r_id, an), s_id                                                  # İK-03
    assert adres_mahalle[a_id] in restoran_bolge[r_id], s_id                         # İK-03
    assert a_id in musteri_adresleri[m_id], s_id                                     # İK-17
    assert an < SIMDI and (teslim is None or teslim > an), s_id                      # İK-12
    assert (durum == "teslim_edildi") == (teslim is not None), s_id                 # İK-22
    assert durum not in ("yolda", "teslim_edildi") or kurye is not None, s_id       # İK-13
assert all(z <= SIMDI for _, _, z in gecmis) and all(d[3] <= SIMDI for d in degerlendirmeler)
for u_id, b in urun.items():
    if b["tur"] == "menu":
        bil = [(x[1], x[3]) for x in menu_icerik if x[0] == u_id]
        assert bil and b["fiyat"] <= sum(urun[x]["fiyat"] * k for x, k in bil), u_id   # İK-01
for g_id, g in grup.items():
    assert 1 <= g["en_cok"] <= len(grup_secenekleri[g_id])                          # İK-09


# Sipariş numaraları, gerçek sistemdeki gibi sipariş zamanıyla artsın: zamana göre sırala ve yeniden numarala.
yeni_no = {eski[0]: i for i, eski in enumerate(sorted(siparisler, key=lambda x: (x[6], x[0])), start=1)}
siparisler = sorted(((yeni_no[x[0]],) + x[1:] for x in siparisler), key=lambda x: x[0])
kalemler = sorted((yeni_no[x[0]],) + x[1:] for x in kalemler)
kalem_sec = sorted((yeni_no[x[0]],) + x[1:] for x in kalem_sec)
gecmis = sorted(((yeni_no[x[0]],) + x[1:] for x in gecmis), key=lambda x: (x[0], x[2]))
degerlendirmeler = [(yeni_no[x[0]],) + x[1:] for x in degerlendirmeler]

# ============================================================ 6. SQL dosyası
def deger(v):
    if v is None:
        return "NULL"
    if isinstance(v, (int, Decimal)):
        return str(v)
    if isinstance(v, dt.datetime):
        return f"'{v:%Y-%m-%d %H:%M:%S}'"
    return "'" + str(v).replace("\\", "\\\\").replace("'", "''") + "'"


def insert(tablo, sutunlar, satirlar, parca=200):
    out = [f"-- {tablo}: {len(satirlar)} satır"]
    for i in range(0, len(satirlar), parca):
        out.append(f"INSERT INTO {tablo} ({', '.join(sutunlar)}) VALUES")
        out.append(",\n".join("  (" + ", ".join(deger(v) for v in s) + ")" for s in satirlar[i:i + parca]) + ";")
    return "\n".join(out) + "\n"


bolumler = [
    insert("il", ["il_id", "ad"], iller),
    insert("ilce", ["ilce_id", "il_id", "ad"], ilceler),
    insert("mahalle", ["mahalle_id", "ilce_id", "ad"], mahalleler),
    insert("restoran", ["restoran_id", "ad", "telefon", "asgari_sepet_tutari"], restoranlar),
    insert("calisma_saati", ["restoran_id", "gun", "acilis", "kapanis"], calisma),
    insert("teslimat_bolgesi", ["restoran_id", "mahalle_id", "teslimat_ucreti", "tahmini_sure_dk"], bolgeler),
    insert("urun", ["urun_id", "restoran_id", "ad", "aciklama", "fiyat", "tur", "porsiyon_gram", "kisi_sayisi"], urunler),
    insert("menu_icerik", ["menu_id", "bilesen_id", "restoran_id", "miktar"], menu_icerik),
    insert("secenek_grubu", ["grup_id", "restoran_id", "ad", "en_az", "en_cok"], gruplar),
    insert("secenek", ["secenek_id", "grup_id", "ad", "ek_fiyat"], secenekler),
    insert("urun_secenek_grubu", ["urun_id", "grup_id", "restoran_id"], urun_grup),
    insert("musteri", ["musteri_id", "eposta", "ad", "soyad"], musteriler),
    insert("musteri_telefon", ["musteri_id", "telefon"], telefonlar),
    insert("adres", ["adres_id", "musteri_id", "mahalle_id", "baslik", "acik_adres", "varsayilan"], adresler),
    insert("kurye", ["kurye_id", "ad", "telefon"], kuryeler),
    insert("siparis", ["siparis_id", "musteri_id", "adres_id", "restoran_id", "kurye_id", "durum", "siparis_zamani",
                       "teslim_zamani", "teslimat_ucreti", "toplam_tutar"], siparisler),
    insert("siparis_kalemi", ["siparis_id", "kalem_no", "restoran_id", "urun_id", "miktar", "birim_fiyat"], kalemler),
    insert("kalem_secenek", ["siparis_id", "kalem_no", "secenek_id", "ek_fiyat_anlik"], kalem_sec),
    insert("siparis_durum_gecmisi", ["siparis_id", "durum", "zaman"], gecmis),
    insert("degerlendirme", ["degerlendirme_id", "siparis_id", "puan", "yorum", "zaman"],
           [(i + 1,) + d for i, d in enumerate(sorted(degerlendirmeler))]),
]

baslik = f"""-- V3__veri.sql: örnek veri (Ç6). BU DOSYA ELLE DÜZENLENMEZ.
-- Üreten: sql/uretim/v3_uret.py (tohum {TOHUM}); yeniden üretmek için depo kökünden: python sql/uretim/v3_uret.py
-- MariaDB 12.3 LTS. kur.sql tarafından V2'den sonra çağrılır.
--
-- Bütün veri sentetiktir: kişi adları listelerden rastgele eşlenmiştir, telefonlar atanmamış 0500 / 0200
-- önekleriyle, e-postalar ayrılmış .test alan adıyla üretilmiştir, sokak adları uydurmadır.
-- Verinin "şimdi"si {SIMDI:%d.%m.%Y %H:%M} (+03:00); siparişler {BASLANGIC:%d.%m.%Y} ile bu an arasındadır.
--
-- Satır sayıları: {len(iller)} il, {len(ilceler)} ilçe, {len(mahalleler)} mahalle, {len(restoranlar)} restoran, {len(urunler)} ürün,
--   {len(musteriler)} müşteri, {len(adresler)} adres, {len(kuryeler)} kurye, {len(siparisler)} sipariş, {len(kalemler)} sipariş kalemi,
--   {len(kalem_sec)} kalem seçeneği, {len(gecmis)} durum geçmişi kaydı, {len(degerlendirmeler)} değerlendirme.
--
-- Uç durumlar:
--   * NULL: ürün açıklaması, değerlendirme yorumu, kuryesi atanmamış ve teslim zamanı boş siparişler
--   * Hiç siparişi olmayan müşteri (adresi olan ve olmayan) ve restoran ("Yeni Açılan Lokanta": ürünü ve bölgesi yok;
--     "Kenar Mahalle Köftecisi": yalnız müşterisi olmayan bir mahalleye teslimat yapar)
--   * Telefonu olmayan ve iki telefonlu müşteri; varsayılan adresi olmayan müşteri; büyük harfle kaydedilmiş e-posta
--   * Sınırdaki zamanlar: yılbaşı gecesi verilip ertesi yıl teslim edilen sipariş; 18:00–02:00 açık restoranda
--     00:00:00, 01:59 ve açılış anı 18:00:00'da verilen siparişler (KG-06); teslimden 6 gün 23:59:59 sonra yapılan
--     değerlendirme (İK-05); zam gününden hemen önce ve sonra verilen siparişler (İK-04)
--   * 4 düzeyli menü ağacı: Parti Paketi → İkili Burger Menü → Burger Menü → Klasik Burger (Moda Burger);
--     fiyatı bileşen toplamına tam eşit menü (İK-01 sınırı); fiyatı 0 olan ikram ürünü (İK-08 sınırı)
--   * Pazar günü kapalı restoranlar (o gün için çalışma saati kaydı yok), asgari sepeti 0 olan restoranlar,
--     ücretsiz teslimat bölgeleri, her ara durumdan iptal edilmiş siparişler
--
-- K3 kurallarıyla da tutarlıdır (V5 bu veriden sonra kurulur): menü fiyatı (İK-01), seçim sayıları (İK-02),
-- çalışma saati, bölge ve asgari sepet (İK-03), zamdan önceki kalemlerde eski fiyat (İK-04), değerlendirme koşulları
-- (İK-05), seçeneklerin ürüne bağlı gruptan olması (İK-11), saklanan toplam tutar (İK-16), durum geçmişi (İK-19),
-- teslimat ücreti (İK-23). Denetim: tests/veri_denetimi.sql
-- siparis_durumu ve durum_gecisi satırları V2'dedir; bu dosya onlara satır eklemez (KG-23).

SET NAMES utf8mb4;
SET time_zone = '+03:00';                                     -- zamanlar yerel saattir (KG-18)

START TRANSACTION;

"""
with open(CIKTI, "w", encoding="utf-8", newline="\n") as f:
    f.write(baslik)
    f.write("\n".join(bolumler))
    f.write("\nCOMMIT;\n")

print(f"{os.path.normpath(CIKTI)} yazıldı: {len(siparisler)} sipariş, {len(kalemler)} kalem, "
      f"{len(kalem_sec)} kalem seçeneği, {len(gecmis)} durum geçmişi, {len(degerlendirmeler)} değerlendirme")
