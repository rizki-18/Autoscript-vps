#!/bin/bash
# ============================================================
#  UPGRADE SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
# ============================================================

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

if [ "$(id -u)" -ne 0 ]; then
    echo -e "${BRED}[x] Jalankan sebagai root.${NC}"
    exit 1
fi

# Kunci anti-jalan-bersamaan: install/upgrade tidak boleh jalan dua
# sekaligus (saling menimpa file yang sama). Kunci lepas sendiri
# saat proses selesai.
exec 8>/run/lock/rizki18-install.lock
if ! flock -n 8; then
    echo -e "${BRED}[x] Proses install/upgrade lain sedang berjalan. Tunggu sampai selesai, lalu coba lagi.${NC}"
    exit 1
fi
# Cek ruang disk sebelum mulai: berhenti di awal lebih baik daripada
# gagal di tengah dan meninggalkan VPS setengah jadi.
MIN_DISK_KB="${RIZKI18_MIN_DISK_KB:-1048576}"
SISA_DISK_KB=$(df -Pk / | awk 'NR==2 {print $4}')
if [ -n "$SISA_DISK_KB" ] && [ "$SISA_DISK_KB" -lt "$MIN_DISK_KB" ]; then
    echo -e "${BRED}[x] Ruang disk tidak cukup untuk upgrade: sisa $((SISA_DISK_KB/1024)) MB, butuh minimal $((MIN_DISK_KB/1024)) MB. Bebaskan disk dulu.${NC}"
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
STAGING=$(mktemp -d)
trap 'rm -rf "$STAGING"' EXIT
versi_terbaru="-"
if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS" "$MANIFEST_URL" 2>/dev/null \
    && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/versi.txt" "$VERSI_URL" 2>/dev/null \
    && grep " versi.txt$" "$STAGING/SHA256SUMS" | sed "s| versi.txt$| $STAGING/versi.txt|" | sha256sum -c - >/dev/null 2>&1 \
    && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
    versi_terbaru=$(cat "$STAGING/versi.txt")
fi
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
        etc/ssh_strikes.db etc/ssh_penalty.db
        etc/vmess_max_login.db etc/vless_max_login.db
        etc/trojan_max_login.db
        etc/xray_penalty.db etc/xray_strikes.db etc/xray_penalty
        etc/xray usr/local/etc/xray/config.json
        etc/domain-vps.conf root/.domain_profiles
        etc/vps-ssl etc/slowdns etc/slowdns-r18 etc/dropbear
        etc/systemd/system/slowdns.service
        etc/systemd/system/slowdns-r18.service
        etc/systemd/system/slowdns-r18-demux.service
        usr/local/bin/slowdns usr/local/bin/slowdns-r18
        usr/local/bin/r18dns-demux usr/bin/slowdns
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
    if [ -d "$staging/etc/slowdns-r18" ]; then
        mkdir -p /etc/slowdns-r18
        cp -a "$staging/etc/slowdns-r18/." /etc/slowdns-r18/ 2>/dev/null
        [ -f /etc/slowdns-r18/server.key ] && chmod 600 /etc/slowdns-r18/server.key
    fi
    for u in slowdns.service slowdns-r18.service slowdns-r18-demux.service; do
        [ -f "$staging/etc/systemd/system/$u" ] && \
            cp -a "$staging/etc/systemd/system/$u" "/etc/systemd/system/$u"
    done
    for b in slowdns slowdns-r18 r18dns-demux; do
        [ -f "$staging/usr/local/bin/$b" ] && install -m 755 "$staging/usr/local/bin/$b" "/usr/local/bin/$b"
    done
    [ -f "$staging/usr/bin/slowdns" ] && install -m 755 "$staging/usr/bin/slowdns" /usr/bin/slowdns
    [ -f "$staging/etc/issue.net" ] && cp -a "$staging/etc/issue.net" /etc/issue.net
    [ -f "$staging/etc/backup.conf" ] && cp -a "$staging/etc/backup.conf" /etc/backup.conf && chmod 600 /etc/backup.conf
    if [ -d "$staging/etc/dropbear" ]; then
        mkdir -p /etc/dropbear
        cp -a "$staging/etc/dropbear/." /etc/dropbear/ 2>/dev/null
        chmod 600 /etc/dropbear/dropbear_*_host_key 2>/dev/null
    fi
    [ -f "$staging/etc/haproxy/haproxy.cfg" ] && mkdir -p /etc/haproxy && cp -a "$staging/etc/haproxy/haproxy.cfg" /etc/haproxy/haproxy.cfg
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
    for u in slowdns slowdns-r18 slowdns-r18-demux; do
        [ -f /etc/systemd/system/$u.service ] && systemctl restart $u 2>/dev/null
    done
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
    echo -e "${BRED}[x] Upgrade gagal. Mengembalikan data akun...${NC}"
    restore_backup_otomatis
    rapikan_backup_upgrade
    echo -e "${TLAV}Versi script tidak diubah. Periksa penyebabnya lalu coba lagi.${NC}"
    exit 1
}

# Terputus di tengah (Ctrl+C / terminal mati): data tetap dikembalikan
trap 'echo ""; gagal_upgrade' INT TERM HUP

if ! buat_backup_otomatis; then
    echo -e "${BRED}[x] Upgrade dihentikan demi keamanan data akun.${NC}"
    exit 1
fi
echo ""

# --- UNDUH + VERIFIKASI SEMUA MODUL DULU ---
# Kegagalan unduh/verifikasi terjadi sebelum modul pertama jalan,
# jadi tidak ada versi program campur setengah baru setengah lama.
MODUL=(haproxy ws-go xray-core nginx dropbear-custom badvpn udp-custom \
       menuutama kill-virus domain scriptbackup menussh menuvmess menuvless \
       menutrojan auto-kill-ssh auto-kill-xray pondasivps monitor)
