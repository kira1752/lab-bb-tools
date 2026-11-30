# Catatan Burp MCP (terbukti di Colab, 2026-12-01)

Status: **JADI perkakas standar rak Colab.** Burp Suite Community v2026.3.3 +
ekstensi `burp-mcp-full` (vet LOLOS BERSYARAT 2026-12-01) melayani MCP di
http://127.0.0.1:9876 dengan **78 tool** terhitung dari endpoint /tools,
/health menjawab {"status":"ok","version":"2.0.0"} dengan Bearer token,
dan menolak tanpa token. Token di ~/.burp-mcp-token (0600), tidak pernah
dicetak.

## Resep boot yang TERBUKTI (putaran 5, 03:56-04:20 WITA)

1. Pasang lewat `pasang-burp-mcp.sh` (pemasang resmi PortSwigger Linux,
   JRE bawaan; jar ekstensi dibangun dari sumber teraudit, hash terpaku).
2. Jalankan Burp (peluncur `burp-mcp-start` atau jar langsung dengan
   JRE bawaan app: `app/jre/bin/java -jar app/burpsuite_community.jar`).
3. Klik lewati wizard: dialog berkas lama (Escape), Temporary project,
   Next, Start Burp.
4. **Muat ekstensi MANUAL lewat UI**: tab Extensions, tombol Add,
   tipe Java, berkas
   `/content/lab-bb-tools/burp-mcp-full/build/libs/burp-mcp-full.jar`,
   Next. Output ekstensi menyatakan server mulai di 127.0.0.1:9876.
5. Verifikasi: token ada di ~/.burp-mcp-token, /health OK, /tools = 78.

## Dua jalan buntu yang sudah terbukti (jangan diulang)

- **JRE sistem Ubuntu 21**: Burp menggantung di inisialisasi UI
  (error ComponentUI `burp.Zahq`, jendela tidak pernah tampil).
  Obatnya pemasang resmi dengan JRE bawaannya sendiri.
- **Berkas config `--user-config-file`**: di build v2026.3.3 jalur ini
  TIDAK memuat ekstensi, baik lewat biner pemasang maupun jar langsung
  (tab Extensions tetap kosong, tidak ada baris config di log, folder
  ConfigLibrary kosong). Isi config kita sendiri sudah benar; Burp-nya
  yang tidak menghormatinya di setup ini. Muat manual lewat UI adalah
  jalurnya.

## Belum teruji

- Persistensi ekstensi sesudah Burp ditutup dan dinyalakan ulang
  (apakah langkah 4 perlu diulang tiap boot). Uji pada sesi berikutnya;
  sampai terbukti, anggap langkah 4 bagian dari prosedur boot.
