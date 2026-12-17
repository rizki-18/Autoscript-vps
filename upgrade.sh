#!/bin/bash
# ============================================================
#  UPGRADE SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
# ============================================================

BASE_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/modul"
VERSI_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/versi.txt"
SLOWDNS_URL="https://raw.githubusercontent.com/rizki-18/slowdns/main/slowdns.sh"

TPINK="\033[1;38;2;255;105;180m"
TLAV="\033[1;38;2;195;150;255m"
TGOLD="\033[1;38;2;255;200;0m"
TBLUE="\033[1;38;2;120;180;255m"
BWHITE="\033[1;37m"
BGREEN="\033[1;32m"
BRED="\033[1;31m"
NC="\033[0m"

if [ "$(id -u)" -ne 0 ]; then
    echo -e "${BRED}[x] Jalankan sebagai root.${NC}"
    exit 1
fi

clear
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
versi_terpasang=$(cat /etc/rizki18-versi 2>/dev/null || echo "-")
versi_terbaru=$(curl -fsSL --connect-timeout 15 --retry 3 "$VERSI_URL" 2>/dev/null || echo "-")
echo -e "${TLAV}Versi terpasang : ${NC}${TGOLD}$versi_terpasang${NC}"
echo -e "${TLAV}Versi terbaru   : ${NC}${TGOLD}$versi_terbaru${NC}"
if [ "$versi_terpasang" = "$versi_terbaru" ] && [ "$versi_terbaru" != "-" ]; then
    echo -e "${TGOLD}Script sudah versi terbaru. Upgrade tidak diperlukan.${NC}"
    echo ""
fi
read -p "$(echo -e "${TBLUE}Lanjutkan upgrade? [y/n]: ${NC}")" jawab
if [ "$jawab" != "y" ] && [ "$jawab" != "Y" ]; then
    echo -e "${TLAV}Upgrade dibatalkan.${NC}"
    exit 0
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
sidik_jari=$(printf '%s' "$input_password" | sha256sum | cut -d' ' -f1)
if [ "$sidik_jari" != "afbb8ed951afd2149841a6c17c65e5f816633f6d8ba1a9fc975482f1c8243954" ]; then
    echo -e "${BRED}[x] Akses Ditolak! Password yang Anda masukkan salah.${NC}"
    echo -e "${TLAV}Untuk info password, tanyakan langsung kepada admin/kreator lewat WhatsApp/Telegram di atas.${NC}"
    exit 1
fi
echo -e "${BGREEN}[OK] Password Diterima! Memulai upgrade...${NC}"
sleep 2
clear

