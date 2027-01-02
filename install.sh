#!/bin/bash
# ============================================================
#  AUTO INSTALLER SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
#
#  Perbaikan keandalan instalasi:
#  - Preflight sebelum mengubah sistem (OS, arsitektur, disk,
#    port 80/443, kunci apt, konektivitas GitHub).
#  - Checkpoint per modul di /etc/rizki18/state.d/<modul>.done;
#    instalasi yang gagal di tengah bisa dilanjutkan (resume)
#    tanpa mengulang modul yang sudah selesai.
#  - Fail-fast + log di /var/log/rizki18-install.log; kegagalan
#    apt/modul berhenti dengan pesan jelas, bukan banner sukses.
#  Installer ini dijalankan di VPS kosong/bersih.
# ============================================================
set -o pipefail

BASE_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/modul"
SLOWDNS_URL="https://raw.githubusercontent.com/rizki-18/slowdns/main/slowdns.sh"
VERSI_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/versi.txt"
MANIFEST_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/SHA256SUMS"
SLOWDNS_SUMS_URL="https://raw.githubusercontent.com/rizki-18/slowdns/main/SHA256SUMS"

TPINK="\033[1;38;2;255;105;180m"
TLAV="\033[1;38;2;195;150;255m"
TGOLD="\033[1;38;2;255;200;0m"
TBLUE="\033[1;38;2;120;180;255m"
BWHITE="\033[1;37m"
BGREEN="\033[1;32m"
BRED="\033[1;31m"
NC="\033[0m"

# --- Path & opsi (env override hanya untuk pengujian; default
# --- produksi tidak berubah). Hanya root yang menjalankan
# --- installer, jadi override ini tidak menambah permukaan serangan.
STATE_DIR="${RIZKI18_STATE_DIR:-/etc/rizki18/state.d}"
LOG_FILE="${RIZKI18_LOG_FILE:-/var/log/rizki18-install.log}"
VERSION_FILE="${RIZKI18_VERSION_FILE:-/etc/rizki18-versi}"
LOCK_FILE="${RIZKI18_LOCK_FILE:-/run/lock/rizki18-install.lock}"
OS_RELEASE_FILE="${RIZKI18_OS_RELEASE:-/etc/os-release}"
ROOT_PREFIX="${RIZKI18_ROOT_PREFIX:-}"
SIMULASI="${RIZKI18_SIMULASI:-0}"
MIN_DISK_KB="${RIZKI18_MIN_DISK_KB:-2097152}"

MODUL=(acme haproxy ws-go xray-core nginx dropbear-custom badvpn udp-custom \
       menuutama kill-virus domain scriptbackup menussh menuvmess menuvless \
       menutrojan auto-kill-ssh auto-kill-xray pondasivps monitor panel)
if [ -n "${RIZKI18_DAFTAR_MODUL:-}" ]; then
    # shellcheck disable=SC2206
    MODUL=($RIZKI18_DAFTAR_MODUL)
fi

# Modul menu: isinya memasang menu interaktif; stdin WAJIB /dev/null agar
# menu tidak terbuka dan menunggu input di tengah install/upgrade
# (bug 2.46: upgrade interaktif macet di menuutama). Modul lain tetap
# mewarisi stdin karena acme butuh input domain/email saat install.
MODUL_MENU=(menuutama menussh menuvmess menuvless menutrojan monitor domain scriptbackup kill-virus)

STAGING=""
RESUME=0

catat() {
    local dir
    dir=$(dirname "$LOG_FILE")
    mkdir -p "$dir" 2>/dev/null || return 0
    touch "$LOG_FILE" 2>/dev/null || return 0
    chmod 600 "$LOG_FILE" 2>/dev/null
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE" 2>/dev/null
}

info()  { echo -e "${TLAV}$*${NC}"; catat "$*"; }
ok()    { echo -e "${BGREEN}[OK] $*${NC}"; catat "[OK] $*"; }
gagal() { echo -e "${BRED}[x] $*${NC}"; catat "[x] $*"; }

