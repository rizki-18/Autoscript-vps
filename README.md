# 🚀 Autoscript Premium VPN - Xray & SSH
*Solusi Cepat Membangun Server VPN Berkualitas Tinggi*

**Powered by Rizki18_Project | Indonesia Pride 🇮🇩**

Info & aturan akun: https://r18vpn.eu.cc

Versi script saat ini: lihat file [`versi.txt`](versi.txt) di repo ini.

---

## 📌 Tentang Skrip Ini

**Autoscript-vps** adalah *auto-installer* modern yang dirancang untuk memasang seluruh kebutuhan server VPN (SSH, Xray, WebSocket, SlowDNS, dll) hanya dengan **satu baris perintah**. Dibangun dengan mengutamakan performa, efisiensi RAM, dan keamanan maksimal.

Menu utamanya memakai warna gradasi **Lembayung** (pink → ungu → biru) di semua layar, ringan di RAM/CPU, dan sudah teruji puluhan sesi bersamaan.

---

## 🔰 Layanan & Protokol yang Didukung

Skrip ini mendukung penuh berbagai protokol *tunneling* modern yang terintegrasi secara mulus dalam sistem **Xray Core** dan **SSH**:

* 🛡️ **SSH & VPN**
  * SSH lewat TLS/SSL di port 443 (diteruskan HAProxy ke Dropbear;
    bukan layanan Stunnel terpisah — tidak ada modul Stunnel di script ini)
  * SSH WebSocket (WS)
  * SlowDNS FT + R18 — dua Ns otomatis, FT untuk aplikasi DNSTT umum dan R18 pasangan aplikasi R18VPN (internet nol pulsa nol kuota)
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
* Monitor koneksi langsung (user SSH & Xray online, status SlowDNS FT + R18 + demux di UDP 5300/5301/5353)
* Backup/restore data lengkap ke Telegram, terenkripsi dengan password backup
* Pembasmi malware, pengatur swap, auto-reboot, ganti banner

---

## 🔌 Informasi Port (Publik / Pelanggan)

Berikut adalah daftar *port* standar yang akan otomatis dikonfigurasi dan siap digunakan oleh pelanggan Anda:

| Protokol / Layanan | Port Terbuka |
| :--- | :--- |
| **Xray TLS / HTTPS / SSL + SSH lewat TLS/SSL** | `443` |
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

Catatan: daftar di atas adalah OS yang didukung/diuji. Installer hanya
memeriksa akses root dan penanda instalasi lama, bukan versi distro —
memasang di OS/arsitektur di luar daftar tidak dijamin dan bisa gagal
di tengah jalan.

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

* Login SSH menampilkan info akun (username, masa aktif, sisa waktu, batas login) di log aplikasi sesudah password benar; banner bawaan tetap tampil.
* Modul di repo ini terenkripsi untuk mencegah comot-edit. Installer membukanya saat memasang dengan password instalasi dari admin; password itu tidak ada di repo ini dan tidak ikut diberikan oleh lisensi di bawah.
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

File-file di repo ini dilisensikan MIT — lihat file [LICENSE](LICENSE).
Sesuai syarat MIT, pemberitahuan copyright dan teks izin MIT wajib tetap
disertakan pada salinan atau bagian substansial script ini.

Perlu dibedakan: lisensi MIT itu berlaku atas file sebagaimana
didistribusikan di repo ini (installer, dokumentasi, dan modul dalam
bentuk terenkripsinya). Lisensi tersebut **tidak** menyertakan password
instalasi/dekripsi modul dan tidak mewajibkan admin memberikannya —
password diperoleh lewat admin sesuai bagian Persyaratan/Kontak, dan
enkripsi modul adalah penghalang comot-edit, bukan bagian dari lisensi.

**&copy; 2026 Rizki18_Project.**

---

## 🐌 SlowDNS — FT + R18 Otomatis (sejak versi script 2.16)

Installer SlowDNS otomatis memasang **kedua mesin + demux**, tanpa
pertanyaan pilihan mesin. Pasang lewat menu SSH **[5] Instalasi
SlowDNS**; installer (repo `rizki-18/slowdns`, diverifikasi SHA256
sebelum dijalankan) hanya menanyakan satu domain NS:

- **Ns FT** = `<domain>` — DNSTT umum, unit `slowdns`, UDP `5300`,
  terbuka untuk semua aplikasi DNSTT. Key FT adalah pubkey di
  `/etc/slowdns/server.pub`.
- **Ns R18** = `r18.<domain>` — unit `slowdns-r18`, UDP `5301`,
  pasangan aplikasi R18VPN. Key R18 di `/etc/slowdns-r18/server.key`.
- **demux** UDP `5353` memilah akhiran Ns R18 ke mesin R18,
  selebihnya ke FT. Redirect UDP `53` → `5353`, Port klien **53**.

Sesudah instalasi berhasil installer menampilkan keterangan
Ns FT, Ns R18, Key FT, Key R18, dan Port. Output pembuatan akun SSH
menampilkan kelimanya juga. Install ulang mempertahankan kedua key;
domain lama `staging.<domain>` dipindah menjadi `r18.<domain>`.

Backup/restore dan upgrade menjaga conf + key + unit + binary kedua
mesin dan demux, dan monitor mengecek unit `slowdns` (FT, UDP `5300`), `slowdns-r18` (UDP `5301`), dan `slowdns-r18-demux` (UDP `5353`).