echo -e "${TLAV}Mengunduh dan memverifikasi semua modul...${NC}"
if [ ! -s "$STAGING/SHA256SUMS" ]; then
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS" "$MANIFEST_URL"; then
        echo -e "${BRED}[x] Gagal mengunduh daftar verifikasi modul.${NC}"
        gagal_upgrade
    fi
fi
for nama in "${MODUL[@]}"; do
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/$nama.enc" "$BASE_URL/$nama.enc"; then
        echo -e "${BRED}[x] Gagal mengunduh modul $nama.${NC}"
        gagal_upgrade
    fi
    if ! grep " modul/$nama.enc$" "$STAGING/SHA256SUMS" | sed "s| modul/$nama.enc$| $STAGING/$nama.enc|" | sha256sum -c - >/dev/null 2>&1; then
        echo -e "${BRED}[x] Verifikasi SHA256 modul $nama gagal.${NC}"
        gagal_upgrade
    fi
    # Password lewat fd, tidak tampil di daftar proses (ps aux).
    if ! base64 -d "$STAGING/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass fd:3 -out "$STAGING/$nama.sh" 3<<<"$input_password" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka modul $nama.${NC}"
        gagal_upgrade
    fi
    if ! bash -n "$STAGING/$nama.sh"; then
        echo -e "${BRED}[x] Modul $nama rusak.${NC}"
        gagal_upgrade
    fi
    chmod +x "$STAGING/$nama.sh"
done
echo -e "${BGREEN}[OK] Semua modul terverifikasi.${NC}"
echo ""

run_module() {
    local nama="$1"
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    (cd "$STAGING" && RIZKI18_UPGRADE=1 ./"$nama.sh")
    local status=$?
    if [ $status -eq 0 ]; then
        echo -e "${BGREEN}[OK] Modul $nama berhasil diperbarui!${NC}"
    else
        echo -e "${BRED}[x] Gagal memperbarui $nama. Upgrade dihentikan!${NC}"
        return 1
    fi
    echo -e "${TLAV}--------------------------------------------------${NC}"
    sleep 3
}

# Daftar modul yang diperbarui: semua modul, termasuk fondasi,
# kecuali acme agar upgrade tidak menyentuh sertifikat.
# Modul acme tetap dipasang install.sh untuk install baru.
# Setiap modul lain yang diperbarui harus masuk daftar ini.
for modul in "${MODUL[@]}"; do
    run_module "$modul" || gagal_upgrade
done

echo -e "${TGOLD}>>> Memperbarui alat SlowDNS${NC}"
if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/slowdns.sh" "$SLOWDNS_URL" \
    && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS.slowdns" "$SLOWDNS_SUMS_URL" \
    && grep " slowdns.sh$" "$STAGING/SHA256SUMS.slowdns" | sed "s| slowdns.sh$| $STAGING/slowdns.sh|" | sha256sum -c - >/dev/null 2>&1 \
    && bash -n "$STAGING/slowdns.sh"; then
    install -m 755 "$STAGING/slowdns.sh" /usr/bin/slowdns
    echo -e "${BGREEN}[OK] Alat SlowDNS diperbarui.${NC}"
else
    echo -e "${BRED}[x] Gagal mengunduh/memverifikasi alat SlowDNS.${NC}"
    gagal_upgrade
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

# Server SlowDNS pasangan terbaru: langkah "Memperbarui alat
# SlowDNS" di atas hanya mengganti installer /usr/bin/slowdns,
# sedangkan binary server lama ikut direstore dari backup.
# Bila SlowDNS sudah terpasang (domain NS ada), jalankan
# installer-nya sekarang agar binary FT + R18 + demux ikut naik
# versi; domain dan kedua key lama dipertahankan slowdns.sh.
# Tanpa domain berarti SlowDNS belum dipasang: lewati, pemasangan
# tetap manual lewat menu SSH [5] sesudah NS didelegasikan.
if [ -s /etc/slowdns/domain ] || [ -s /etc/slowdns-r18/domain ]; then
    echo ""
    echo -e "${TGOLD}>>> Memasang server SlowDNS versi terbaru${NC}"
    # Restore ulang harus sungguhan (bukan no-op) bila langkah ini
    # gagal/terputus, agar binary/unit SlowDNS lama kembali jalan.
    RESTORE_SELESAI=0
    if /usr/bin/slowdns </dev/null; then
        RESTORE_SELESAI=1
        echo -e "${BGREEN}[OK] Server SlowDNS diperbarui.${NC}"
    else
        echo -e "${BRED}[x] Gagal memasang server SlowDNS versi terbaru.${NC}"
        gagal_upgrade
    fi
fi
trap - INT TERM HUP

# Penanda versi terpasang: staging terverifikasi manifest, baru dipasang.
if [ -s "$STAGING/versi.txt" ] && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
    install -m 644 "$STAGING/versi.txt" /etc/rizki18-versi
else
    echo -e "${BRED}[x] Penanda versi tidak terverifikasi. Versi script tidak diubah.${NC}"
    exit 1
fi
trap - EXIT
rm -rf "$STAGING"

echo ""
echo -e "${TPINK}==================================================${NC}"
echo -e "${BGREEN}  *** UPGRADE SCRIPT BERHASIL SELESAI! *** ${NC}"
echo -e "${BWHITE} Versi terpasang sekarang: $(cat /etc/rizki18-versi 2>/dev/null) ${NC}"
echo -e "${TBLUE}==================================================${NC}"
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk kembali ke menu...${NC}")"
menu
