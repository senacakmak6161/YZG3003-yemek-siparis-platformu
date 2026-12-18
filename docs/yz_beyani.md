# Yapay Zekâ Kullanım Beyanı

Yönergenin 10. bölümü gereği tutulur. Her kullanım ayrı bir kayıt olarak eklenir.

## YZ-01 · 2026-12-18
- **Araç ve sürümü:** Claude (Anthropic), Claude Opus 5.5
- **Ne için kullanıldı:**
  - Yeniden açılan deponun klasör iskeleti ve README taslağı
  - K1 için iş kuralı listesi ve senaryo anlatımı taslağı (`docs/is_kurallari.md`)
  - Chen gösterimli ER/EER taslağı (`docs/er_diyagrami.dot` ve `.pdf`, Graphviz ile üretildi)
  - Karar günlüğü KG-01 – KG-04 kayıtlarının metni
- **Örnek istem:** "Yönergeye göre K1 için en az 15 iş kuralı ve Chen gösterimiyle ER taslağı hazırla."
- **Çıktının doğrulanması:**
  - S4 zorunlu kurallarının yönergeyle aynı olduğu karşılaştırıldı.
  - ER taslağı yönergedeki asgari yapılar listesine (Ç2) ve sık hatalar listesine karşı denetlendi: diyagramda yabancı anahtar niteliği yok; (min,max) çiftleri varlığın ilişkiye katılımı olarak okunuyor.
  - Ekip, her kuralı ve ER kararını savunmada açıklayabilmek için gözden geçirecek. Kurallar K2'de testlerle (tests/kural_testleri.sql) sınanacak.
