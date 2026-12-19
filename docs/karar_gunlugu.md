# Karar Günlüğü

Her kayıt, kararın verildiği gün yazılır ve sonradan düzenlenmez. Bir kararı değiştirmek için yeni bir kayıt eklenir.

## KG-01 · 2026-12-18 · ER/EER gösterimi
- Seçenekler: Chen + (min,max), Crow's Foot
- Seçilen: Chen + (min,max)
- Gerekçe: Derste kullanılan gösterim bu. (min,max) çifti her varlığın ilişkiye kaç kez katıldığını doğrudan okutuyor; savunmada da bu gösterimle soru soruluyor.
- Bedeli: Diyagram Crow's Foot'a göre daha çok yer kaplıyor.
- Yazan: senacakmak6161

## KG-02 · 2026-12-18 · Derinleşme modülleri
- Seçenekler: M1–M8 arasından iki modül (3 kişilik ekip)
- Seçilen: M4 (Uygulama katmanı) ve M5 (Analitik ve raporlama)
- Gerekçe: Yönergede S4 için önerilen uyumlu modüller bunlar. Sipariş verme akışı uygulama katmanında, sipariş verisi de yıldız şemada doğal olarak modellenebiliyor.
- Bedeli: MariaDB'de `CUBE`, `GROUPING SETS` ve somutlaştırılmış görünüm yok. M5'te bunların yerine `WITH ROLLUP`, `UNION ALL` ve yenileme yordamıyla güncellenen özet tablolar kullanılacak.
- Yazan: senacakmak6161

## KG-03 · 2026-12-18 · Ürün ağacının modellenmesi
- Seçenekler: (a) ayrı MENU ve URUN tabloları ile iki ayrı ilişki, (b) URUN üzerinde öz-ilişki (ICERIR) ve TEKIL_URUN/MENU uzmanlaşması
- Seçilen: (b)
- Gerekçe: Menü içinde menü kuralı (İK-01) tek bir öz-ilişkiyle ve özyinelemeli sorguyla doğal olarak ifade ediliyor; sipariş kalemi de türüne bakmadan tek bir URUN'a bağlanıyor.
- Bedeli: Yalnız MENU türündeki ürünlerin bileşen içerebilmesi bildirimsel kısıtla sağlanamıyor; tetikleyici gerekiyor (İK-07).
- Yazan: senacakmak6161

## KG-04 · 2026-12-18 · Sipariş anındaki fiyatların saklanması
- Seçenekler: (a) siparişte ürün fiyatına referans vermek, (b) birim fiyatı ve seçenek ek fiyatını sipariş kalemine kopyalamak
- Seçilen: (b)
- Gerekçe: İK-04 gereği fiyat değişikliği geçmiş siparişleri etkilememeli.
- Bedeli: Veri tekrarı oluşuyor. Bu, sipariş anının fotoğrafı olduğu için bilinçli bir tercih; normalizasyon bölümünde gerekçelendirilecek.
- Yazan: senacakmak6161

## KG-05 · 2026-12-19 · Sipariş toplam tutarının saklanması
- Seçenekler: (a) toplamı her sorguda sipariş kalemlerinden hesaplamak, (b) `siparis.toplam_tutar` sütununda saklamak
- Seçilen: (b)
- Gerekçe: ER modelinde `toplam_tutar` türetilmiş bir niteliktir (kalemlerden hesaplanır). Fiziksel tasarımda, ciro raporları ve M5 analitik sorguları her seferinde bütün kalemleri toplamasın diye tabloda saklanır.
- Bedeli: Bilinçli denormalizasyon. Kalem eklendiğinde, silindiğinde ya da değiştiğinde toplamın güncel kalması için tetikleyici gerekir (İK-16).
- Yazan: senacakmak6161
