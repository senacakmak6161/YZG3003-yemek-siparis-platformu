# M4 — Uygulama katmanı

Yemek sipariş platformunun komut satırı uygulaması. Python ile yazıldı ve MariaDB'nin resmî Python sürücüsünü (`mariadb`, MariaDB Connector/Python) kullanıyor.

## Kurulum

Python 3.9 ya da üstü gerekir. Depo kök dizininden:

```bash
pip install -r modul/uygulama/requirements.txt
```

Veritabanı önce `kur.sql` ile kurulmuş olmalıdır (ana README'deki "Kurulum" bölümü). Uygulama V5'teki yordamları kullandığı için V1–V5'in hepsi gerekir (KG-36).

## Çalıştırma

```bash
python modul/uygulama/yemek.py
```

Bağlantı bilgileri ortam değişkenlerinden okunur. Parola depoya yazılmaz; `VT_PAROLA` tanımlı değilse program açılırken sorar.

| Değişken | Varsayılan |
|---|---|
| `VT_HOST` | `localhost` |
| `VT_PORT` | `3306` |
| `VT_KULLANICI` | `root` |
| `VT_ADI` | `yemek_siparis` |
| `VT_PAROLA` | (sorulur) |

## Kullanım durumları

| # | Kullanım durumu | Veriyi değiştirir mi? | Gösterdiği kurallar |
|---|---|---|---|
| 1 | Mahallemdeki restoranları listele (şu an açık mı?) | Hayır | İK-03, gece yarısını geçen saat (KG-06) |
| 2 | Restoranın menüsünü göster (menü içerikleri, seçenek grupları) | Hayır | İK-01, İK-21 |
| 3 | **Sipariş ver**: sipariş, kalemler ve seçenekler **tek transaction**'da, son adımda `sp_siparis_onayla` | Evet | İK-02, İK-03, İK-04, İK-08, İK-10, İK-11, İK-16, İK-17, İK-23, İK-26 |
| 4 | Sipariş geçmişim (restoranın telefonuyla) | Hayır | KG-28 |
| 5 | Sipariş durumunu ilerlet (restoran / kurye) | Evet | İK-12, İK-13, İK-19, İK-22 |
| 6 | Siparişimi değerlendir | Evet | İK-05, İK-15 |
| 7 | Restorana ürün ekle; menü bileşenleriyle birlikte `sp_menu_ekle` ile | Evet | İK-01, İK-06, İK-08, İK-25 |

## Tasarım

| Dosya | Görevi |
|---|---|
| `vt.py` | Bağlantı havuzu (`mariadb.ConnectionPool`), `islem()` ile tek transaction: hata olursa `ROLLBACK` |
| `islemler.py` | Kullanım durumları; bütün sorgular parametreli (`?`) |
| `hatalar.py` | Hata numarası ve kısıt adına göre Türkçe iletiler |
| `yemek.py` | Komut satırı menüsü |

- **Parametreli sorgular:** Kullanıcının girdiği hiçbir değer SQL metnine eklenmez; hepsi `?` ile ayrı gönderilir. Bu, SQL enjeksiyonunu önler.
- **Tek transaction:** "Sipariş ver" bir sipariş satırı, birden çok kalem ve seçenek ekler. Herhangi bir adım reddedilirse (ör. bir kalemin miktarı 0) `islem()` bütün işlemi geri alır; veritabanında yarım sipariş kalmaz.
- **Fiyatlar kullanıcıdan alınmaz:** Birim fiyat, seçenek ek fiyatı ve teslimat ücreti sipariş anında veritabanından kopyalanır (İK-04, İK-23).
- **Kurallar veritabanında:** Uygulama kuralları kendisi denetlemez; veritabanının reddini anlaşılır bir iletiye çevirir. İstisnalar ve gerekçe: karar günlüğü KG-26.
- **Havuz ve oturum ayarları:** Havuz, geri bırakılan bağlantıyı sıfırlar; bu yüzden `autocommit` ve `time_zone` bağlantı her alındığında yeniden ayarlanır (KG-27).

## Hata iletisi örnekleri

| Kullanıcının yaptığı | Veritabanının cevabı | Kullanıcının gördüğü |
|---|---|---|
| Kalem miktarını 0 girmek | 4025 `ck_siparis_kalemi_miktar` | Sipariş kalemindeki miktar en az 1 olmalı (İK-08). |
| Başka müşterinin adresine sipariş | 1452 `fk_siparis_adres` | Sipariş yalnız müşterinin kendi adreslerinden birine verilebilir (İK-17). |
| Aynı siparişi ikinci kez değerlendirmek | 1062 `uq_degerlendirme_siparis` | Bu sipariş zaten değerlendirilmiş (İK-05). |
| Kuryesiz siparişi yola çıkarmak | 4025 `ck_siparis_kurye` | Yola çıkan ya da teslim edilen siparişin bir kuryesi olmalı (İK-13). |
| Ürün türünü boş bırakmak | 1048 `tur` | 'ürün türü' boş bırakılamaz. |
| V5 tetikleyicisinin reddi (K3) | 450NN | Tetikleyicinin Türkçe iletisi ve kural numarası |
