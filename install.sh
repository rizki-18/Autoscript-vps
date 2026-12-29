#!/bin/bash
# ============================================================
#  AUTO INSTALLER SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
# ============================================================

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
MIN_DISK_KB="${RIZKI18_MIN_DISK_KB:-2097152}"
SISA_DISK_KB=$(df -Pk / | awk 'NR==2 {print $4}')
if [ -n "$SISA_DISK_KB" ] && [ "$SISA_DISK_KB" -lt "$MIN_DISK_KB" ]; then
    echo -e "${BRED}[x] Ruang disk tidak cukup untuk instalasi: sisa $((SISA_DISK_KB/1024)) MB, butuh minimal $((MIN_DISK_KB/1024)) MB. Bebaskan disk dulu.${NC}"
    exit 1
fi

clear
# --- DETEKSI INSTALL ULANG: berhenti sebelum mengubah apa pun ---
penanda_lama=()
for penanda in /etc/rizki18-versi /usr/local/bin/menu /etc/domain-vps.conf \
        /usr/local/etc/xray/config.json /etc/systemd/system/xray.service \
        /etc/systemd/system/dropbear.service /etc/vps-ssl/haproxy.pem; do
    [ -e "$penanda" ] && penanda_lama+=("$penanda")
done
if [ ${#penanda_lama[@]} -gt 0 ]; then
    echo -e "${BRED}==================================================${NC}"
    echo -e "${BRED}  SCRIPT SUDAH TERPASANG DI VPS INI - BERHENTI   ${NC}"
    echo -e "${BRED}==================================================${NC}"
    echo -e "${TLAV}Versi terpasang: ${TGOLD}$(cat /etc/rizki18-versi 2>/dev/null || echo "-")${NC}"
    echo -e "${TLAV}Install ulang dapat menghapus akun dan sertifikat lama.${NC}"
    echo -e "${TLAV}Untuk memperbarui gunakan menu [16] Upgrade Script.${NC}"
    echo -e "${TLAV}Untuk menghapus gunakan menu [17] Uninstall Script,${NC}"
    echo -e "${TLAV}lalu install lagi sesudah VPS bersih / reinstall OS.${NC}"
    exit 1
fi
echo -e "${TPINK}==================================================${NC}"
echo -e "${BWHITE}      AUTO INSTALLER SCRIPT - RIZKI18 PROJECT     ${NC}"
echo -e "${TGOLD}             >>> CIANJUR PRIDE <<<                ${NC}"
echo -e "${TBLUE}==================================================${NC}"
echo ""
echo -e "${TLAV}Apa Semua Bahannya Sudah Siap ?${NC}"
echo -e "${TLAV}Jika Sudah , Tekan ENTER Untuk Lanjut, Atau${NC}"
echo -e "${TLAV}Tekan CTRL + C Untuk Berhenti ...${NC}"
echo ""
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk memulai instalasi...${NC}")"

echo -e "${TLAV}Installer ini memakai password instalasi.${NC}"
echo -e "${TLAV}Untuk info password, tanyakan langsung kepada admin/kreator:${NC}"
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
echo -e "${BGREEN}[OK] Password Diterima! Memulai proses instalasi...${NC}"
sleep 2
clear


echo -e "${TLAV}Menyiapkan dependensi & system core...${NC}"
export DEBIAN_FRONTEND=noninteractive
if ! command -v curl >/dev/null 2>&1 || ! command -v openssl >/dev/null 2>&1 || ! command -v sha256sum >/dev/null 2>&1; then
    apt-get update && apt-get install -y curl openssl ca-certificates coreutils
fi

# --- UNDUH + VERIFIKASI SEMUA MODUL DULU (staging) ---
# Modul rusak/tidak cocok SHA256 menghentikan instalasi sebelum
# apt upgrade dan sebelum modul pertama mengubah sistem.
STAGING=$(mktemp -d)
trap 'rm -rf "$STAGING"' EXIT
MODUL=(acme haproxy ws-go xray-core nginx dropbear-custom badvpn udp-custom \
       menuutama kill-virus domain scriptbackup menussh menuvmess menuvless \
       menutrojan auto-kill-ssh auto-kill-xray pondasivps monitor)
echo -e "${TLAV}Mengunduh dan memverifikasi semua modul...${NC}"
if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS" "$MANIFEST_URL"; then
    echo -e "${BRED}[x] Gagal mengunduh daftar verifikasi modul. Instalasi dihentikan!${NC}"
    exit 1
fi
for nama in "${MODUL[@]}"; do
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/$nama.enc" "$BASE_URL/$nama.enc"; then
        echo -e "${BRED}[x] Gagal mengunduh modul $nama. Instalasi dihentikan!${NC}"
        exit 1
    fi
    if ! grep " modul/$nama.enc$" "$STAGING/SHA256SUMS" | sed "s| modul/$nama.enc$| $STAGING/$nama.enc|" | sha256sum -c - >/dev/null 2>&1; then
        echo -e "${BRED}[x] Verifikasi SHA256 modul $nama gagal. Instalasi dihentikan!${NC}"
        exit 1
    fi
    # Password lewat fd, tidak tampil di daftar proses (ps aux).
    if ! base64 -d "$STAGING/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass fd:3 -out "$STAGING/$nama.sh" 3<<<"$input_password" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka modul $nama. Instalasi dihentikan!${NC}"
        exit 1
    fi
    if ! bash -n "$STAGING/$nama.sh"; then
        echo -e "${BRED}[x] Modul $nama rusak. Instalasi dihentikan!${NC}"
        exit 1
    fi
    chmod +x "$STAGING/$nama.sh"
done
echo -e "${BGREEN}[OK] Semua modul terverifikasi.${NC}"
echo ""

apt-get update && apt-get upgrade -y
apt-get install -y curl socat git nano lsof cron cpio wget build-essential zlib1g-dev openssl
echo -e "${BGREEN}[OK] Dependensi berhasil dipasang!${NC}"
echo ""

run_module() {
    local nama="$1"
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    (cd "$STAGING" && ./"$nama.sh")
    local status=$?
    if [ $status -eq 0 ]; then
        echo -e "${BGREEN}[OK] Modul $nama berhasil diinstal!${NC}"
    else
        echo -e "${BRED}[x] Gagal menginstal $nama. Instalasi dihentikan!${NC}"
        exit 1
    fi
    echo -e "${TLAV}--------------------------------------------------${NC}"
    sleep 3
}

for nama in "${MODUL[@]}"; do
    run_module "$nama"
done

echo -e "${TGOLD}>>> Menyiapkan alat SlowDNS (belum diinstal)${NC}"
if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/slowdns.sh" "$SLOWDNS_URL" \
    && curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/SHA256SUMS.slowdns" "$SLOWDNS_SUMS_URL" \
    && grep " slowdns.sh$" "$STAGING/SHA256SUMS.slowdns" | sed "s| slowdns.sh$| $STAGING/slowdns.sh|" | sha256sum -c - >/dev/null 2>&1 \
    && bash -n "$STAGING/slowdns.sh"; then
    install -m 755 "$STAGING/slowdns.sh" /usr/bin/slowdns
    echo -e "${BGREEN}[OK] Alat SlowDNS siap. Instal lewat menu SSH [5] sesudah NS domain didelegasikan.${NC}"
else
    echo -e "${BRED}[x] Gagal mengunduh/memverifikasi alat SlowDNS. Instalasi dihentikan!${NC}"
    exit 1
fi

# Penanda versi: unduh staging, verifikasi hash + format, baru pasang.
if curl -fsSL --connect-timeout 15 --retry 3 -o "$STAGING/versi.txt" "$VERSI_URL" \
    && grep " versi.txt$" "$STAGING/SHA256SUMS" | sed "s| versi.txt$| $STAGING/versi.txt|" | sha256sum -c - >/dev/null 2>&1 \
    && grep -Eq '^[0-9]+\.[0-9]+$' "$STAGING/versi.txt"; then
    install -m 644 "$STAGING/versi.txt" /etc/rizki18-versi
else
    echo -e "${BRED}[x] Gagal memverifikasi penanda versi. Instalasi dihentikan!${NC}"
    exit 1
fi
trap - EXIT
rm -rf "$STAGING"

echo ""
echo -e "${TPINK}==================================================${NC}"
echo -e "${BGREEN}  *** INSTALASI KESELURUHAN BERHASIL SELESAI! *** ${NC}"
echo -e "${TBLUE}==================================================${NC}"
echo -e "${BWHITE} VPS Akan Reboot Untuk Menerapkan Semua System. ${NC}"
echo -e "${TPINK}==================================================${NC}"
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk melakukan Reboot VPS...${NC}")"
reboot
