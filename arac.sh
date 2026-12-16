#!/bin/bash
# arac.sh - Basit dosya izin denetçisi (başlangıç iskeleti)
# Kullanım: ./arac.sh --tara | --rapor | --chmod | --chown | --sablon | --cron-ekle | --cron-sil | --tui | --gui | --yardim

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
    echo "  --tui      Terminal arayüzünü (whiptail) açar"
    echo "  --gui      Grafik arayüzü (zenity) açar"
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
# "onayli" parametresiyle çağrılırsa soru sormaz (onayı arayüz alır).
sablon_uygula() {
    dizin_kontrol || return 1

    if [ "$1" != "onayli" ]; then
        read -r -p "$HEDEF_DIZIN içindeki tüm izinler değişecek. Emin misiniz? (e/h): " cevap
        if [ "$cevap" != "e" ]; then
            echo "İptal edildi."
            return 0
        fi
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

# ---------- Arayüz yardımcıları ----------
# TUI ve GUI aynı menüyü kullanır. Aşağıdaki küçük fonksiyonlar
# KIP değişkenine bakarak whiptail veya zenity penceresi açar.
KIP=""

# Kullanıcıdan bir metin ister, cevabı ekrana yazar
arayuz_sor() {
    if [ "$KIP" = "tui" ]; then
        whiptail --title "Dosya İzin Denetçisi" --inputbox "$1" 10 70 3>&1 1>&2 2>&3
    else
        zenity --entry --title "Dosya İzin Denetçisi" --text "$1" 2> /dev/null
    fi
}

# Evet/hayır sorusu sorar
arayuz_onay() {
    if [ "$KIP" = "tui" ]; then
        whiptail --title "Onay" --yesno "$1" 10 70
    else
        zenity --question --title "Onay" --text "$1" 2> /dev/null
    fi
}

# Bir işlemin çıktısını pencerede gösterir
arayuz_goster() {
    if [ "$KIP" = "tui" ]; then
        whiptail --title "Sonuç" --scrolltext --msgbox "$1" 20 76
    else
        echo "$1" | zenity --text-info --title "Sonuç" --width 700 --height 450 2> /dev/null
    fi
}

# Ana menüyü gösterir, seçilen numarayı ekrana yazar
arayuz_menu() {
    # MENU dizisinden "numara açıklama" çiftleri oluştur
    liste=()
    for i in "${!MENU[@]}"; do
        liste+=("$((i + 1))" "${MENU[$i]}")
    done

    if [ "$KIP" = "tui" ]; then
        whiptail --title "Dosya İzin Denetçisi" --menu "Dizin: $HEDEF_DIZIN" 20 70 10 \
            "${liste[@]}" 3>&1 1>&2 2>&3
    else
        zenity --list --title "Dosya İzin Denetçisi" --text "Dizin: $HEDEF_DIZIN" \
            --column "No" --column "İşlem" --width 450 --height 400 \
            "${liste[@]}" 2> /dev/null
    fi
}

# Menüdeki işlemler (sıra numaraları aşağıdaki case ile aynı)
MENU=("Riskli dosyaları tara" "Rapor oluştur" "Dosya iznini değiştir (chmod)"
      "Dosya sahibini değiştir (chown)" "İzin şablonu uygula" "Cron'a ekle"
      "Cron'dan kaldır" "Çıkış")

# ---------- Menü döngüsü (TUI ve GUI ortak) ----------
menu_calistir() {
    KIP="$1"

    # Gerekli program kurulu mu?
    if [ "$KIP" = "tui" ] && ! command -v whiptail > /dev/null; then
        echo "Hata: whiptail bulunamadı. Kurmak için: sudo apt install whiptail"
        log_yaz "HATA: whiptail bulunamadı"
        return 1
    fi
    if [ "$KIP" = "gui" ] && ! command -v zenity > /dev/null; then
        echo "Hata: zenity bulunamadı. Kurmak için: sudo apt install zenity"
        log_yaz "HATA: zenity bulunamadı"
        return 1
    fi

    log_yaz "Arayüz açıldı: $KIP"

    while true; do
        # İptal veya pencereyi kapatma döngüden çıkarır
        secim=$(arayuz_menu) || break

        case "$secim" in
            1) sonuc=$(riskli_tara) ;;
            2) sonuc=$(izin_raporu) ;;
            3)
                dosya=$(arayuz_sor "Dosya yolu:") || continue
                izin=$(arayuz_sor "Yeni izin (ör. 644):") || continue
                sonuc=$(izin_degistir "$dosya" "$izin")
                ;;
            4)
                dosya=$(arayuz_sor "Dosya yolu:") || continue
                kullanici=$(arayuz_sor "Yeni sahip (kullanıcı adı):") || continue
                sonuc=$(sahip_degistir "$dosya" "$kullanici")
                ;;
            5)
                arayuz_onay "$HEDEF_DIZIN içindeki tüm izinler değişecek. Emin misiniz?" || continue
                sonuc=$(sablon_uygula onayli)
                ;;
            6) sonuc=$(cron_ekle) ;;
            7) sonuc=$(cron_sil) ;;
            *) break ;;
        esac

        arayuz_goster "$sonuc"
    done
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
    --tui)
        menu_calistir tui
        ;;
    --gui)
        menu_calistir gui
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
