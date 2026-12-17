# Dosya İzin Denetçisi

Pardus için yazılmış, Bash ile çalışan basit bir dosya izin denetim aracı.
BLM0365 Linux Araçları ve Kabuk Programlama dersi 2026-2027 Güz dönemi projesidir (Konu 3.7).

Araç bir dizin ağacında riskli dosyaları bulur, dosyaların izinlerini ve sahibini değiştirir,
dizine hazır bir izin şablonu uygular ve sonuçları rapor dosyasına yazar.
Üç farklı kipte kullanılabilir: komut satırı (CLI), terminal arayüzü (TUI) ve grafik arayüz (GUI).

## Özellikler

- Herkese yazılabilir dosyaları bulma
- Sahibi veya grubu olmayan dosyaları bulma
- Çalıştırma izni olan betikleri (`.sh`) bulma
- Dosya iznini değiştirme (`chmod`)
- Dosya sahibini değiştirme (`chown`, root gerekir)
- Dizinlere 755, dosyalara 644 izin şablonu uygulama (onay alınarak)
- Raporu dosyaya yazma ve cron ile her gün otomatik rapor alma
- Yapılan işlemleri ve hataları tarihli olarak log dosyasına yazma

## Bağımlılıklar

| Paket | Ne için |
|-------|---------|
| bash, findutils, coreutils | Temel işlemler (Pardus'ta kurulu gelir) |
| cron | Otomatik rapor |
| whiptail | TUI kipi |
| zenity | GUI kipi |

## Kurulum

```bash
sudo apt install cron whiptail zenity
git clone https://github.com/Alperen-yazilim/dosya-izin-denetcisi
cd <depo-klasoru>
chmod +x arac.sh
```

## Kullanım

### CLI kipi

```bash
./arac.sh --yardim                      # yardım
./arac.sh --tara                        # riskli dosyaları ekrana yazar
./arac.sh --rapor                       # sonucu izin_raporu.txt dosyasına yazar
./arac.sh --chmod dosya.txt 644         # izin değiştirir
sudo ./arac.sh --chown dosya.txt ali    # sahip değiştirir
./arac.sh --sablon                      # 755/644 şablonunu uygular
./arac.sh --cron-ekle                   # raporu crontab'a ekler
./arac.sh --cron-sil                    # crontab'dan kaldırır
```

### TUI kipi

```bash
./arac.sh --tui
```

![TUI ana menü](SSler/Ekran%20görüntüsü%202026-12-16%20175521.png)

### GUI kipi

```bash
./arac.sh --gui
```

![GUI ana menü](SSler/Ekran%20görüntüsü%202026-12-16%20175545.png)

## Ayarlar

Ayarlar `arac.conf` dosyasından veya ortam değişkenlerinden okunur. Hiçbiri yoksa varsayılan değerler kullanılır.
Varsayılan olarak tüm işlemler `arac.sh` dosyasının bulunduğu dizinde yapılır.

| Ayar | Varsayılan | Açıklama |
|------|------------|----------|
| HEDEF_DIZIN | arac.sh'nin dizini | Taranacak dizin |
| RAPOR_DOSYASI | izin_raporu.txt | Rapor dosyası |
| LOG_DOSYASI | arac.log | Log dosyası |
| DIZIN_IZNI | 755 | Şablonda dizin izni |
| DOSYA_IZNI | 644 | Şablonda dosya izni |
| CRON_ZAMANI | 0 9 * * * | Otomatik raporun zamanı |

Örnek: `HEDEF_DIZIN=/tmp ./arac.sh --tara`

## Zorunlu Özellikler Tablosu

| No | Özellik | Dosya | Satır |
|----|---------|-------|-------|
| 1 | Üç çalışma kipi (CLI, TUI, GUI) | arac.sh | 344-393 (`case`), 296 (`menu_calistir`), 240-288 (arayüz fonksiyonları) |
| 2 | Cron ile zamanlama | arac.sh | 203 (`cron_ekle`), 226 (`cron_sil`) |
| 3 | Log tutma (`>>` ve `2>>`) | arac.sh | 28-30 (`log_yaz`), 82, 99, 129 |
| 4 | Fonksiyonlar | arac.sh | 28, 33, 48, 63, 89, 112, 140, 174, 203, 226, 296 |
| 5 | Koşul ve döngüler | arac.sh | if: 54, 123, 145 · case: 67, 344 · for: 66, 276 · while: 313 |
| 6 | Dizi | arac.sh | 24 (`RISK_TURLERI`), 291 (`MENU`) |
| 7 | Pipe zinciri | arac.sh | 99 (`find \| sort \| uniq -c \| sort`) |
| 8 | Düzenli ifade | arac.sh | 123 (`grep -Eq '^[0-7]{3,4}$'`) |
| 9 | Ayarlar | arac.sh, arac.conf | arac.sh 7-24 |
| 10 | Hata kontrolü | arac.sh | eksik bağımlılık: 49, 195, 300 · yetki: 145 · hatalı girdi: 116, 123, 156 · çıkış kodu: 101, 129, 215 |