# ============================================================
# PREFLIGHT: semua cek di sini jalan SEBELUM sistem diubah.
# Gagal preflight = berhenti, tidak ada yang berubah.
# ============================================================
cek_port() {
    local port="$1" baris proses
    [ "${RIZKI18_LEWATI_CEK_PORT:-0}" = "1" ] && return 0
    command -v ss >/dev/null 2>&1 || { info "Peringatan: perintah ss tidak ada, cek port $port dilewati."; return 0; }
    baris=$(ss -tlnpH "sport = :$port" 2>/dev/null | head -n 1)
    [ -z "$baris" ] && return 0
    proses=$(printf '%s' "$baris" | grep -oE 'users:\(\("[^"]+"' | head -n 1 | cut -d'"' -f2)
    case "$proses" in
        haproxy|nginx|"")
            # Kosong = tidak terbaca (bukan root?) atau milik script
            # ini sendiri saat resume; jangan blokir.
            return 0 ;;
        *)
            gagal "Port $port sudah dipakai proses lain ($proses)."
            info "Hentikan proses itu dulu, atau pakai VPS kosong/bersih, lalu jalankan installer lagi."
            return 1 ;;
    esac
}

preflight() {
    local uid os_id os_ver arch sisa_kb mem_kb
    uid="${RIZKI18_UID_OVERRIDE:-$(id -u)}"
    if [ "$uid" -ne 0 ]; then
        gagal "Jalankan sebagai root. Masuk sebagai root (sudo -i), lalu jalankan installer lagi."
        return 1
    fi

    os_id=""; os_ver=""
    if [ -r "$OS_RELEASE_FILE" ]; then
        os_id=$(grep -E '^ID=' "$OS_RELEASE_FILE" | head -n1 | cut -d= -f2 | tr -d '"')
        os_ver=$(grep -E '^VERSION_ID=' "$OS_RELEASE_FILE" | head -n1 | cut -d= -f2 | tr -d '"')
    fi
    case "$os_id" in
        ubuntu)
            case "$os_ver" in
                20.04)
                    info "Peringatan: Ubuntu 20.04 sudah EOL (tidak dapat update keamanan). Instalasi tetap dilanjutkan; pertimbangkan Ubuntu 22.04/24.04+ untuk VPS utama." ;;
                22.04|24.04) ;;
                *)
                    if [ "${os_ver%%.*}" -gt 24 ] 2>/dev/null; then
                        :
                    else
                        gagal "Ubuntu $os_ver tidak didukung. Pakai Ubuntu 20.04/22.04/24.04 atau yang lebih baru, lalu jalankan installer lagi."
                        return 1
                    fi ;;
            esac ;;
        debian)
            case "$os_ver" in
                10)
                    info "Peringatan: Debian 10 sudah EOL (tidak dapat update keamanan). Instalasi tetap dilanjutkan; pertimbangkan Debian 11/12+." ;;
                *)
                    if [ "${os_ver%%.*}" -ge 11 ] 2>/dev/null; then
                        :
                    else
                        gagal "Debian $os_ver tidak didukung. Pakai Debian 10/11/12 atau yang lebih baru, lalu jalankan installer lagi."
                        return 1
                    fi ;;
            esac ;;
        *)
            gagal "Sistem operasi '${os_id:-tidak dikenal} ${os_ver}' tidak didukung. Pakai Ubuntu 20.04/22.04/24.04+ atau Debian 10/11/12+, lalu jalankan installer lagi."
            return 1 ;;
    esac

    arch="${RIZKI18_ARCH_OVERRIDE:-$(uname -m)}"
    case "$arch" in
        x86_64|amd64) ;;
        *)
            gagal "Arsitektur $arch tidak didukung, script ini untuk x86_64. Pakai VPS x86_64, lalu jalankan installer lagi."
            return 1 ;;
    esac

    sisa_kb=$(df -Pk / | awk 'NR==2 {print $4}')
    if [ -n "$sisa_kb" ] && [ "$sisa_kb" -lt "$MIN_DISK_KB" ]; then
        gagal "Ruang disk tidak cukup: sisa $((sisa_kb/1024)) MB, butuh minimal $((MIN_DISK_KB/1024)) MB. Bebaskan disk atau perbesar VPS, lalu jalankan installer lagi."
        return 1
    fi

    mem_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
    if [ -n "$mem_kb" ] && [ "$mem_kb" -lt 1048576 ]; then
        info "Peringatan: RAM di bawah 1 GB ($((mem_kb/1024)) MB). Instalasi tetap dilanjutkan, tapi service bisa terasa berat."
    fi

    cek_port 80 || return 1
    cek_port 443 || return 1

    if [ "${RIZKI18_LEWATI_CEK_APT:-0}" != "1" ] && command -v fuser >/dev/null 2>&1; then
        if fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || fuser /var/lib/apt/lists/lock >/dev/null 2>&1; then
            gagal "apt/dpkg sedang dipakai proses lain (mungkin update otomatis). Tunggu beberapa menit sampai selesai, lalu jalankan installer lagi."
            return 1
        fi
    fi

    if [ "${RIZKI18_LEWATI_CEK_JARINGAN:-0}" != "1" ]; then
        if ! curl -fsSI --connect-timeout 10 --max-time 20 "$VERSI_URL" >/dev/null 2>&1; then
            gagal "Tidak bisa menjangkau GitHub untuk mengunduh modul. Periksa koneksi internet/DNS VPS, lalu jalankan installer lagi."
            return 1
        fi
    fi

    ok "Preflight lolos: $os_id $os_ver, $arch, disk cukup, port 80/443 siap."
    return 0
}

