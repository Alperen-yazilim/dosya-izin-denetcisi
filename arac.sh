#!/bin/bash
# arac.sh - Basit dosya izin denetçisi (başlangıç iskeleti)
# Kullanım: ./arac.sh --tara | --rapor | --chmod | --chown | --sablon | --cron-ekle | --cron-sil | --yardim

# ---------- Ayarlar ----------
# Önce varsa ayar dosyasını oku (arac.conf, betikle aynı klasörde)
BETIK_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$BETIK_DIZINI/arac.conf" ]; then
    source "$BETIK_DIZINI/arac.conf"
fi

# Ayar dosyasında veya ortam değişkeninde yoksa varsayılanları kullan
HEDEF_DIZIN="${HEDEF_DIZIN:-$BETIK_DIZINI}" # taranacak dizin 
RAPOR_DOSYASI="${RAPOR_DOSYASI:-$BETIK_DIZINI/izin_raporu.txt}" # rapor dosyası 
LOG_DOSYASI="${LOG_DOSYASI:-$BETIK_DIZINI/arac.log}" # log dosyası
DIZIN_IZNI="${DIZIN_IZNI:-755}"   # şablonda dizinlere verilecek izin
DOSYA_IZNI="${DOSYA_IZNI:-644}"   # şablonda dosyalara verilecek izin
CRON_ZAMANI="${CRON_ZAMANI:-0 9 * * *}"  # raporun otomatik alınacağı zaman (her gün 09:00)

# Crontab satırını tanımak için kullanılan işaret
CRON_ISARETI="# arac-izin-raporu"

# Taranacak risk türleri (Bash dizisi)
RISK_TURLERI=("yazilabilir" "sahipsiz" "calistirilabilir")

# ---------- Log fonksiyonu ----------
# Verilen mesajı tarih ile birlikte log dosyasına ekler
log_yaz() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> "$LOG_DOSYASI"
}

# ---------- Yardım ----------
kullanim() {
    echo "Kullanım: $0 [SEÇENEK]"
    echo "  --tara     $HEDEF_DIZIN içinde herkese yazılabilir dosyaları bulur"
    echo "  --rapor    Tarama sonucunu $RAPOR_DOSYASI dosyasına yazar"
    echo "  --chmod DOSYA IZIN       Dosyanın iznini değiştirir (ör. 644)"
    echo "  --chown DOSYA KULLANICI  Dosyanın sahibini değiştirir (root gerekir)"
    echo "  --sablon   $HEDEF_DIZIN içine $DIZIN_IZNI/$DOSYA_IZNI izin şablonunu uygular"
    echo "  --cron-ekle  Raporu crontab'a ekler ($CRON_ZAMANI)"
    echo "  --cron-sil   Raporu crontab'dan kaldırır"
    echo "  --yardim   Bu mesajı gösterir"
}

# ---------- Hedef dizin kontrolü ----------
dizin_kontrol() {
    if ! command -v find > /dev/null; then
        echo "Hata: find komutu bulunamadı."
        log_yaz "HATA: find bulunamadı"
        return 1
    fi
    if [ ! -d "$HEDEF_DIZIN" ]; then
        echo "Hata: dizin yok: $HEDEF_DIZIN"
        log_yaz "HATA: dizin yok: $HEDEF_DIZIN"
        return 1
    fi
}

# ---------- Riskli dosyaları tarama ----------
# RISK_TURLERI dizisindeki her tür için find ile arama yapar.
riskli_tara() {
    dizin_kontrol || return 1

    for tur in "${RISK_TURLERI[@]}"; do
        case "$tur" in
            yazilabilir)
                echo "== Herkese yazılabilir dosyalar =="
                secenek=(-type f -perm -o+w)
                ;;
            sahipsiz)
                echo "== Sahibi veya grubu olmayan dosyalar =="
                secenek=( \( -nouser -o -nogroup \) )
                ;;
            calistirilabilir)
                echo "== Çalıştırma izni olan betikler (.sh) =="
                secenek=(-type f -name "*.sh" -perm /u+x,g+x,o+x)
                ;;
        esac
        # Okuma izni olmayan dizinlerin hata mesajları log dosyasına gider (2>>)
        find "$HEDEF_DIZIN" "${secenek[@]}" 2>> "$LOG_DOSYASI"
        echo
    done
    log_yaz "Tarama yapıldı: $HEDEF_DIZIN"
}

