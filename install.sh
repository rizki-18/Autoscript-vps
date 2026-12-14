#!/bin/bash
# ============================================================
#  AUTO INSTALLER SCRIPT - RIZKI18 PROJECT (Edisi Publik)
#  >>> CIANJUR PRIDE <<<
#  Info & aturan akun: https://r18vpn.eu.cc
# ============================================================

BASE_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/modul"
SLOWDNS_URL="https://raw.githubusercontent.com/rizki-18/slowdns/main/slowdns.sh"
VERSI_URL="https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/versi.txt"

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
apt-get update && apt-get upgrade -y
apt-get install -y curl socat git nano lsof cron cpio wget build-essential zlib1g-dev openssl
echo -e "${BGREEN}[OK] Dependensi berhasil dipasang!${NC}"
echo ""

run_module() {
    local nama="$1"
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    local tmp
    tmp=$(mktemp -d)
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$tmp/$nama.enc" "$BASE_URL/$nama.enc"; then
        echo -e "${BRED}[x] Gagal mengunduh modul $nama. Instalasi dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    if ! base64 -d "$tmp/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass "pass:$input_password" -out "$tmp/$nama.sh" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka modul $nama. Instalasi dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    if ! bash -n "$tmp/$nama.sh"; then
        echo -e "${BRED}[x] Modul $nama rusak. Instalasi dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    chmod +x "$tmp/$nama.sh"
    (cd "$tmp" && ./"$nama.sh")
    local status=$?
    rm -rf "$tmp"
    if [ $status -eq 0 ]; then
        echo -e "${BGREEN}[OK] Modul $nama berhasil diinstal!${NC}"
    else
        echo -e "${BRED}[x] Gagal menginstal $nama. Instalasi dihentikan!${NC}"
        exit 1
    fi
    echo -e "${TLAV}--------------------------------------------------${NC}"
    sleep 3
}

run_module "acme"
run_module "haproxy"
run_module "ws-go"
run_module "xray-core"
run_module "nginx"
run_module "dropbear-custom"
run_module "badvpn"
run_module "udp-custom"
run_module "menuutama"
run_module "kill-virus"
run_module "domain"
run_module "scriptbackup"
run_module "menussh"
run_module "menuvmess"
run_module "menuvless"
run_module "menutrojan"
run_module "auto-kill-ssh"
run_module "auto-kill-xray"
run_module "pondasivps"
run_module "monitor"

echo -e "${TGOLD}>>> Menyiapkan alat SlowDNS (belum diinstal)${NC}"
if curl -fsSL --connect-timeout 15 --retry 3 -o /usr/bin/slowdns "$SLOWDNS_URL" && bash -n /usr/bin/slowdns; then
    chmod +x /usr/bin/slowdns
    echo -e "${BGREEN}[OK] Alat SlowDNS siap. Instal lewat menu SSH [5] sesudah NS domain didelegasikan.${NC}"
else
    echo -e "${BRED}[x] Gagal mengunduh alat SlowDNS. Instalasi dihentikan!${NC}"
    exit 1
fi

# Penanda versi terpasang, diambil dari repo publik
curl -fsSL --connect-timeout 15 --retry 3 -o /etc/rizki18-versi "$VERSI_URL" 2>/dev/null

echo ""
echo -e "${TPINK}==================================================${NC}"
echo -e "${BGREEN}  *** INSTALASI KESELURUHAN BERHASIL SELESAI! *** ${NC}"
echo -e "${TBLUE}==================================================${NC}"
echo -e "${BWHITE} VPS Akan Reboot Untuk Menerapkan Semua System. ${NC}"
echo -e "${TPINK}==================================================${NC}"
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk melakukan Reboot VPS...${NC}")"
reboot
