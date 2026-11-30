# lab-bb-tools

Skrip bootstrap perkakas lab divisi bug bounty untuk Google Colab.
Repo ini hanya berisi skrip pemasang perkakas publik (recon, web, AD, cloud,
mobile). Tidak ada kredensial, token, atau data target di sini.

Jalur pulih resmi sesi Colab = repo ini (keputusan pemilik 2026-11-30):
clone repo, jalankan skrip, selesai. Tanpa mount Drive, tanpa ijin OAuth
Google, tanpa prompt verifikasi di HP pemilik.

## Sesi baru (bootstrap dasar, selalu)

```
!git clone -q https://github.com/kira1752/lab-bb-tools /content/lab-bb-tools
!bash /content/lab-bb-tools/pasang-tools-colab.sh
!cat /content/tools/STATUS.txt
```

## Rak berat (hanya saat front membutuhkannya)

Keluarga biner/mobile, Active Directory, dan cloud: Ghidra, jadx, apktool,
impacket, netexec, bloodhound, Pacu, prowler, hydra, hashcat, Metasploit.

```
!bash /content/lab-bb-tools/pasang-tools-berat.sh
!cat /content/tools/STATUS-BERAT.txt
```

Kedua skrip idempoten: aman dijalankan ulang. Gagal satu alat tidak
menghentikan sisanya; kegagalan tercatat sebagai baris GAGAL di berkas STATUS.