# ---------- Rapor ----------
izin_raporu() {
    dizin_kontrol || return 1

    echo "İzin raporu - $(date '+%Y-%m-%d %H:%M')" > "$RAPOR_DOSYASI"
    echo "Dizin: $HEDEF_DIZIN" >> "$RAPOR_DOSYASI"
    riskli_tara >> "$RAPOR_DOSYASI"
    durum=$?

    # Dosya sahiplerine göre dağılım (pipe zinciri: find | sort | uniq -c | sort)
    echo "== Dosya sahiplerine göre dağılım ==" >> "$RAPOR_DOSYASI"
    find "$HEDEF_DIZIN" -type f -printf '%u\n' 2>> "$LOG_DOSYASI" | sort | uniq -c | sort -rn >> "$RAPOR_DOSYASI"

    if [ $durum -eq 0 ]; then
        echo "Rapor yazıldı: $RAPOR_DOSYASI"
        log_yaz "Rapor yazıldı: $RAPOR_DOSYASI"
    else
        echo "Hata: rapor yazılamadı"
        log_yaz "HATA: rapor yazılamadı"
        return 1
    fi
}

# ---------- İzin değiştirme (chmod) ----------
izin_degistir() {
    dosya="$1"
    izin="$2"

    if [ ! -e "$dosya" ]; then
        echo "Hata: dosya bulunamadı: $dosya"
        log_yaz "HATA: chmod için dosya yok: $dosya"
        return 1
    fi

    # İzin 3 veya 4 haneli sekizlik sayı olmalı (düzenli ifade ile kontrol)
    if ! echo "$izin" | grep -Eq '^[0-7]{3,4}$'; then
        echo "Hata: geçersiz izin: $izin (örnek: 644)"
        log_yaz "HATA: geçersiz izin girildi: $izin"
        return 1
    fi

    if chmod "$izin" "$dosya" 2>> "$LOG_DOSYASI"; then
        echo "İzin değiştirildi: $dosya -> $izin"
        log_yaz "chmod $izin $dosya"
    else
        echo "Hata: izin değiştirilemedi (yetkiniz olmayabilir)"
        log_yaz "HATA: chmod başarısız: $dosya"
        return 1
    fi
}

# ---------- Sahip değiştirme (chown) ----------
sahip_degistir() {
    dosya="$1"
    kullanici="$2"

    # chown için root yetkisi gerekir
    if [ "$EUID" -ne 0 ]; then
        echo "Hata: bu işlem için root yetkisi gerekir (sudo ile çalıştırın)"
        log_yaz "HATA: chown root olmadan denendi"
        return 1
    fi

    if [ ! -e "$dosya" ]; then
        echo "Hata: dosya bulunamadı: $dosya"
        return 1
    fi

    if ! id "$kullanici" > /dev/null 2>&1; then
        echo "Hata: böyle bir kullanıcı yok: $kullanici"
        log_yaz "HATA: geçersiz kullanıcı: $kullanici"
        return 1
    fi

    if chown "$kullanici" "$dosya" 2>> "$LOG_DOSYASI"; then
        echo "Sahip değiştirildi: $dosya -> $kullanici"
        log_yaz "chown $kullanici $dosya"
    else
        echo "Hata: sahip değiştirilemedi"
        return 1
    fi
}

