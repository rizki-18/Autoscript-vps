# 🚀 Autoscript Premium VPN - Xray & SSH
*Solusi Cepat Membangun Server VPN Berkualitas Tinggi*

**Powered by Rizki18_Project | Indonesia Pride 🇮🇩**

Info & aturan akun: https://r18vpn.eu.cc

Versi script saat ini: **2.38** (lihat file [`versi.txt`](versi.txt) di repo ini), berpasangan dengan **SlowDNS v4.7.1**.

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
  * SlowDNS satu binary jalur SSH — satu NS, satu key 64 hex, port UDP 53, query SVCB/HTTPS/DNSKEY/TXT, untuk R18VPN dan aplikasi DNSTT umum (internet nol pulsa nol kuota)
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
* Monitor koneksi langsung (user SSH & Xray online, status SlowDNS satu unit `slowdns` dan listener UDP 53)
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

## 🐌 SlowDNS — Satu Binary Jalur SSH (autoscript 2.38 + SlowDNS v4.7.1)

Sejak autoscript **2.38**, SlowDNS memakai **satu binary dan satu
layanan** (`slowdns.service`, jalan sebagai user khusus `slowdns`)
yang dengar langsung di **UDP 53**. Susunan lama tiga proses
(FT + R18 + demux) sudah tidak dipakai. Di menu autoscript,
SlowDNS hanya ditampilkan sebagai **jalur SSH**:

- **Satu NS** — domain NS yang diisi saat instalasi, tersimpan di
  `/etc/slowdns/domain`. Record NS domain itu harus terdelegasi ke
  host VPS ini.
- **Satu key 64 hex** — isi `/etc/slowdns/pubkey`, inilah key yang
  diberikan ke pelanggan. Pasangannya, `/etc/slowdns/privkey`,
  adalah kunci rahasia server: jangan pernah disebar.
- **Port 53 (UDP)** — tidak ada lagi redirect ke port perantara.
- **Query SVCB/HTTPS/DNSKEY/TXT** — SVCB dan HTTPS penting di
  jaringan seluler yang menyaring query TXT bernama panjang.

Pasang lewat menu SSH **[5] Instalasi SlowDNS** (pilihan
Pasang/Perbarui, Status, dan Hapus). Installer diambil dari repo
`rizki-18/slowdns` (v4.7.1) dan diverifikasi SHA256 sebelum
dijalankan; installer hanya menanyakan satu domain NS SSH.
Output pembuatan akun SSH menampilkan Ns SlowDNS, Key SlowDNS,
Port 53, dan Query SVCB/HTTPS/DNSKEY/TXT. Monitor mengecek unit
`slowdns` dan listener UDP 53.

Key lama 48 hex (mesin R18 lama) tidak didukung lagi, dan config
pelanggan lama harus diganti memakai NS + key 64 hex yang baru.

### Upgrade dari SlowDNS lama: bersih total dulu, baru pasang dari nol

Pemakai susunan lama (FT + R18 + demux, atau nama sementara v4.7)
**wajib membersihkan SlowDNS lama sampai bersih total dulu**,
baru upgrade autoscript ke 2.38 dan memasang SlowDNS dari nol
lewat menu SSH [5]. Jangan menimpa susunan lama begitu saja,
supaya tidak ada unit, binary, config, atau redirect UDP sisa
yang tertinggal.

Perhatian: penghapusan total di bawah ini menghapus key lama
secara permanen. Sesudah pasang dari nol, key yang terbentuk
adalah key baru, jadi config pelanggan harus diperbarui memakai
NS + key baru itu.

Ringkasan perintah penghapusan total yang aman (jalankan sebagai
root; layanan dihentikan lewat systemd, tanpa `pkill`):

```bash
systemctl disable --now slowdns slowdns-r18 slowdns-r18-demux slowdns-gabungan 2>/dev/null || true
rm -f /etc/systemd/system/slowdns.service \
      /etc/systemd/system/slowdns-r18.service \
      /etc/systemd/system/slowdns-r18-demux.service \
      /etc/systemd/system/slowdns-gabungan.service
rm -rf /etc/systemd/system/slowdns.service.d \
       /etc/systemd/system/slowdns-r18.service.d \
       /etc/systemd/system/slowdns-r18-demux.service.d \
       /etc/systemd/system/slowdns-gabungan.service.d
rm -f /usr/local/bin/slowdns /usr/local/bin/slowdns-r18 \
      /usr/local/bin/r18dns-demux /usr/local/bin/slowdns-gabungan \
      /usr/bin/slowdns
rm -rf /etc/slowdns /etc/slowdns-r18 /etc/slowdns-gabungan
for p in 5300 5301 5353; do
  while iptables -t nat -C PREROUTING -p udp --dport 53 \
        -j REDIRECT --to-ports "$p" 2>/dev/null; do
    iptables -t nat -D PREROUTING -p udp --dport 53 \
      -j REDIRECT --to-ports "$p"
  done
done
systemctl daemon-reload
systemctl reset-failed slowdns slowdns-r18 slowdns-r18-demux \
  slowdns-gabungan 2>/dev/null || true
```

Sesudah bersih total:

1. Upgrade autoscript ke 2.38 lewat menu [16] Upgrade Script
   (bila belum).
2. Buka menu SSH [5] Instalasi SlowDNS → Pasang/Perbarui, isi
   satu domain NS SSH.
3. Salin keterangan akhir instalasi (NS, Key 64 hex, Port 53,
   Query) dan bagikan config baru itu ke pelanggan.
