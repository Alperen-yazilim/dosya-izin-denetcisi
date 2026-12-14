#!/bin/bash
# arac.sh - Basit dosya izin denetçisi (başlangıç iskeleti)
# Kullanım: ./arac.sh --tara | --rapor | --yardim

# ---------- Ayarlar ----------
# Önce varsa ayar dosyasını oku (arac.conf, betikle aynı klasörde)
BETIK_DIZINI="$(dirname "$0")"
if [ -f "$BETIK_DIZINI/arac.conf" ]; then
    source "$BETIK_DIZINI/arac.conf"
fi

# Ayar dosyasında veya ortam değişkeninde yoksa varsayılanları kullan
HEDEF_DIZIN="${HEDEF_DIZIN:-$HOME}"                # taranacak dizin
RAPOR_DOSYASI="${RAPOR_DOSYASI:-$HOME/izin_raporu.txt}"  # rapor dosyası
LOG_DOSYASI="${LOG_DOSYASI:-$HOME/arac.log}"       # log dosyası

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
# Şimdilik sadece herkese yazılabilir (o+w) dosyaları buluyor.
riskli_tara() {
    dizin_kontrol || return 1

    echo "Herkese yazılabilir dosyalar ($HEDEF_DIZIN):"
    # Okuma izni olmayan dizinlerin hata mesajları log dosyasına gider (2>>)
    find "$HEDEF_DIZIN" -type f -perm -o+w 2>> "$LOG_DOSYASI"
    log_yaz "Tarama yapıldı: $HEDEF_DIZIN"
}

# ---------- Rapor ----------
izin_raporu() {
    dizin_kontrol || return 1

    echo "İzin raporu - $(date '+%Y-%m-%d %H:%M')" > "$RAPOR_DOSYASI"
    echo "Dizin: $HEDEF_DIZIN" >> "$RAPOR_DOSYASI"
    riskli_tara >> "$RAPOR_DOSYASI"

    if [ $? -eq 0 ]; then
        echo "Rapor yazıldı: $RAPOR_DOSYASI"
        log_yaz "Rapor yazıldı: $RAPOR_DOSYASI"
    else
        echo "Hata: rapor yazılamadı"
        log_yaz "HATA: rapor yazılamadı"
        return 1
    fi
}

# ---------- Ana bölüm: parametreye göre işlem seç ----------
case "$1" in
    --tara)
        riskli_tara
        ;;
    --rapor)
        izin_raporu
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
