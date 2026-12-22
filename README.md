# 🚀 Autoscript Premium VPN - Xray & SSH
*Solusi Cepat Membangun Server VPN Berkualitas Tinggi*

**Powered by Rizki18_Project | Indonesia Pride 🇮🇩**

Info & aturan akun: https://r18vpn.eu.cc

---

## 📌 Tentang Skrip Ini

**Autoscript-vps** adalah *auto-installer* modern yang dirancang untuk memasang seluruh kebutuhan server VPN (SSH, Xray, WebSocket, SlowDNS, dll) hanya dengan **satu baris perintah**. Dibangun dengan mengutamakan performa, efisiensi RAM, dan keamanan maksimal.

Menu utamanya memakai warna gradasi **Lembayung** (pink → ungu → biru) di semua layar, ringan di RAM/CPU, dan sudah teruji puluhan sesi bersamaan.

---

## 🔰 Layanan & Protokol yang Didukung

Skrip ini mendukung penuh berbagai protokol *tunneling* modern yang terintegrasi secara mulus dalam sistem **Xray Core** dan **SSH**:

* 🛡️ **SSH & VPN**
  * SSH SSL / Stunnel
  * SSH WebSocket (WS)
  * SlowDNS R18 — satu Host-NS, pasangan aplikasi R18VPN (internet nol pulsa nol kuota)
* 🚀 **Xray Core**
  * **Vmess** : TLS, NTLS (Non-TLS), gRPC, HTTPUpgrade, XHTTP (H2)
  * **Vless** : TLS, NTLS (Non-TLS), gRPC, HTTPUpgrade, XHTTP (H2)
  * **Trojan** : TLS, NTLS (Non-TLS), gRPC, HTTPUpgrade, XHTTP (H2)
* 🎮 **Layanan Ekstra**
  * **UDP Custom** (Mendukung panggilan suara & game online)
  * **BadVPN**

---

## ✨ Fitur Menu

* Akun SSH & Xray multi-durasi (hari/jam/menit) dan trial otomatis
* Hukuman multi-login otomatis 1 menit untuk SSH dan Xray
* Domain per protokol — SSH, Xray, dan SlowDNS bisa memakai domain berbeda
* Menu domain Cloudflare: buat subdomain A/NS, tambah/ganti akun
* Monitor koneksi langsung (user SSH & Xray online, status SlowDNS R18 di UDP 5301)
* Backup/restore data lengkap ke Telegram, terenkripsi dengan password backup
* Pembasmi malware, pengatur swap, auto-reboot, ganti banner

---

## 🔌 Informasi Port (Publik / Pelanggan)

Berikut adalah daftar *port* standar yang akan otomatis dikonfigurasi dan siap digunakan oleh pelanggan Anda:

| Protokol / Layanan | Port Terbuka |
| :--- | :--- |
| **Xray TLS / HTTPS / SSL** | `443` |
| **SSH WebSocket / HTTP** | `80` |
| **SlowDNS** | `53` (UDP) |
| **UDP Custom** | `1 - 65535` |
| **BadVPN** | `7300` |

---

## 🖥️ Kompatibilitas Sistem Operasi

Skrip ini dikembangkan agar tahan banting dan kompatibel dengan OS Linux berikut:

* ✅ **Ubuntu** : Versi **20.04**, 22.04, 24.04 (atau lebih baru)
* ✅ **Debian** : Versi **10**, 11, 12 (atau lebih baru)

*(Arsitektur yang didukung: AMD64 / x86_64)*

---

## ⚠️ Persyaratan Wajib (Sebelum Instalasi)

Sebelum mengeksekusi skrip, pastikan Anda telah menyiapkan hal berikut:

1. **Password Instalasi** 🔑 (Untuk info password, tanyakan langsung kepada admin/kreator lewat WhatsApp/Telegram di bagian Kontak & Bantuan).
2. **VPS dengan akses root** 🖥️ (Ubuntu/Debian sesuai daftar di atas).
3. **Domain Aktif** 🌐 (Wajib sudah di-*pointing* ke IP VPS Anda dan menggunakan sistem Proxy/DNS dari **Cloudflare**).
4. **Port UDP 53 dibuka** 📡 di firewall VPS, untuk layanan SlowDNS.

---

## 🚀 Cara Instalasi

Login ke terminal VPS Anda sebagai pengguna **`root`**, lalu *copy-paste* perintah di bawah ini dan tekan `ENTER`:

```bash
apt-get update -y && apt-get install curl -y && bash <(curl -fsSL https://raw.githubusercontent.com/rizki-18/Autoscript-vps/main/install.sh)
```


![Tampilan Menu Skrip](tampilan-menu.jpg)

---

## 📝 Catatan

* Modul di repo ini terenkripsi untuk mencegah comot-edit. Installer membukanya saat memasang.
* Installer berhenti bila script sudah terpasang, agar akun dan sertifikat lama tidak rusak. Untuk memperbarui gunakan menu [16] Upgrade Script.
* Semua modul dan unduhan binary diverifikasi SHA256 di staging sebelum dijalankan atau menimpa file lama.
* Backup Telegram terenkripsi; simpan password backup baik-baik karena file tidak bisa dibuka tanpa password itu.
* Uninstall menu [17] membersihkan layanan, akun, config, sertifikat, cron, dan sisa script. Paket sistem dan SSH penyedia tetap dibiarkan.
* Skrip ini untuk belajar dan dipakai di VPS sendiri. Risiko ditanggung pemakai.

---

## 📞 Kontak & Bantuan

Untuk dukungan teknis, pertanyaan, atau pemesanan skrip *custom*, silakan hubungi kontak resmi di bawah ini:

* 💬 **WhatsApp :** [Klik di sini](https://wa.me/6281994752984)
* ✈️ **Telegram :** [klik di sini](https://t.me/mrapandi)

---

## 📄 Lisensi

MIT — lihat file [LICENSE](LICENSE). Nama Rizki18 wajib tetap tercantum.

**&copy; 2026 Rizki18_Project. All Rights Reserved.**

---

## 🐌 SlowDNS — Satu Host-NS (Versi Script 2.12)

Susunan bawaan sekarang **R18 saja**: satu Host-NS untuk pasangan aplikasi
R18VPN, tanpa domain staging dan tanpa demux. Pasang lewat menu SSH **[5]
Instalasi SlowDNS**; installer SlowDNS (repo `rizki-18/slowdns`, diverifikasi
SHA256 sebelum dijalankan) meminta pilihan mesin dan domain NS diketik manual:

1. **R18 saja (bawaan)** — unit `slowdns-r18`, listener UDP `5301`,
   redirect UDP `53` → `5301`. Key di `/etc/slowdns-r18/server.key`.
2. **DNSTT umum saja** — unit `slowdns`, UDP `5300`, terbuka untuk semua
   aplikasi DNSTT. Pubkey di `/etc/slowdns/server.pub`.
3. **Keduanya + demux** — DNSTT `5300` + R18 `5301` + demux `5353`
   (hanya bila memang butuh dua mesin sekaligus).

Output pembuatan akun SSH menampilkan **satu** Host-NS beserta
`Port SLOWDNS: 53` dan nilai **Key SlowDNS** langsung (untuk R18; pubkey
untuk DNSTT umum) — tinggal salin ke aplikasi, tidak ada Host-NS kedua.

Backup/restore dan upgrade menjaga conf + key + unit + binary SlowDNS R18
(`/etc/slowdns-r18`, `slowdns-r18.service`, `/usr/local/bin/slowdns-r18`),
dan monitor mengecek unit `slowdns-r18` di UDP `5301`.