# ============================================================
# CHECKPOINT per modul
# ============================================================
sudah_selesai() { [ -f "$STATE_DIR/$1.done" ]; }

tandai_selesai() {
    mkdir -p "$STATE_DIR" || return 1
    chmod 700 "$STATE_DIR" 2>/dev/null
    local tmp="$STATE_DIR/.$1.done.tmp"
    printf 'modul=%s\nwaktu=%s\n' "$1" "$(date '+%Y-%m-%d %H:%M:%S')" > "$tmp" || return 1
    chmod 600 "$tmp" 2>/dev/null
    mv "$tmp" "$STATE_DIR/$1.done"
}

jumlah_selesai() {
    local n=0 nama
    for nama in "${MODUL[@]}"; do sudah_selesai "$nama" && n=$((n+1)); done
    echo "$n"
}

# Verifikasi ringan sesudah modul jalan; checkpoint hanya ditulis
# bila ini lolos, supaya resume tidak melewati modul yang rusak.
verifikasi_modul() {
    local nama="$1"
    [ "$SIMULASI" = "1" ] && return 0
    case "$nama" in
        acme)           [ -e "$ROOT_PREFIX/etc/vps-ssl/haproxy.pem" ] ;;
        haproxy)        systemctl is-active --quiet haproxy ;;
        ws-go)          systemctl is-active --quiet ws-http ;;
        xray-core)      systemctl is-active --quiet xray ;;
        nginx)          systemctl is-active --quiet nginx ;;
        dropbear-custom) systemctl is-active --quiet dropbear ;;
        badvpn)         systemctl is-active --quiet badvpn ;;
        udp-custom)     systemctl is-active --quiet udp-custom ;;
        menuutama)      [ -x "$ROOT_PREFIX/usr/local/bin/menu" ] ;;
        kill-virus)     [ -x "$ROOT_PREFIX/usr/local/bin/hancurkan-virus" ] ;;
        domain)         [ -x "$ROOT_PREFIX/usr/bin/domain" ] ;;
        scriptbackup)   [ -x "$ROOT_PREFIX/usr/local/bin/backup" ] ;;
        menussh)        [ -x "$ROOT_PREFIX/usr/bin/add-ssh" ] ;;
        menuvmess)      [ -x "$ROOT_PREFIX/usr/bin/add-vmess" ] ;;
        menuvless)      [ -x "$ROOT_PREFIX/usr/bin/add-vless" ] ;;
        menutrojan)     [ -x "$ROOT_PREFIX/usr/bin/add-trojan" ] ;;
        auto-kill-ssh)  [ -x "$ROOT_PREFIX/usr/local/bin/ssh-limit.sh" ] ;;
        auto-kill-xray) [ -x "$ROOT_PREFIX/usr/local/bin/xray-limit.sh" ] ;;
        pondasivps)     systemctl is-active --quiet fail2ban ;;
        monitor)        [ -x "$ROOT_PREFIX/usr/bin/monitor" ] ;;
        panel)          [ -x "$ROOT_PREFIX/usr/local/bin/r18panel" ] && [ -x "$ROOT_PREFIX/usr/local/bin/panel-menu.sh" ] ;;
        *)              return 0 ;;
    esac
}