# ---------- İzin şablonu uygulama ----------
# Dizinlere DIZIN_IZNI, dosyalara DOSYA_IZNI verir. Önce onay ister.
sablon_uygula() {
    dizin_kontrol || return 1

    read -r -p "$HEDEF_DIZIN içindeki tüm izinler değişecek. Emin misiniz? (e/h): " cevap
    if [ "$cevap" != "e" ]; then
        echo "İptal edildi."
        return 0
    fi

    # .git klasörü ve betiğin kendisi şablonun dışında tutulur
    # (yoksa arac.sh 644 olur ve çalıştırılamaz)
    find "$HEDEF_DIZIN" -path "*/.git" -prune -o -type d -exec chmod "$DIZIN_IZNI" {} + 2>> "$LOG_DOSYASI"
    find "$HEDEF_DIZIN" -path "*/.git" -prune -o -type f ! -name "$(basename "$0")" -exec chmod "$DOSYA_IZNI" {} + 2>> "$LOG_DOSYASI"
    echo "Şablon uygulandı: dizinler $DIZIN_IZNI, dosyalar $DOSYA_IZNI"
    log_yaz "Şablon uygulandı: $HEDEF_DIZIN"
}

# ---------- Cron işlemleri ----------
cron_kontrol() {
    if ! command -v crontab > /dev/null; then
        echo "Hata: crontab bulunamadı. Kurmak için: sudo apt install cron"
        log_yaz "HATA: crontab bulunamadı"
        return 1
    fi
}

# Rapor işlevini crontab'a ekler
cron_ekle() {
    cron_kontrol || return 1

    # Zaten ekliyse tekrar ekleme
    if crontab -l 2>/dev/null | grep -q "$CRON_ISARETI"; then
        echo "Rapor zaten crontab'da ekli."
        return 0
    fi

    satir="$CRON_ZAMANI \"$BETIK_DIZINI/arac.sh\" --rapor $CRON_ISARETI"

    # Eski satırları koru, yenisini sona ekle
    if (crontab -l 2>/dev/null; echo "$satir") | crontab - 2>> "$LOG_DOSYASI"; then
        echo "Crontab'a eklendi: $satir"
        log_yaz "Cron eklendi: $CRON_ZAMANI"
    else
        echo "Hata: crontab'a eklenemedi"
        log_yaz "HATA: cron eklenemedi"
        return 1
    fi
}

# Bu araca ait satırı crontab'dan siler
cron_sil() {
    cron_kontrol || return 1

    if ! crontab -l 2>/dev/null | grep -q "$CRON_ISARETI"; then
        echo "Crontab'da bu araca ait satır yok."
        return 0
    fi

    # İşaretli satır dışındaki her şeyi geri yaz
    crontab -l 2>/dev/null | grep -v "$CRON_ISARETI" | crontab - 2>> "$LOG_DOSYASI"
    echo "Crontab'dan kaldırıldı."
    log_yaz "Cron silindi"
}

# ---------- Ana bölüm: parametreye göre işlem seç ----------
case "$1" in
    --tara)
        riskli_tara
        ;;
    --rapor)
        izin_raporu
        ;;
    --chmod)
        if [ $# -ne 3 ]; then
            echo "Kullanım: $0 --chmod DOSYA IZIN"
            exit 1
        fi
        izin_degistir "$2" "$3"
        ;;
    --chown)
        if [ $# -ne 3 ]; then
            echo "Kullanım: $0 --chown DOSYA KULLANICI"
            exit 1
        fi
        sahip_degistir "$2" "$3"
        ;;
    --sablon)
        sablon_uygula
        ;;
    --cron-ekle)
        cron_ekle
        ;;
    --cron-sil)
        cron_sil
        ;;
    --yardim|-h)
        kullanim
        ;;
    "")
        echo "Hata: parametre verilmedi."
        kullanim
        exit 1
        ;;
    *)
        echo "Hata: bilinmeyen parametre: $1"
        kullanim
        exit 1
        ;;
esac
