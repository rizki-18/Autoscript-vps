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

run_module() {
    local nama="$1"
    echo -e "${TGOLD}>>> Mengeksekusi Modul : ${BWHITE}$nama${NC}"
    local tmp
    tmp=$(mktemp -d)
    if ! curl -fsSL --connect-timeout 15 --retry 3 -o "$tmp/$nama.enc" "$BASE_URL/$nama.enc"; then
        echo -e "${BRED}[x] Gagal mengunduh modul $nama. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    if ! base64 -d "$tmp/$nama.enc" | openssl enc -d -aes-256-cbc -pbkdf2 -iter 50000 -pass "pass:$input_password" -out "$tmp/$nama.sh" 2>/dev/null; then
        echo -e "${BRED}[x] Gagal membuka modul $nama. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    if ! bash -n "$tmp/$nama.sh"; then
        echo -e "${BRED}[x] Modul $nama rusak. Upgrade dihentikan!${NC}"
        rm -rf "$tmp"; exit 1
    fi
    chmod +x "$tmp/$nama.sh"
    (cd "$tmp" && ./"$nama.sh")
    local status=$?
    rm -rf "$tmp"
    if [ $status -eq 0 ]; then
        echo -e "${BGREEN}[OK] Modul $nama berhasil diperbarui!${NC}"
    else
        echo -e "${BRED}[x] Gagal memperbarui $nama. Upgrade dihentikan!${NC}"
        exit 1
    fi
    echo -e "${TLAV}--------------------------------------------------${NC}"
    sleep 3
}

# Daftar modul yang diperbarui. Tambahkan modul baru di sini.
run_module "haproxy"
run_module "ws-go"
run_module "xray-core"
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
run_module "monitor"

echo -e "${TGOLD}>>> Memperbarui alat SlowDNS${NC}"
if curl -fsSL --connect-timeout 15 --retry 3 -o /usr/bin/slowdns "$SLOWDNS_URL" && bash -n /usr/bin/slowdns; then
    chmod +x /usr/bin/slowdns
    echo -e "${BGREEN}[OK] Alat SlowDNS diperbarui.${NC}"
else
    echo -e "${BRED}[x] Gagal memperbarui alat SlowDNS.${NC}"
fi

# Penanda versi terpasang, diambil dari repo publik
curl -fsSL --connect-timeout 15 --retry 3 -o /etc/rizki18-versi "$VERSI_URL" 2>/dev/null

echo ""
echo -e "${TPINK}==================================================${NC}"
echo -e "${BGREEN}  *** UPGRADE SCRIPT BERHASIL SELESAI! *** ${NC}"
echo -e "${BWHITE} Versi terpasang sekarang: $(cat /etc/rizki18-versi 2>/dev/null) ${NC}"
echo -e "${TBLUE}==================================================${NC}"
read -p "$(echo -e "${TBLUE}Tekan [ENTER] untuk kembali ke menu...${NC}")"
menu