jalankan_modul() {
    local nama="$1" status
    if sudah_selesai "$nama"; then
        info "Modul $nama sudah selesai sebelumnya, dilewati (resume)."
        return 0
    fi
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    catat ">>> Mengeksekusi Modul: $nama"
    if printf '%s\n' "${MODUL_MENU[@]}" | grep -qx "$nama"; then
        (cd "$STAGING" && ./"$nama.sh" </dev/null) 2>&1 | tee -a "$LOG_FILE"
    else
        (cd "$STAGING" && ./"$nama.sh") 2>&1 | tee -a "$LOG_FILE"
    fi
    status=${PIPESTATUS[0]}
    if [ "$status" -ne 0 ] && [ "$nama" = "panel" ]; then
        # Panel opsional: kegagalannya tidak menggagalkan keseluruhan.
        gagal "Modul panel gagal (kode $status), dilewati. Panel bisa dipasang ulang dari menu [18] sesudah selesai."
        tandai_selesai "$nama"
        return 0
    fi
    if [ "$status" -ne 0 ]; then
        gagal "Modul $nama gagal (kode $status). Instalasi dihentikan di sini."
        info "Perbaiki penyebabnya, lalu jalankan installer lagi: modul yang sudah selesai akan dilewati dan instalasi dilanjutkan dari modul $nama."
        info "Log lengkap: $LOG_FILE"
        return 1
    fi
    if ! verifikasi_modul "$nama"; then
        gagal "Modul $nama selesai tapi verifikasi ringannya gagal (service/file hasil tidak ditemukan). Instalasi dihentikan di sini."
        info "Periksa log di $LOG_FILE, perbaiki penyebabnya, lalu jalankan installer lagi untuk melanjutkan dari modul $nama."
        return 1
    fi
    tandai_selesai "$nama"
    ok "Modul $nama berhasil diinstal!"
    echo -e "${TLAV}--------------------------------------------------${NC}"
    [ "$SIMULASI" = "1" ] || sleep 3
    return 0
}