# ============================================================
# BACKUP & RESTORE OTOMATIS
# Backup data akun/konfigurasi sebelum modul pertama jalan,
# restore data saja (bukan file program) sesudah upgrade
# selesai atau gagal di tengah. Simpan 3 backup terbaru.
# Format arsip sama dengan menu [12] Backup/Restore.
# ============================================================
BACKUP_UPGRADE_DIR="/root/backup"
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
        etc/vmess_max_login.db etc/vless_max_login.db
        etc/trojan_max_login.db
        etc/xray usr/local/etc/xray/config.json
        etc/domain-vps.conf root/.domain_profiles
        etc/vps-ssl etc/slowdns
        etc/systemd/system/slowdns.service
        etc/issue.net etc/backup.conf
    )
    for d in /root/.acme.sh/*_ecc; do
        [ -d "$d" ] && kandidat+=("${d#/}")
    done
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
    # Verifikasi arsip bisa dibaca dan berisi data akun
    if [ ! -s "$FILE_BACKUP_UPGRADE.tmp" ] || ! tar -tzf "$FILE_BACKUP_UPGRADE.tmp" 2>/dev/null | grep -qx "etc/passwd"; then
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
        [ -f /etc/slowdns/server.key ] && chmod 600 /etc/slowdns/server.key
        id slowdns >/dev/null 2>&1 && chown slowdns:slowdns /etc/slowdns/server.key 2>/dev/null
    fi
    [ -f "$staging/etc/systemd/system/slowdns.service" ] && \
        cp -a "$staging/etc/systemd/system/slowdns.service" /etc/systemd/system/slowdns.service
    [ -f "$staging/etc/issue.net" ] && cp -a "$staging/etc/issue.net" /etc/issue.net
    [ -f "$staging/etc/backup.conf" ] && cp -a "$staging/etc/backup.conf" /etc/backup.conf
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
                elif ! grep -q "^${user}:" /etc/shadow; then
                    grep "^${user}:" "$staging/etc/shadow" >> /etc/shadow 2>/dev/null
                fi
            fi
        done < "$staging/etc/passwd"
    fi
    chmod 600 /etc/shadow /etc/gshadow 2>/dev/null
    rm -rf "$staging"
    # Layanan membaca ulang data yang dikembalikan
    systemctl daemon-reload 2>/dev/null
    systemctl restart xray 2>/dev/null
    systemctl reload haproxy 2>/dev/null || systemctl restart haproxy 2>/dev/null
    if systemctl is-enabled slowdns >/dev/null 2>&1; then
        systemctl restart slowdns 2>/dev/null
    fi
    RESTORE_SELESAI=1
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
    echo -e "${BRED}[x] Upgrade gagal. Mengembalikan data akun...${NC}"
    restore_backup_otomatis
    rapikan_backup_upgrade
    echo -e "${TLAV}Versi script tidak diubah. Periksa penyebabnya lalu coba lagi.${NC}"
    exit 1
}

# Terputus di tengah (Ctrl+C / terminal mati): data tetap dikembalikan
trap 'echo ""; gagal_upgrade' INT TERM

if ! buat_backup_otomatis; then
    echo -e "${BRED}[x] Upgrade dihentikan demi keamanan data akun.${NC}"
    exit 1
fi
echo ""

run_module() {
    local nama="$1"
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    local tmp
    tmp=$(mktemp -d)
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$tmp/$nama.enc" "$BASE_URL/$nama.enc"; then
        echo -e "${BRED}[x] Gagal mengunduh modul $nama. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; return 1
    fi
    if ! base64 -d "$tmp/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass "pass:$input_password" -out "$tmp/$nama.sh" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka modul $nama. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; return 1
    fi
    if ! bash -n "$tmp/$nama.sh"; then
        echo -e "${BRED}[x] Modul $nama rusak. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; return 1
    fi
    chmod +x "$tmp/$nama.sh"
    (cd "$tmp" && RIZKI18_UPGRADE=1 ./"$nama.sh")
    local status=$?
    rm -rf "$tmp"
    if [ $status -eq 0 ]; then
        echo -e "${BGREEN}[OK] Modul $nama berhasil diperbarui!${NC}"
    else
        echo -e "${BRED}[x] Gagal memperbarui $nama. Upgrade dihentikan!${NC}"
        return 1
    fi
    echo -e "${TLAV}--------------------------------------------------${NC}"
    sleep 3
}

# Daftar modul yang diperbarui: semua modul, termasuk fondasi dan acme.
# Modul acme dalam mode upgrade tidak menerbitkan ulang sertifikat,
# hanya mendaftarkan muat ulang HAProxy sesudah perpanjangan.
# Setiap modul yang diperbarui harus masuk daftar ini.
for modul in acme haproxy ws-go xray-core nginx dropbear-custom badvpn \
        udp-custom menuutama kill-virus domain scriptbackup menussh \
        menuvmess menuvless menutrojan auto-kill-ssh auto-kill-xray \
        pondasivps monitor; do
    run_module "$modul" || gagal_upgrade
done

echo -e "${TGOLD}>>> Memperbarui alat SlowDNS${NC}"
if curl -fsSL --connect-timeout 15 --retry 3 -o /usr/bin/slowdns "$SLOWDNS_URL" && bash -n /usr/bin/slowdns; then
    chmod +x /usr/bin/slowdns
    echo -e "${BGREEN}[OK] Alat SlowDNS diperbarui.${NC}"
else
    echo -e "${BRED}[x] Gagal memperbarui alat SlowDNS.${NC}"
fi

# Kembalikan data akun, file program tetap versi baru
echo ""
if ! restore_backup_otomatis; then
    rapikan_backup_upgrade
    echo -e "${BRED}[x] Restore data gagal. Versi script tidak diubah.${NC}"
    echo -e "${TLAV}Restore manual lewat menu [12] Backup/Restore dari file di atas.${NC}"
    exit 1
fi
rapikan_backup_upgrade
trap - INT TERM

# Penanda versi terpasang, diambil dari repo publik
curl -fsSL --connect-timeout 15 --retry 3 -o /etc/rizki18-versi "$VERSI_URL" 2>/dev/null

echo ""
echo -e "${TPINK}==================================================${NC}"
echo -e "${BGREEN}  *** UPGRADE SCRIPT BERHASIL SELESAI! *** ${NC}"
echo -e "${BWHITE} Versi terpasang sekarang: $(cat /etc/rizki18-versi 2>/dev/null) ${NC}"
echo -e "${TBLUE}==================================================${NC}"
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk kembali ke menu...${NC}")"
menu
