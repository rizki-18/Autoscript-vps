#!/bin/bash
# ============================================================
#  UPGRADE SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
#
#  Perbaikan keandalan upgrade (tanpa rollback penuh):
#  - Preflight sebelum mengubah apa pun (root, versi terbaca,
#    disk untuk backup+modul, config saat ini valid, kunci apt,
#    GitHub terjangkau; service yang sudah mati diperingatkan).
#  - Checkpoint per modul di
#    /etc/rizki18/upgrade-state.d/<modul>.done berisi versi
#    asal->tujuan; upgrade yang gagal di tengah bisa
#    dilanjutkan (resume) tanpa mengulang modul selesai.
#    Checkpoint versi tujuan lain tidak di-resume.
#  - Fail-fast + log /var/log/rizki18-upgrade-<versi>.log;
#    kegagalan apt/modul berhenti dengan pesan jelas.
#  - Verifikasi akhir (service aktif, config valid, jumlah
#    akun sama seperti sebelum upgrade) sebelum penanda versi
#    ditulis paling akhir. Banner sukses hanya sesudah itu.
#  Backup otomatis + restore data, sertifikat tidak disentuh,
#  migrasi config Xray, dan SlowDNS dipertahankan seperti semula.
# ============================================================
set -o pipefail

BASE_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/modul"
VERSI_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/versi.txt"
SLOWDNS_URL="https://raw.githubusercontent.com/rizki-18/slowdns/main/slowdns.sh"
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
# --- upgrade, jadi override ini tidak menambah permukaan serangan.
STATE_DIR="${RIZKI18_UPGRADE_STATE_DIR:-/etc/rizki18/upgrade-state.d}"
LOG_DIR="${RIZKI18_LOG_DIR:-/var/log}"
LOG_FILE="${RIZKI18_LOG_FILE:-$LOG_DIR/rizki18-upgrade.log}"
VERSION_FILE="${RIZKI18_VERSION_FILE:-/etc/rizki18-versi}"
LOCK_FILE="${RIZKI18_LOCK_FILE:-/run/lock/rizki18-install.lock}"
ROOT_PREFIX="${RIZKI18_ROOT_PREFIX:-}"
SIMULASI="${RIZKI18_SIMULASI:-0}"
MIN_DISK_KB="${RIZKI18_MIN_DISK_KB:-1048576}"