# ============================================================
# DETEKSI keadaan instalasi sebelum mengubah apa pun.
# Mengembalikan: 0 = boleh lanjut (baru/resume),
#                1 = berhenti (sudah lengkap / penanda lama).
# ============================================================
deteksi_instalasi() {
    local selesai total penanda
    selesai=$(jumlah_selesai)
    total=${#MODUL[@]}

    if [ "$selesai" -gt 0 ] && [ "$selesai" -lt "$total" ]; then
        # Instalasi sebagian dari installer versi ini: tawarkan resume.
        echo -e "${TGOLD}==================================================${NC}"
        echo -e "${TGOLD}  INSTALASI SEBELUMNYA BELUM SELESAI ($selesai/$total modul)  ${NC}"
        echo -e "${TGOLD}==================================================${NC}"
        info "Modul yang sudah selesai akan dilewati."
        local pilihan="${RIZKI18_RESUME:-}"
        if [ -z "$pilihan" ]; then
            if [ -t 0 ]; then
                read -r -p "$(echo -e "${TBLUE}[L]anjutkan / [U]lang dari awal / [B]atal? [L] ${NC}")" pilihan
            else
                pilihan="L"
            fi
        fi
        case "$pilihan" in
            [Uu]*|ulang)
                info "Memulai ulang dari awal: checkpoint lama dihapus, semua modul dijalankan lagi."
                rm -f "$STATE_DIR"/*.done
                RESUME=0 ;;
            [Bb]*|batal)
                info "Instalasi dibatalkan. Jalankan installer lagi bila ingin melanjutkan."
                return 1 ;;
            *)
                info "Melanjutkan instalasi dari modul yang belum selesai."
                RESUME=1 ;;
        esac
        return 0
    fi

    if [ "$selesai" -eq "$total" ] && [ -e "$VERSION_FILE" ]; then
        echo -e "${BRED}==================================================${NC}"
        echo -e "${BRED}  SCRIPT SUDAH TERPASANG DI VPS INI - BERHENTI   ${NC}"
        echo -e "${BRED}==================================================${NC}"
        info "Versi terpasang: $(cat "$VERSION_FILE" 2>/dev/null || echo "-")"
        info "Untuk memperbarui gunakan menu [16] Upgrade Script."
        info "Untuk menghapus gunakan menu [17] Uninstall Script, lalu install lagi sesudah VPS bersih / reinstall OS."
        return 1
    fi

    if [ "$selesai" -eq "$total" ]; then
        # Semua modul beres tapi penanda versi belum tertulis
        # (gagal di langkah akhir): resume untuk menyelesaikannya.
        info "Semua modul sudah selesai, tinggal langkah akhir. Melanjutkan penyelesaian instalasi."
        RESUME=1
        return 0
    fi

    # Belum ada checkpoint sama sekali. Penanda lama tanpa state
    # (instalasi versi sebelumnya) diperlakukan seperti dulu:
    # berhenti, arahkan ke Upgrade/Uninstall.
    for penanda in "$VERSION_FILE" \
            "$ROOT_PREFIX/usr/local/bin/menu" \
            "$ROOT_PREFIX/etc/domain-vps.conf" \
            "$ROOT_PREFIX/usr/local/etc/xray/config.json" \
            "$ROOT_PREFIX/etc/systemd/system/xray.service" \
            "$ROOT_PREFIX/etc/systemd/system/dropbear.service" \
            "$ROOT_PREFIX/etc/vps-ssl/haproxy.pem"; do
        if [ -e "$penanda" ]; then
            echo -e "${BRED}==================================================${NC}"
            echo -e "${BRED}  SCRIPT SUDAH TERPASANG DI VPS INI - BERHENTI   ${NC}"
            echo -e "${BRED}==================================================${NC}"
            info "Versi terpasang: $(cat "$VERSION_FILE" 2>/dev/null || echo "-")"
            info "Install ulang dapat menghapus akun dan sertifikat lama."
            info "Untuk memperbarui gunakan menu [16] Upgrade Script."
            info "Untuk menghapus gunakan menu [17] Uninstall Script, lalu install lagi sesudah VPS bersih / reinstall OS."
            return 1
        fi
    done
    return 0
}

verifikasi_akhir() {
    local selesai total svc
    selesai=$(jumlah_selesai); total=${#MODUL[@]}
    if [ "$selesai" -ne "$total" ]; then
        gagal "Verifikasi akhir gagal: baru $selesai dari $total modul selesai."
        return 1
    fi
    [ "$SIMULASI" = "1" ] && return 0
    for svc in haproxy xray nginx dropbear; do
        if ! systemctl is-active --quiet "$svc"; then
            gagal "Verifikasi akhir gagal: service $svc tidak aktif. Periksa: systemctl status $svc dan log $LOG_FILE, lalu jalankan installer lagi untuk melanjutkan."
            return 1
        fi
    done
    return 0
}

main() {
    # Kunci anti-jalan-bersamaan: install/upgrade tidak boleh jalan
    # dua sekaligus. Kunci lepas sendiri saat proses selesai.
    mkdir -p "$(dirname "$LOCK_FILE")" 2>/dev/null
    exec 8>"$LOCK_FILE"
    if ! flock -n 8; then
        gagal "Proses install/upgrade lain sedang berjalan. Tunggu sampai selesai, lalu coba lagi."
        return 1
    fi

    catat "=== Installer Rizki18 dimulai (resume=$RESUME) ==="
    preflight || return 1
    deteksi_instalasi || return 1

    [ -t 1 ] && [ "$SIMULASI" != "1" ] && clear
    echo -e "${TPINK}==================================================${NC}"
    echo -e "${BWHITE}      AUTO INSTALLER SCRIPT - RIZKI18 PROJECT     ${NC}"
    echo -e "${TGOLD}             >>> CIANJUR PRIDE <<<                ${NC}"
    echo -e "${TBLUE}==================================================${NC}"
    echo ""

    local input_password=""
    if [ "$SIMULASI" != "1" ]; then
        echo -e "${TLAV}Apa Semua Bahannya Sudah Siap ?${NC}"
        echo -e "${TLAV}Jika Sudah , Tekan ENTER Untuk Lanjut, Atau${NC}"
        echo -e "${TLAV}Tekan CTRL + C Untuk Berhenti ...${NC}"
        echo ""
        read -r -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk memulai instalasi...${NC}")" _

        echo -e "${TLAV}Installer ini memakai password instalasi.${NC}"
        echo -e "${TLAV}Untuk info password, tanyakan langsung kepada admin/kreator:${NC}"
        echo -e "${BWHITE}WhatsApp : https://wa.me/6281994752984${NC}"
        echo -e "${BWHITE}Telegram : https://t.me/mrapandi${NC}"
        echo ""
        read -s -p "$(echo -e "${TBLUE}[?] Masukkan Password Instalasi : ${NC}")" input_password
        echo ""
        echo ""
        # Hash lambat PBKDF2-HMAC-SHA256 600 ribu iterasi + salt,
        # agar password tidak bisa ditebak offline dari installer publik.
        if ! command -v python3 >/dev/null 2>&1; then
            export DEBIAN_FRONTEND=noninteractive
            apt-get update >/dev/null 2>&1 && apt-get install -y python3-minimal >/dev/null 2>&1
        fi
        local sidik_jari
        sidik_jari=$(printf '%s' "$input_password" | python3 -c 'import sys,hashlib; print(hashlib.pbkdf2_hmac("sha256",sys.stdin.buffer.read(),bytes.fromhex("5f667e881606b118e9b167be272ed11c"),600000).hex())' 2>/dev/null)
        if [ "$sidik_jari" != "1a9a8f1f064c087c463779456ef133c6c5e694df7da5e1a3b56d745203272a4b" ]; then
            gagal "Akses Ditolak! Password yang Anda masukkan salah."
            info "Untuk info password, tanyakan langsung kepada admin/kreator lewat WhatsApp/Telegram di atas."
            return 1
        fi
        ok "Password Diterima! Memulai proses instalasi..."
        sleep 2
        [ -t 1 ] && clear
    fi

    # --- Siapkan modul di staging (unduh+verifikasi+dekripsi dulu,
    # --- sebelum apt upgrade dan sebelum modul pertama jalan) ---
    if [ "$SIMULASI" = "1" ]; then
        STAGING="${RIZKI18_MODUL_DIR:?RIZKI18_MODUL_DIR wajib diisi saat simulasi}"
        local nama
        for nama in "${MODUL[@]}"; do
            if [ ! -f "$STAGING/$nama.sh" ] || ! bash -n "$STAGING/$nama.sh"; then
                gagal "Modul simulasi $nama tidak ada/rusak. Instalasi dihentikan!"
                return 1
            fi
            chmod +x "$STAGING/$nama.sh"
        done
        ok "Semua modul simulasi siap."
    else
        info "Menyiapkan dependensi & system core..."
        export DEBIAN_FRONTEND=noninteractive
        if ! command -v curl >/dev/null 2>&1 || ! command -v openssl >/dev/null 2>&1 || ! command -v sha256sum >/dev/null 2>&1; then
            if ! { apt-get update && apt-get install -y curl openssl ca-certificates coreutils; } 2>&1 | tee -a "$LOG_FILE"; then
                gagal "Gagal memasang dependensi dasar (curl/openssl). Periksa koneksi dan repo apt, lalu jalankan installer lagi."
                return 1
            fi
        fi

        STAGING=$(mktemp -d)
        trap 'rm -rf "$STAGING"' EXIT
        info "Mengunduh dan memverifikasi semua modul..."
        if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS" "$MANIFEST_URL"; then
            gagal "Gagal mengunduh daftar verifikasi modul. Periksa koneksi GitHub, lalu jalankan installer lagi."
            return 1
        fi
        local nama
        for nama in "${MODUL[@]}"; do
            if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/$nama.enc" "$BASE_URL/$nama.enc"; then
                gagal "Gagal mengunduh modul $nama. Periksa koneksi GitHub, lalu jalankan installer lagi."
                return 1
            fi
            if ! grep " modul/$nama.enc$" "$STAGING/SHA256SUMS" | sed "s| modul/$nama.enc$| $STAGING/$nama.enc|" | sha256sum -c - >/dev/null 2>&1; then
                gagal "Verifikasi SHA256 modul $nama gagal. Instalasi dihentikan demi keamanan; coba lagi beberapa saat, atau hubungi admin bila terus gagal."
                return 1
            fi
            # Password lewat fd, tidak tampil di daftar proses (ps aux).
            if ! base64 -d "$STAGING/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass fd:3 -out "$STAGING/$nama.sh" 3<<<"$input_password" 2>/dev/null; then
                gagal "Gagal membuka modul $nama. Instalasi dihentikan!"
                return 1
            fi
            if ! bash -n "$STAGING/$nama.sh"; then
                gagal "Modul $nama rusak. Instalasi dihentikan!"
                return 1
            fi
            chmod +x "$STAGING/$nama.sh"
        done
        ok "Semua modul terverifikasi."
        echo ""

        if ! apt-get update 2>&1 | tee -a "$LOG_FILE"; then
            gagal "apt-get update gagal. Periksa koneksi dan repo apt, lalu jalankan installer lagi untuk melanjutkan."
            return 1
        fi
        if ! apt-get upgrade -y 2>&1 | tee -a "$LOG_FILE"; then
            gagal "apt-get upgrade gagal. Periksa log $LOG_FILE, perbaiki penyebabnya, lalu jalankan installer lagi untuk melanjutkan."
            return 1
        fi
        if ! apt-get install -y curl socat git nano lsof cron cpio wget build-essential zlib1g-dev openssl 2>&1 | tee -a "$LOG_FILE"; then
            gagal "Gagal memasang dependensi. Periksa log $LOG_FILE, perbaiki penyebabnya, lalu jalankan installer lagi untuk melanjutkan."
            return 1
        fi
        ok "Dependensi berhasil dipasang!"
        echo ""
    fi
    # Password tidak diperlukan lagi sesudah modul terbuka.
    input_password=""

    local nama
    for nama in "${MODUL[@]}"; do
        jalankan_modul "$nama" || return 1
    done

    # --- Alat SlowDNS (belum diinstal; manual lewat menu) ---
    if sudah_selesai "slowdns-alat"; then
        info "Alat SlowDNS sudah disiapkan sebelumnya, dilewati (resume)."
    elif [ "$SIMULASI" = "1" ]; then
        tandai_selesai "slowdns-alat"
        ok "Alat SlowDNS siap (simulasi)."
    else
        echo -e "${TGOLD}>>> Menyiapkan alat SlowDNS (belum diinstal)${NC}"
        catat ">>> Menyiapkan alat SlowDNS"
        if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/slowdns.sh" "$SLOWDNS_URL" \
            && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS.slowdns" "$SLOWDNS_SUMS_URL" \
            && grep " slowdns.sh$" "$STAGING/SHA256SUMS.slowdns" | sed "s| slowdns.sh$| $STAGING/slowdns.sh|" | sha256sum -c - >/dev/null 2>&1 \
            && bash -n "$STAGING/slowdns.sh"; then
            install -m 755 "$STAGING/slowdns.sh" /usr/bin/slowdns
            tandai_selesai "slowdns-alat"
            ok "Alat SlowDNS siap. Instal lewat menu SSH [5] sesudah NS domain didelegasikan."
        else
            gagal "Gagal mengunduh/memverifikasi alat SlowDNS. Periksa koneksi GitHub, lalu jalankan installer lagi untuk melanjutkan dari langkah ini."
            return 1
        fi
    fi

    # --- Penanda versi ditulis paling akhir, sesudah semua modul
    # --- selesai: unduh staging, verifikasi hash + format, baru pasang.
    if [ "$SIMULASI" = "1" ]; then
        mkdir -p "$(dirname "$VERSION_FILE")"
        printf '%s\n' "${RIZKI18_VERSI_SIMULASI:-2.39}" > "$VERSION_FILE"
        chmod 644 "$VERSION_FILE"
    elif curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/versi.txt" "$VERSI_URL" \
        && grep " versi.txt$" "$STAGING/SHA256SUMS" | sed "s| versi.txt$| $STAGING/versi.txt|" | sha256sum -c - >/dev/null 2>&1 \
        && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
        install -m 644 "$STAGING/versi.txt" "$VERSION_FILE"
    else
        gagal "Gagal memverifikasi penanda versi. Jalankan installer lagi untuk melanjutkan dari langkah akhir ini."
        return 1
    fi

    verifikasi_akhir || return 1

    if [ "$SIMULASI" != "1" ]; then
        trap - EXIT
        rm -rf "$STAGING"
    fi
    catat "=== Instalasi selesai: versi $(cat "$VERSION_FILE" 2>/dev/null) ==="

    echo ""
    echo -e "${TPINK}==================================================${NC}"
    echo -e "${BGREEN}  *** INSTALASI KESELURUHAN BERHASIL SELESAI! *** ${NC}"
    echo -e "${TBLUE}==================================================${NC}"
    echo -e "${BWHITE} VPS Akan Reboot Untuk Menerapkan Semua System. ${NC}"
    echo -e "${TPINK}==================================================${NC}"
    if [ "$SIMULASI" = "1" ] || [ "${RIZKI18_LEWATI_REBOOT:-0}" = "1" ]; then
        info "Reboot dilewati (mode simulasi/pengujian)."
        return 0
    fi
    read -r -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk melakukan Reboot VPS...${NC}")" _
    reboot
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    main "$@"
fi
