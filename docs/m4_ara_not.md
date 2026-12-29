# M4 Uygulama katmanı: K3 ara notu

**Tarih:** 29.12.2026 · **Sorumlu:** senacakmak6161 · **Kod:** `modul/uygulama/` · **Son teslim:** 5 Ocak 2027

## Ne yapıldı

Python ile yazılmış bir komut satırı uygulaması. MariaDB'nin resmî Python sürücüsünü (`mariadb`) ve bir bağlantı havuzu (`ConnectionPool`, 4 bağlantı) kullanıyor. Bağlantı bilgileri ortam değişkenlerinden okunuyor. Parola koda ve depoya yazılmıyor, program açılırken soruluyor.

| Dosya | Görevi |
|---|---|
| `vt.py` | Bağlantı havuzu; `islem()` (tek transaction: hata olursa ROLLBACK) ve `sorgu()` (salt okunur) |
| `islemler.py` | 7 kullanım durumu; bütün SQL burada ve hepsi parametreli (`?`) |
| `hatalar.py` | MariaDB hata numarasını Türkçe iletiye çeviriyor |
| `yemek.py` | Menü ve kullanıcıyla konuşma |

## Kullanım durumları

| # | Kullanım durumu | Veri değiştirir mi? | Kural ve yöntem |
|---|---|---|---|
| 1 | Mahallemdeki restoranlar (şu an açık mı?) | Hayır | Açık/kapalı, gece yarısını geçen saatlerle (KG-06) |
| 2 | Restoranın menüsü (seçenek grupları ve menü içerikleri) | Hayır | |
| 3 | **Sipariş ver** | **Evet** | Tek transaction; son adımda `CALL sp_siparis_onayla` (KG-31) |
| 4 | Sipariş geçmişim (restoranın telefonuyla) | Hayır | KG-28 |
| 5 | **Sipariş durumunu ilerlet** | **Evet** | Durum makinesi tetikleyicileri (İK-19, V3) |
| 6 | **Değerlendirme yap** | **Evet** | Sahiplik uygulamada, öbür koşullar veritabanında (KG-26) |
| 7 | **Restorana ürün ya da menü ekle** | **Evet** | Menü `sp_menu_ekle` ile bileşenleriyle birlikte (İK-01, KG-36) |

## Transaction ve hatalar

**Sipariş verme** tek bir transaction'dır. Sipariş satırı, kalemler ve seçimler eklenir; son adımda onay yordamı saat, asgari sepet, zorunlu seçim ve en az bir kalem kurallarını denetler. Herhangi bir adım reddederse bütün sipariş geri alınır.

Havuzdan alınan bağlantının oturum ayarları her seferinde yeniden yapılır: `autocommit = 0` ve `time_zone = '+03:00'` (KG-27). Bu, denerken bulduğumuz bir hatanın düzeltmesi.

Hatalar numarasına göre Türkçe iletiye çevriliyor:
- **4025, 1062, 1452, 1451:** iletiyi kısıtın adı belirliyor (ör. `fk_siparis_kalemi_urun` → "Siparişe yalnız aynı restoranın ürünleri eklenebilir")
- **1048:** boş bırakılan alan
- **450NN:** tetikleyicinin Türkçe iletisine kural numarası ekleniyor (ör. "… (İK-02)")

## Denendi (V1–V5, V3 verisiyle, 29.12.2026)

- Zorunlu seçim eksik (İK-02), başka restoranın ürünü (İK-10) ve ürüne bağlı olmayan seçenek (İK-11) ile verilen siparişlerin hepsi reddedildi; üçünde de sipariş, kalem ve ürün sayıları değişmedi.
- Geçerli siparişte toplam tutarı tetikleyici doğru hesapladı: 15 + 2 × (205 + 25) + 2 × 45 = 565.
- Durum geçmişi alındı → hazırlanıyor → yolda → teslim edildi olarak kendiliğinden yazıldı. Kuryesiz yola çıkma (İK-13) ve geri dönüş (İK-19) reddedildi.
- Teslimden önce değerlendirme, ikinci değerlendirme ve başkasının siparişini değerlendirme reddedildi.
- Bileşen toplamından pahalı menü (İK-01) reddedildi ve geride hiçbir satır kalmadı.

## 5 Ocak'a kadar kalanlar

- Sunum demosunun son hâli. Senaryo V3 verisiyle: müşteri `irem.arslan.79@ornek.test`, adres 125, restoran 3 (Moda Burger).
- Sipariş iptali kullanım durumunun eklenip eklenmeyeceğinin kararı (durum makinesi buna zaten izin veriyor).
- `modul/uygulama/README.md`'de kullanım örneklerinin V3 verisine göre güncellenmesi.