MODUL=(haproxy ws-go xray-core nginx dropbear-custom badvpn udp-custom \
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
SERVICE_INTI=(haproxy xray nginx dropbear ws-http badvpn udp-custom fail2ban)

STAGING=""
RESUME=0
VERSI_ASAL="-"
VERSI_TUJUAN="-"
AKUN_SSH_AWAL=""
AKUN_XRAY_AWAL=""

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
# Hitung akun: SSH = user uid>=1000 selain nobody di /etc/passwd;
# Xray = jumlah entri email client di config.json.
# ============================================================
hitung_akun_ssh() {
    local f="$ROOT_PREFIX/etc/passwd"
    [ -f "$f" ] || { echo 0; return; }
    awk -F: '$3>=1000 && $1!="nobody" {n++} END {print n+0}' "$f"
}
hitung_akun_xray() {
    local f="$ROOT_PREFIX/usr/local/etc/xray/config.json"
    [ -f "$f" ] || { echo 0; return; }
    grep -o '"email"' "$f" 2>/dev/null | wc -l | tr -d ' '
}

# Config yang ada harus valid; yang tidak ada dilewati.
cek_config_valid() {
    local xray_cfg="$ROOT_PREFIX/usr/local/etc/xray/config.json"
    local hap_cfg="$ROOT_PREFIX/etc/haproxy/haproxy.cfg"
    if [ "$SIMULASI" = "1" ]; then
        [ "${RIZKI18_CONFIG_VALID:-1}" = "1" ]
        return
    fi
    if [ -f "$xray_cfg" ] && command -v xray >/dev/null 2>&1; then
        xray run -test -config "$xray_cfg" >/dev/null 2>&1 || {
            gagal "Config Xray saat ini tidak valid ($xray_cfg). Perbaiki dulu (xray run -test -config $xray_cfg), lalu jalankan upgrade lagi. Belum ada yang diubah."
            return 1; }
    fi
    if [ -f "$hap_cfg" ] && command -v haproxy >/dev/null 2>&1; then
        haproxy -c -f "$hap_cfg" >/dev/null 2>&1 || {
            gagal "Config HAProxy saat ini tidak valid ($hap_cfg). Perbaiki dulu (haproxy -c -f $hap_cfg), lalu jalankan upgrade lagi. Belum ada yang diubah."
            return 1; }
    fi
    if command -v nginx >/dev/null 2>&1 && [ -d "$ROOT_PREFIX/etc/nginx" ]; then
        nginx -t >/dev/null 2>&1 || {
            gagal "Config nginx saat ini tidak valid. Perbaiki dulu (nginx -t), lalu jalankan upgrade lagi. Belum ada yang diubah."
            return 1; }
    fi
    return 0
}

service_ada() { systemctl cat "$1" >/dev/null 2>&1; }

# ============================================================
# PREFLIGHT: jalan SEBELUM sistem diubah (sebelum backup dan
# sebelum modul pertama). Gagal = berhenti, versi lama tetap jalan.
# Versi tujuan sudah diambil+terverifikasi sebelum ini.
# ============================================================
preflight() {
    local uid sisa_kb svc mati=""
    uid="${RIZKI18_UID_OVERRIDE:-$(id -u)}"
    if [ "$uid" -ne 0 ]; then
        gagal "Jalankan sebagai root. Masuk sebagai root (sudo -i), lalu jalankan upgrade lagi."
        return 1
    fi

    VERSI_ASAL=$(cat "$VERSION_FILE" 2>/dev/null || echo "-")
    if ! printf '%s' "$VERSI_ASAL" | grep -Eq '^[0-9]+\.[0-9]+$'; then
        gagal "Versi terpasang tidak terbaca dari $VERSION_FILE (isi: '$VERSI_ASAL'). Upgrade hanya untuk VPS yang sudah terinstall script ini; untuk install baru pakai install.sh. Belum ada yang diubah."
        return 1
    fi

    sisa_kb=$(df -Pk / | awk 'NR==2 {print $4}')
    if [ -n "$sisa_kb" ] && [ "$sisa_kb" -lt "$MIN_DISK_KB" ]; then
        gagal "Ruang disk tidak cukup untuk backup + modul upgrade: sisa $((sisa_kb/1024)) MB, butuh minimal $((MIN_DISK_KB/1024)) MB. Bebaskan disk dulu, lalu jalankan upgrade lagi. Belum ada yang diubah."
        return 1
    fi

    if [ "${RIZKI18_LEWATI_CEK_APT:-0}" != "1" ] && command -v fuser >/dev/null 2>&1; then
        if fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || fuser /var/lib/apt/lists/lock >/dev/null 2>&1; then
            gagal "apt/dpkg sedang dipakai proses lain (mungkin update otomatis). Tunggu beberapa menit sampai selesai, lalu jalankan upgrade lagi. Belum ada yang diubah."
            return 1
        fi
    fi

    cek_config_valid || return 1

    # Service inti yang sudah mati sebelum upgrade: peringatkan
    # jelas. Interaktif boleh lanjut dengan konfirmasi (mungkin
    # upgrade memang untuk memperbaikinya); non-interaktif berhenti.
    if [ "$SIMULASI" != "1" ] || [ "${RIZKI18_CEK_SERVICE:-0}" = "1" ]; then
        for svc in "${SERVICE_INTI[@]}"; do
            if service_ada "$svc" && ! systemctl is-active --quiet "$svc"; then
                mati="$mati $svc"
            fi
        done
    fi
    if [ -n "$mati" ]; then
        echo -e "${TGOLD}PERINGATAN: service berikut sudah tidak aktif sebelum upgrade:${NC}${BWHITE}$mati${NC}"
        catat "PERINGATAN preflight: service sudah mati sebelum upgrade:$mati"
        info "Upgrade bisa saja memperbaikinya, tapi bisa juga gagal di tengah. Periksa dulu: systemctl status$mati"
        if [ "${RIZKI18_LANJUT_SERVICE_MATI:-0}" = "1" ]; then
            info "Dilanjutkan atas konfirmasi (RIZKI18_LANJUT_SERVICE_MATI=1)."
        elif [ -t 0 ] && [ "$SIMULASI" != "1" ]; then
            local jawab_mati=""
            read -r -p "$(echo -e "${TBLUE}Tetap lanjutkan upgrade? [y/n]: ${NC}")" jawab_mati
            if [ "$jawab_mati" != "y" ] && [ "$jawab_mati" != "Y" ]; then
                info "Upgrade dibatalkan sebelum mengubah apa pun. Perbaiki service di atas dulu, lalu jalankan upgrade lagi."
                return 1
            fi
        else
            gagal "Upgrade non-interaktif dihentikan karena ada service mati sebelum upgrade:$mati. Perbaiki dulu, atau jalankan interaktif untuk mengonfirmasi lanjut. Belum ada yang diubah."
            return 1
        fi
    fi

    ok "Preflight lolos: versi $VERSI_ASAL -> $VERSI_TUJUAN, disk cukup, config valid."
    return 0
}

# ============================================================
# CHECKPOINT per modul + meta upgrade (versi asal/tujuan,
# file backup, jumlah akun awal). Resume hanya untuk versi
# tujuan yang sama; tujuan beda = checkpoint dibersihkan.
# ============================================================
META_FILE() { echo "$STATE_DIR/meta"; }

sudah_selesai() { [ -f "$STATE_DIR/$1.done" ]; }

tandai_selesai() {
    mkdir -p "$STATE_DIR" || return 1
    chmod 700 "$STATE_DIR" 2>/dev/null
    local tmp="$STATE_DIR/.$1.done.tmp"
    printf 'modul=%s\nversi_asal=%s\nversi_tujuan=%s\nwaktu=%s\n' \
        "$1" "$VERSI_ASAL" "$VERSI_TUJUAN" "$(date '+%Y-%m-%d %H:%M:%S')" > "$tmp" || return 1
    chmod 600 "$tmp" 2>/dev/null
    mv "$tmp" "$STATE_DIR/$1.done"
}

jumlah_selesai() {
    local n=0 nama
    for nama in "${MODUL[@]}"; do sudah_selesai "$nama" && n=$((n+1)); done
    echo "$n"
}

meta_baca() { # $1=kunci
    [ -f "$(META_FILE)" ] || return 1
    grep -E "^$1=" "$(META_FILE)" | head -n1 | cut -d= -f2-
}

meta_tulis() {
    mkdir -p "$STATE_DIR" || return 1
    chmod 700 "$STATE_DIR" 2>/dev/null
    local tmp="$STATE_DIR/.meta.tmp"
    {
        printf 'versi_asal=%s\n' "$VERSI_ASAL"
        printf 'versi_tujuan=%s\n' "$VERSI_TUJUAN"
        printf 'file_backup=%s\n' "$FILE_BACKUP_UPGRADE"
        printf 'akun_ssh_awal=%s\n' "$AKUN_SSH_AWAL"
        printf 'akun_xray_awal=%s\n' "$AKUN_XRAY_AWAL"
        printf 'waktu_mulai=%s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
    } > "$tmp" || return 1
    chmod 600 "$tmp" 2>/dev/null
    mv "$tmp" "$(META_FILE)"
}

bersihkan_state() {
    rm -f "$STATE_DIR"/*.done "$(META_FILE)" 2>/dev/null
}

# Deteksi upgrade sebagian. Mengembalikan 0 = boleh lanjut.
deteksi_resume() {
    local tujuan_lama selesai total pilihan
    tujuan_lama=$(meta_baca versi_tujuan || echo "")
    selesai=$(jumlah_selesai); total=${#MODUL[@]}

    if [ -n "$tujuan_lama" ] && [ "$tujuan_lama" != "$VERSI_TUJUAN" ]; then
        info "Checkpoint upgrade lama menuju versi $tujuan_lama ditemukan, tapi versi tujuan sekarang $VERSI_TUJUAN. Checkpoint lama dibersihkan; upgrade dimulai bersih agar tidak campur versi."
        bersihkan_state
        RESUME=0
        return 0
    fi

    if [ "$selesai" -eq 0 ] && [ -z "$tujuan_lama" ]; then
        RESUME=0
        return 0
    fi

    echo -e "${TGOLD}==================================================${NC}"
    echo -e "${TGOLD}  UPGRADE SEBELUMNYA BELUM SELESAI ($selesai/$total modul, tujuan $VERSI_TUJUAN)  ${NC}"
    echo -e "${TGOLD}==================================================${NC}"
    info "Modul yang sudah selesai akan dilewati, backup awal dipakai lagi."
    pilihan="${RIZKI18_RESUME:-}"
    if [ -z "$pilihan" ]; then
        if [ -t 0 ] && [ "$SIMULASI" != "1" ]; then
            read -r -p "$(echo -e "${TBLUE}[L]anjutkan / [U]lang dari awal / [B]atal? [L] ${NC}")" pilihan
        else
            pilihan="L"
        fi
    fi
    case "$pilihan" in
        [Uu]*|ulang)
            info "Memulai ulang dari awal: checkpoint dihapus, backup baru dibuat, semua modul dijalankan lagi."
            bersihkan_state
            RESUME=0 ;;
        [Bb]*|batal)
            info "Upgrade dibatalkan. Jalankan upgrade lagi bila ingin melanjutkan."
            return 1 ;;
        *)
            info "Melanjutkan upgrade dari modul yang belum selesai."
            RESUME=1
            # Pakai lagi backup + hitungan akun dari awal upgrade,
            # bukan keadaan setengah ter-upgrade sekarang.
            FILE_BACKUP_UPGRADE=$(meta_baca file_backup || echo "")
            AKUN_SSH_AWAL=$(meta_baca akun_ssh_awal || echo "")
            AKUN_XRAY_AWAL=$(meta_baca akun_xray_awal || echo "")
            VERSI_ASAL=$(meta_baca versi_asal || echo "$VERSI_ASAL") ;;
    esac
    return 0
}

# Verifikasi ringan sesudah modul jalan; checkpoint hanya
# ditulis bila ini lolos.
verifikasi_modul() {
    local nama="$1"
    [ "$SIMULASI" = "1" ] && return 0
    case "$nama" in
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
        (cd "$STAGING" && RIZKI18_UPGRADE=1 ./"$nama.sh" </dev/null) 2>&1 | tee -a "$LOG_FILE"
    else
        (cd "$STAGING" && RIZKI18_UPGRADE=1 ./"$nama.sh") 2>&1 | tee -a "$LOG_FILE"
    fi
    status=${PIPESTATUS[0]}
    if [ "$status" -ne 0 ] && [ "$nama" = "panel" ]; then
        # Panel opsional: kegagalannya tidak menggagalkan keseluruhan.
        gagal "Modul panel gagal (kode $status), dilewati. Panel bisa dipasang ulang dari menu [18] sesudah selesai."
        tandai_selesai "$nama"
        return 0
    fi
    if [ "$status" -ne 0 ]; then
        gagal "Modul $nama gagal (kode $status). Upgrade dihentikan di sini, data akun dikembalikan dari backup."
        info "Perbaiki penyebabnya, lalu jalankan upgrade lagi: modul yang sudah selesai dilewati dan upgrade dilanjutkan dari modul $nama."
        info "Log lengkap: $LOG_FILE"
        return 1
    fi
    if ! verifikasi_modul "$nama"; then
        gagal "Modul $nama selesai tapi verifikasi ringannya gagal (service/file hasil tidak ditemukan). Upgrade dihentikan di sini, data akun dikembalikan dari backup."
        info "Periksa log di $LOG_FILE, perbaiki penyebabnya, lalu jalankan upgrade lagi untuk melanjutkan dari modul $nama."
        return 1
    fi
    tandai_selesai "$nama"
    ok "Modul $nama berhasil diperbarui!"
    echo -e "${TLAV}--------------------------------------------------${NC}"
    [ "$SIMULASI" = "1" ] || sleep 3
    return 0
}

# ============================================================
# VERIFIKASI AKHIR: penanda versi hanya ditulis sesudah ini
# lolos. Gagal = upgrade dianggap gagal, checkpoint dipertahankan
# agar bisa dilanjutkan sesudah penyebabnya diperbaiki.
# ============================================================
verifikasi_akhir() {
    local selesai total svc ssh_kini xray_kini
    selesai=$(jumlah_selesai); total=${#MODUL[@]}
    if [ "$selesai" -ne "$total" ]; then
        gagal "Verifikasi akhir gagal: baru $selesai dari $total modul selesai. Penanda versi tidak diubah; jalankan upgrade lagi untuk melanjutkan."
        return 1
    fi
    cek_config_valid || {
        gagal "Verifikasi akhir gagal: config tidak valid. Penanda versi tidak diubah; perbaiki config lalu jalankan upgrade lagi untuk melanjutkan."
        return 1; }
    if [ "$SIMULASI" != "1" ] || [ "${RIZKI18_CEK_SERVICE:-0}" = "1" ]; then
        for svc in "${SERVICE_INTI[@]}"; do
            if service_ada "$svc" && ! systemctl is-active --quiet "$svc"; then
                gagal "Verifikasi akhir gagal: service $svc tidak aktif. Periksa: systemctl status $svc dan log $LOG_FILE. Penanda versi tidak diubah; jalankan upgrade lagi untuk melanjutkan."
                return 1
            fi
        done
    fi
    ssh_kini=$(hitung_akun_ssh); xray_kini=$(hitung_akun_xray)
    if [ -n "$AKUN_SSH_AWAL" ] && [ "$ssh_kini" -ne "$AKUN_SSH_AWAL" ]; then
        gagal "Verifikasi akhir gagal: jumlah akun SSH berubah ($AKUN_SSH_AWAL -> $ssh_kini). Penanda versi tidak diubah. Backup awal tetap ada di $FILE_BACKUP_UPGRADE; periksa lalu jalankan upgrade lagi untuk melanjutkan."
        return 1
    fi
    if [ -n "$AKUN_XRAY_AWAL" ] && [ "$xray_kini" -ne "$AKUN_XRAY_AWAL" ]; then
        gagal "Verifikasi akhir gagal: jumlah client Xray berubah ($AKUN_XRAY_AWAL -> $xray_kini). Penanda versi tidak diubah. Backup awal tetap ada di $FILE_BACKUP_UPGRADE; periksa lalu jalankan upgrade lagi untuk melanjutkan."
        return 1
    fi
    ok "Verifikasi akhir lolos: service aktif, config valid, akun SSH $ssh_kini dan client Xray $xray_kini sama seperti sebelum upgrade."
    return 0
}


# ============================================================
# BACKUP & RESTORE OTOMATIS (dipertahankan dari versi semula)
# Backup data akun/konfigurasi sebelum modul pertama jalan,
# restore data saja (bukan file program) sesudah upgrade
# selesai atau gagal di tengah. Simpan 3 backup terbaru.
# Format arsip sama dengan menu [12] Backup/Restore.
# ============================================================
BACKUP_UPGRADE_DIR="${RIZKI18_BACKUP_DIR:-/root/backup}"
FILE_BACKUP_UPGRADE=""
RESTORE_SELESAI=0

buat_backup_otomatis() {
    local tanggal kandidat=() ada=() p d
    tanggal=$(date +%Y-%m-%d_%H-%M-%S)
    mkdir -p "$BACKUP_UPGRADE_DIR" || return 1
    chmod 700 "$BACKUP_UPGRADE_DIR" 2>/dev/null
    FILE_BACKUP_UPGRADE="$BACKUP_UPGRADE_DIR/backup_upgrade_${tanggal}.tar.gz"
    kandidat=(
        etc/passwd etc/shadow etc/group etc/gshadow
        etc/ssh_expired.db etc/ssh_max_login.db
        etc/ssh_locked.db etc/ssh_trial.db
        etc/ssh_strikes.db etc/ssh_penalty.db
        etc/vmess_max_login.db etc/vless_max_login.db
        etc/trojan_max_login.db
        etc/xray_penalty.db etc/xray_strikes.db etc/xray_penalty
        etc/xray usr/local/etc/xray/config.json
        etc/domain-vps.conf root/.domain_profiles
        etc/vps-ssl etc/slowdns etc/dropbear
        etc/systemd/system/slowdns.service
        usr/local/bin/slowdns usr/bin/slowdns
        etc/issue.net etc/backup.conf
        etc/haproxy/haproxy.cfg etc/nginx/sites-available/kamuflase
        usr/bin/udp/config.json etc/fail2ban/jail.local
        etc/iptables/rules.v4 etc/iptables/rules.v6
    )
    for d in /root/.acme.sh/*_ecc; do
        [ -d "$d" ] && kandidat+=("${d#/}")
    done
    [ -f /root/.acme.sh/account.conf ] && kandidat+=("root/.acme.sh/account.conf")
    for p in "${kandidat[@]}"; do
        [ -e "/$p" ] && ada+=("$p")
    done
    if [ ${#ada[@]} -eq 0 ]; then
        echo -e "${BRED}[x] Tidak ada data yang bisa dibackup.${NC}"
        return 1
    fi
    echo -e "${TGOLD}>>> Membuat backup otomatis sebelum upgrade${NC}"
    if ! (umask 077; tar -czf "$FILE_BACKUP_UPGRADE.tmp" -C / "${ada[@]}" 2>/dev/null); then
        echo -e "${BRED}[x] Gagal membuat backup otomatis.${NC}"
        rm -f "$FILE_BACKUP_UPGRADE.tmp"
        FILE_BACKUP_UPGRADE=""
        return 1
    fi
    chmod 600 "$FILE_BACKUP_UPGRADE.tmp" 2>/dev/null
    # Verifikasi arsip bisa dibaca dan berisi data akun.
    # Daftar isi ditangkap dulu, JANGAN tar | grep -qx: grep berhenti
    # di baris pertama, tar kena SIGPIPE, dan pipefail membuat
    # verifikasi gagal palsu saat arsip besar (terbukti di VPS test).
    local daftar_isi=""
    daftar_isi=$(tar -tzf "$FILE_BACKUP_UPGRADE.tmp" 2>/dev/null) || daftar_isi=""
    if [ ! -s "$FILE_BACKUP_UPGRADE.tmp" ] || ! printf '%s\n' "$daftar_isi" | grep -qx "etc/passwd"; then
        echo -e "${BRED}[x] Backup otomatis tidak terverifikasi.${NC}"
        rm -f "$FILE_BACKUP_UPGRADE.tmp"
        FILE_BACKUP_UPGRADE=""
        return 1
    fi
    mv "$FILE_BACKUP_UPGRADE.tmp" "$FILE_BACKUP_UPGRADE" || return 1
    echo -e "${BGREEN}[OK] Backup otomatis tersimpan:${NC}"
    echo -e "${BWHITE}$FILE_BACKUP_UPGRADE${NC}"
    return 0
}

restore_backup_otomatis() {
    local staging user pass uid gid info home shell
    [ "$RESTORE_SELESAI" = "1" ] && return 0
    if [ -z "$FILE_BACKUP_UPGRADE" ] || [ ! -f "$FILE_BACKUP_UPGRADE" ]; then
        echo -e "${BRED}[x] File backup otomatis tidak ditemukan.${NC}"
        return 1
    fi
    staging=$(mktemp -d) || return 1
    echo -e "${TGOLD}>>> Mengembalikan data akun dari backup otomatis${NC}"
    if ! tar -xzf "$FILE_BACKUP_UPGRADE" -C "$staging" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka backup otomatis.${NC}"
        echo -e "${TLAV}File backup tetap ada di:${NC}"
        echo -e "${BWHITE}$FILE_BACKUP_UPGRADE${NC}"
        rm -rf "$staging"
        return 1
    fi
    # Database batas login & masa aktif
    cp -a "$staging"/etc/*.db /etc/ 2>/dev/null
    # Akun & konfigurasi Xray
    if [ -d "$staging/etc/xray" ]; then
        mkdir -p /etc/xray
        cp -a "$staging/etc/xray/." /etc/xray/ 2>/dev/null
    fi
    if [ -f "$staging/usr/local/etc/xray/config.json" ]; then
        mkdir -p /usr/local/etc/xray
        cp -a "$staging/usr/local/etc/xray/config.json" /usr/local/etc/xray/config.json
    fi
    # Domain, sertifikat, SlowDNS, banner, pengaturan backup
    [ -f "$staging/etc/domain-vps.conf" ] && cp -a "$staging/etc/domain-vps.conf" /etc/domain-vps.conf
    if [ -d "$staging/root/.domain_profiles" ]; then
        mkdir -p /root/.domain_profiles
        cp -a "$staging/root/.domain_profiles/." /root/.domain_profiles/ 2>/dev/null
        chmod 700 /root/.domain_profiles 2>/dev/null
    fi
    if [ -d "$staging/etc/vps-ssl" ]; then
        mkdir -p /etc/vps-ssl
        cp -a "$staging/etc/vps-ssl/." /etc/vps-ssl/ 2>/dev/null
    fi
    if [ -d "$staging/root/.acme.sh" ]; then
        mkdir -p /root/.acme.sh
        cp -a "$staging/root/.acme.sh/." /root/.acme.sh/ 2>/dev/null
    fi
    if [ -d "$staging/etc/slowdns" ]; then
        mkdir -p /etc/slowdns
        cp -a "$staging/etc/slowdns/." /etc/slowdns/ 2>/dev/null
        [ -f /etc/slowdns/privkey ] && chmod 600 /etc/slowdns/privkey
        id slowdns >/dev/null 2>&1 && chown slowdns:slowdns /etc/slowdns/privkey 2>/dev/null
    fi
    # Domain cadangan dari susunan lama, hanya bila domain baru kosong.
    if [ ! -s /etc/slowdns/domain ] && [ -s "$staging/etc/slowdns-r18/domain" ]; then
        mkdir -p /etc/slowdns
        cp -a "$staging/etc/slowdns-r18/domain" /etc/slowdns/domain
    fi
    [ -f "$staging/etc/systemd/system/slowdns.service" ] && \
        cp -a "$staging/etc/systemd/system/slowdns.service" "/etc/systemd/system/slowdns.service"
    [ -f "$staging/usr/local/bin/slowdns" ] && install -m 755 "$staging/usr/local/bin/slowdns" "/usr/local/bin/slowdns"
    [ -f "$staging/usr/bin/slowdns" ] && install -m 755 "$staging/usr/bin/slowdns" /usr/bin/slowdns
    [ -f "$staging/etc/issue.net" ] && cp -a "$staging/etc/issue.net" /etc/issue.net
    [ -f "$staging/etc/backup.conf" ] && cp -a "$staging/etc/backup.conf" /etc/backup.conf && chmod 600 /etc/backup.conf
    if [ -d "$staging/etc/dropbear" ]; then
        mkdir -p /etc/dropbear
        cp -a "$staging/etc/dropbear/." /etc/dropbear/ 2>/dev/null
        chmod 600 /etc/dropbear/dropbear_*_host_key 2>/dev/null
    fi
    # haproxy.cfg TIDAK direstore: modul haproxy baru saja menulisnya,
    # restore versi lama akan membatalkan routing baru (mis. ntls
    # port 80 di 2.40 tidak pernah terpasang lewat upgrade).
    # Config lama tetap ada di file backup upgrade bila dibutuhkan.
    [ -f "$staging/etc/nginx/sites-available/kamuflase" ] && mkdir -p /etc/nginx/sites-available && cp -a "$staging/etc/nginx/sites-available/kamuflase" /etc/nginx/sites-available/kamuflase
    [ -f "$staging/usr/bin/udp/config.json" ] && mkdir -p /usr/bin/udp && cp -a "$staging/usr/bin/udp/config.json" /usr/bin/udp/config.json && chmod 600 /usr/bin/udp/config.json
    [ -f "$staging/etc/fail2ban/jail.local" ] && mkdir -p /etc/fail2ban && cp -a "$staging/etc/fail2ban/jail.local" /etc/fail2ban/jail.local
    [ -f "$staging/etc/iptables/rules.v4" ] && mkdir -p /etc/iptables && cp -a "$staging/etc/iptables/rules.v4" /etc/iptables/rules.v4
    [ -f "$staging/etc/iptables/rules.v6" ] && mkdir -p /etc/iptables && cp -a "$staging/etc/iptables/rules.v6" /etc/iptables/rules.v6
    if [ -d "$staging/etc/xray_penalty" ]; then
        mkdir -p /etc/xray_penalty
        cp -a "$staging/etc/xray_penalty/." /etc/xray_penalty/ 2>/dev/null
        chmod 700 /etc/xray_penalty 2>/dev/null
    fi
    chmod 600 /etc/vps-ssl/private.key /etc/vps-ssl/haproxy.pem /usr/local/etc/xray/config.json 2>/dev/null
    # Akun SSH: gabungkan yang hilang, jangan timpa akun sistem
    if [ -f "$staging/etc/passwd" ]; then
        while IFS=: read -r user pass uid gid info home shell; do
            if [ "$uid" -ge 1000 ] 2>/dev/null && [ "$user" != "nobody" ]; then
                if ! grep -q "^${user}:" /etc/passwd; then
                    grep "^${user}:" "$staging/etc/passwd" >> /etc/passwd
                    grep "^${user}:" "$staging/etc/shadow" >> /etc/shadow 2>/dev/null
                    grep "^${user}:" "$staging/etc/group" >> /etc/group 2>/dev/null
                    grep "^${user}:" "$staging/etc/gshadow" >> /etc/gshadow 2>/dev/null
                    if [ ! -d "$home" ]; then
                        mkdir -p "$home"
                        cp -a /etc/skel/. "$home/" 2>/dev/null
                        chown -R "$uid:$gid" "$home" 2>/dev/null
                    fi
                else
                    # Akun sudah ada: password dari backup yang berlaku.
                    grep -v "^${user}:" /etc/shadow > "$staging/shadow.baru" 2>/dev/null
                    grep "^${user}:" "$staging/etc/shadow" >> "$staging/shadow.baru" 2>/dev/null
                    cat "$staging/shadow.baru" > /etc/shadow
                fi
            fi
        done < "$staging/etc/passwd"
    fi
    chmod 600 /etc/shadow /etc/gshadow 2>/dev/null
    rm -rf "$staging"
    # Config hasil restore adalah versi sebelum upgrade: naikkan
    # ke tahap 4 (API/tag/HTTPUpgrade/XHTTP) sebelum direstart,
    # akun di dalamnya dipertahankan migrasi. Migrasi yang sama
    # membuang inbound + sisa Hysteria2 versi lama (db, menu
    # add-hysteria, timer trial, firewall khusus UDP 443) agar
    # upgrade dari versi 2.0-2.2 bersih; UDP 443 kembali ikut
    # redirect UDP Custom seperti sebelum Hysteria2.
    local migrasi_gagal=0
    if [ -x /usr/local/bin/xray-migrasi.sh ]; then
        /usr/local/bin/xray-migrasi.sh --tanpa-restart || migrasi_gagal=1
    fi
    # Layanan membaca ulang data yang dikembalikan
    systemctl daemon-reload 2>/dev/null
    systemctl restart xray 2>/dev/null
    systemctl reload haproxy 2>/dev/null || systemctl restart haproxy 2>/dev/null
    systemctl restart nginx dropbear udp-custom 2>/dev/null
    [ -f /etc/systemd/system/slowdns.service ] && systemctl restart slowdns 2>/dev/null
    RESTORE_SELESAI=1
    if [ "$migrasi_gagal" = "1" ]; then
        echo -e "${BRED}[x] Migrasi config tahap 4 gagal; data akun tetap dikembalikan dan layanan direstart dengan config lama.${NC}"
        echo -e "${TLAV}File backup tetap disimpan di:${NC}"
        echo -e "${BWHITE}$FILE_BACKUP_UPGRADE${NC}"
        return 1
    fi
    echo -e "${BGREEN}[OK] Data akun berhasil dikembalikan.${NC}"
    echo -e "${TLAV}File backup tetap disimpan di:${NC}"
    echo -e "${BWHITE}$FILE_BACKUP_UPGRADE${NC}"
    return 0
}

rapikan_backup_upgrade() {
    # Simpan 3 backup upgrade terbaru, yang lebih lama dihapus.
    # Backup manual menu [12] tidak disentuh.
    local daftar=() i
    mapfile -t daftar < <(ls -1t "$BACKUP_UPGRADE_DIR"/backup_upgrade_*.tar.gz 2>/dev/null)
    for ((i = 3; i < ${#daftar[@]}; i++)); do
        rm -f "${daftar[$i]}"
    done
}


gagal_upgrade() {
    # Hanya restore bila backup awal memang sudah dibuat;
    # kegagalan preflight/unduh awal tidak mengubah apa pun.
    if [ -n "$FILE_BACKUP_UPGRADE" ] && [ -f "$FILE_BACKUP_UPGRADE" ]; then
        echo -e "${BRED}[x] Upgrade gagal. Mengembalikan data akun...${NC}"
        catat "[x] Upgrade gagal; mengembalikan data akun dari backup awal."
        if [ "$SIMULASI" = "1" ]; then
            RESTORE_SELESAI=1
        else
            restore_backup_otomatis
            rapikan_backup_upgrade
        fi
    fi
    echo -e "${TLAV}Penanda versi tidak diubah. Checkpoint dipertahankan: jalankan upgrade lagi untuk melanjutkan dari modul yang gagal.${NC}"
    catat "Upgrade berhenti; checkpoint dipertahankan untuk resume. Log: $LOG_FILE"
    exit 1
}

# Ambil + verifikasi versi tujuan dan manifest sebelum apa pun
# diubah; ini juga cek konektivitas GitHub di preflight.
ambil_versi_tujuan() {
    if [ "$SIMULASI" = "1" ]; then
        VERSI_TUJUAN="${RIZKI18_VERSI_TUJUAN:-2.39}"
        return 0
    fi
    if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS" "$MANIFEST_URL" 2>/dev/null \
        && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/versi.txt" "$VERSI_URL" 2>/dev/null \
        && grep " versi.txt$" "$STAGING/SHA256SUMS" | sed "s| versi.txt$| $STAGING/versi.txt|" | sha256sum -c - >/dev/null 2>&1 \
        && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
        VERSI_TUJUAN=$(cat "$STAGING/versi.txt")
        return 0
    fi
    gagal "Tidak bisa mengambil/memverifikasi versi terbaru dari GitHub. Periksa koneksi internet/DNS VPS, lalu jalankan upgrade lagi. Belum ada yang diubah."
    return 1
}

siapkan_modul() {
    local nama input_password="$1"
    if [ "$SIMULASI" = "1" ]; then
        STAGING="${RIZKI18_MODUL_DIR:?RIZKI18_MODUL_DIR wajib diisi saat simulasi}"
        for nama in "${MODUL[@]}"; do
            if [ ! -f "$STAGING/$nama.sh" ] || ! bash -n "$STAGING/$nama.sh"; then
                gagal "Modul simulasi $nama tidak ada/rusak. Upgrade dihentikan!"
                return 1
            fi
            chmod +x "$STAGING/$nama.sh"
        done
        ok "Semua modul simulasi siap."
        return 0
    fi
    # Unduh + verifikasi semua modul dulu: kegagalan di sini
    # terjadi sebelum modul pertama jalan.
    info "Mengunduh dan memverifikasi semua modul..."
    for nama in "${MODUL[@]}"; do
        if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/$nama.enc" "$BASE_URL/$nama.enc"; then
            gagal "Gagal mengunduh modul $nama. Periksa koneksi GitHub, lalu jalankan upgrade lagi untuk melanjutkan."
            return 1
        fi
        if ! grep " modul/$nama.enc$" "$STAGING/SHA256SUMS" | sed "s| modul/$nama.enc$| $STAGING/$nama.enc|" | sha256sum -c - >/dev/null 2>&1; then
            gagal "Verifikasi SHA256 modul $nama gagal. Upgrade dihentikan demi keamanan; coba lagi beberapa saat, atau hubungi admin bila terus gagal."
            return 1
        fi
        # Password lewat fd, tidak tampil di daftar proses (ps aux).
        if ! base64 -d "$STAGING/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass fd:3 -out "$STAGING/$nama.sh" 3<<<"$input_password" 2>/dev/null; then
            gagal "Gagal membuka modul $nama. Upgrade dihentikan!"
            return 1
        fi
        if ! bash -n "$STAGING/$nama.sh"; then
            gagal "Modul $nama rusak. Upgrade dihentikan!"
            return 1
        fi
        chmod +x "$STAGING/$nama.sh"
    done
    ok "Semua modul terverifikasi."
    echo ""
    return 0
}

main() {
    # Kunci anti-jalan-bersamaan: install/upgrade tidak boleh
    # jalan dua sekaligus. Kunci lepas sendiri saat selesai.
    mkdir -p "$(dirname "$LOCK_FILE")" 2>/dev/null
    exec 8>"$LOCK_FILE"
    if ! flock -n 8; then
        gagal "Proses install/upgrade lain sedang berjalan. Tunggu sampai selesai, lalu coba lagi."
        return 1
    fi

    STAGING=$(mktemp -d)
    # Saat simulasi STAGING menunjuk folder modul palsu milik
    # pengujian; jangan dihapus.
    trap 'if [ "$SIMULASI" != "1" ]; then rm -rf "$STAGING"; fi' EXIT

    ambil_versi_tujuan || return 1
    # Log per versi tujuan, agar gampang dikirim saat komplain.
    if [ -z "${RIZKI18_LOG_FILE:-}" ]; then
        LOG_FILE="$LOG_DIR/rizki18-upgrade-$VERSI_TUJUAN.log"
    fi
    catat "=== Upgrade Rizki18 dimulai: tujuan $VERSI_TUJUAN ==="

    preflight || return 1
    deteksi_resume || return 1

    [ -t 1 ] && [ "$SIMULASI" != "1" ] && clear
    echo -e "${TPINK}==================================================${NC}"
    echo -e "${BWHITE}         UPGRADE SCRIPT - RIZKI18 PROJECT         ${NC}"
    echo -e "${TGOLD}             >>> CIANJUR PRIDE <<<                ${NC}"
    echo -e "${TBLUE}==================================================${NC}"
    echo ""
    echo -e "${TGOLD}PERINGATAN:${NC} ${TLAV}Upgrade akan memperbarui script.${NC}"
    echo -e "${TLAV}Akun SSH dan Xray berisiko terhapus.${NC}"
    echo -e "${TLAV}Backup akun dulu lewat menu [12] Backup/Restore${NC}"
    echo -e "${TLAV}sebelum melanjutkan.${NC}"
    echo -e "${TLAV}Upgrade juga membuat backup otomatis sebelum mulai${NC}"
    echo -e "${TLAV}dan mengembalikan data akun sesudah selesai.${NC}"
    echo ""
    echo -e "${TLAV}Versi terpasang : ${NC}${TGOLD}$VERSI_ASAL${NC}"
    echo -e "${TLAV}Versi terbaru   : ${NC}${TGOLD}$VERSI_TUJUAN${NC}"
    if [ "$VERSI_ASAL" = "$VERSI_TUJUAN" ] && [ "$RESUME" != "1" ]; then
        echo -e "${TGOLD}Script sudah versi terbaru. Upgrade tidak diperlukan.${NC}"
        echo ""
    fi

    local input_password=""
    if [ "$SIMULASI" != "1" ]; then
        local jawab=""
        read -r -p "$(echo -e "${TBLUE}Lanjutkan upgrade? [y/n]: ${NC}")" jawab
        if [ "$jawab" != "y" ] && [ "$jawab" != "Y" ]; then
            info "Upgrade dibatalkan."
            return 0
        fi
        echo ""
        echo -e "${TLAV}Password sama dengan password installer.${NC}"
        echo -e "${TLAV}Jika lupa, tanyakan langsung kepada admin/kreator:${NC}"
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
        ok "Password Diterima! Memulai upgrade..."
        sleep 2
        [ -t 1 ] && clear
    fi

    # Terputus di tengah (Ctrl+C / terminal mati): data tetap
    # dikembalikan, checkpoint dipertahankan untuk resume.
    trap 'echo ""; gagal_upgrade' INT TERM HUP

    # Backup awal hanya dibuat sekali. Saat resume, backup awal
    # dipakai lagi agar data yang direstore adalah data sebelum
    # upgrade, bukan keadaan setengah ter-upgrade.
    if [ "$RESUME" = "1" ] && [ -n "$FILE_BACKUP_UPGRADE" ] && [ -f "$FILE_BACKUP_UPGRADE" ]; then
        info "Resume: memakai backup awal $FILE_BACKUP_UPGRADE"
        RESTORE_SELESAI=0
    else
        AKUN_SSH_AWAL=$(hitung_akun_ssh)
        AKUN_XRAY_AWAL=$(hitung_akun_xray)
        if [ "$SIMULASI" = "1" ]; then
            mkdir -p "$BACKUP_UPGRADE_DIR"
            chmod 700 "$BACKUP_UPGRADE_DIR" 2>/dev/null
            FILE_BACKUP_UPGRADE="$BACKUP_UPGRADE_DIR/backup_upgrade_simulasi.tar.gz"
            (umask 077; echo "backup simulasi" > "$FILE_BACKUP_UPGRADE")
            chmod 600 "$FILE_BACKUP_UPGRADE" 2>/dev/null
            ok "Backup otomatis tersimpan: $FILE_BACKUP_UPGRADE"
        elif ! buat_backup_otomatis; then
            gagal "Upgrade dihentikan demi keamanan data akun. Belum ada modul yang dijalankan."
            return 1
        fi
        meta_tulis
        echo ""
    fi

    siapkan_modul "$input_password" || gagal_upgrade
    input_password=""

    # Semua modul kecuali acme, agar sertifikat tidak disentuh.
    local nama
    for nama in "${MODUL[@]}"; do
        jalankan_modul "$nama" || gagal_upgrade
    done

    # --- Alat SlowDNS (installer /usr/bin/slowdns) ---
    if sudah_selesai "slowdns-alat"; then
        info "Alat SlowDNS sudah diperbarui sebelumnya, dilewati (resume)."
    elif [ "$SIMULASI" = "1" ]; then
        tandai_selesai "slowdns-alat"
        ok "Alat SlowDNS diperbarui (simulasi)."
    else
        echo -e "${TGOLD}>>> Memperbarui alat SlowDNS${NC}"
        catat ">>> Memperbarui alat SlowDNS"
        if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/slowdns.sh" "$SLOWDNS_URL" \
            && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS.slowdns" "$SLOWDNS_SUMS_URL" \
            && grep " slowdns.sh$" "$STAGING/SHA256SUMS.slowdns" | sed "s| slowdns.sh$| $STAGING/slowdns.sh|" | sha256sum -c - >/dev/null 2>&1 \
            && bash -n "$STAGING/slowdns.sh"; then
            install -m 755 "$STAGING/slowdns.sh" /usr/bin/slowdns
            tandai_selesai "slowdns-alat"
            ok "Alat SlowDNS diperbarui."
        else
            gagal "Gagal mengunduh/memverifikasi alat SlowDNS. Periksa koneksi GitHub, lalu jalankan upgrade lagi untuk melanjutkan dari langkah ini."
            gagal_upgrade
        fi
    fi

    # Kembalikan data akun, file program tetap versi baru.
    echo ""
    if [ "$SIMULASI" = "1" ]; then
        RESTORE_SELESAI=1
        ok "Data akun berhasil dikembalikan (simulasi)."
    elif ! restore_backup_otomatis; then
        rapikan_backup_upgrade
        gagal "Restore data gagal. Penanda versi tidak diubah."
        info "Restore manual lewat menu [12] Backup/Restore dari file di atas, lalu jalankan upgrade lagi untuk melanjutkan."
        return 1
    else
        rapikan_backup_upgrade
    fi

    # Server SlowDNS pasangan terbaru bila sudah terpasang
    # (domain NS ada); domain dan key dipertahankan slowdns.sh.
    # Tanpa domain berarti belum dipasang: lewati.
    if sudah_selesai "slowdns-server"; then
        info "Server SlowDNS sudah diperbarui sebelumnya, dilewati (resume)."
    elif [ "$SIMULASI" = "1" ]; then
        tandai_selesai "slowdns-server"
        ok "Server SlowDNS diperbarui (simulasi)."
    elif [ -s /etc/slowdns/domain ]; then
        echo ""
        echo -e "${TGOLD}>>> Memasang server SlowDNS versi terbaru${NC}"
        catat ">>> Memasang server SlowDNS versi terbaru"
        # Restore ulang harus sungguhan bila langkah ini
        # gagal/terputus, agar binary/unit lama kembali jalan.
        RESTORE_SELESAI=0
        if /usr/bin/slowdns install </dev/null 2>&1 | tee -a "$LOG_FILE"; then
            RESTORE_SELESAI=1
            tandai_selesai "slowdns-server"
            ok "Server SlowDNS diperbarui."
        else
            gagal "Gagal memasang server SlowDNS versi terbaru. Jalankan upgrade lagi untuk melanjutkan dari langkah ini."
            gagal_upgrade
        fi
    else
        tandai_selesai "slowdns-server"
    fi

    # Verifikasi akhir dulu; penanda versi ditulis paling akhir.
    if ! verifikasi_akhir; then
        trap - INT TERM HUP
        info "Checkpoint dipertahankan. Perbaiki penyebabnya, lalu jalankan upgrade lagi untuk melanjutkan. Log: $LOG_FILE"
        return 1
    fi
    trap - INT TERM HUP

    if [ "$SIMULASI" = "1" ]; then
        mkdir -p "$(dirname "$VERSION_FILE")"
        printf '%s\n' "$VERSI_TUJUAN" > "$VERSION_FILE"
        chmod 644 "$VERSION_FILE"
    elif [ -s "$STAGING/versi.txt" ] && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
        install -m 644 "$STAGING/versi.txt" "$VERSION_FILE"
    else
        gagal "Penanda versi tidak terverifikasi. Penanda versi tidak diubah; jalankan upgrade lagi untuk melanjutkan dari langkah akhir ini."
        return 1
    fi

    # Upgrade tuntas: checkpoint dibersihkan.
    bersihkan_state
    trap - EXIT
    [ "$SIMULASI" = "1" ] || rm -rf "$STAGING"
    catat "=== Upgrade selesai: $VERSI_ASAL -> $VERSI_TUJUAN ==="

    echo ""
    echo -e "${TPINK}==================================================${NC}"
    echo -e "${BGREEN}  *** UPGRADE SCRIPT BERHASIL SELESAI! *** ${NC}"
    echo -e "${BWHITE} Versi terpasang sekarang: $(cat "$VERSION_FILE" 2>/dev/null) ${NC}"
    echo -e "${TBLUE}==================================================${NC}"
    if [ "$SIMULASI" = "1" ] || [ ! -t 0 ]; then
        return 0
    fi
    read -r -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk kembali ke menu...${NC}")" _
    menu
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    main "$@"
fi
