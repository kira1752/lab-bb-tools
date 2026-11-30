#!/usr/bin/env bash
# pasang-burp-mcp.sh — pasang Burp Suite Community + ekstensi MCP burp-mcp-full di Colab
#
# Ekstensi dibangun dari salinan sumber TERAUDIT (folder burp-mcp-full/ di repo ini).
# Vonis keamanan: LOLOS BERSYARAT, 2026-12-01 (audit sumber independen + vonis Manager).
# Syarat yang ditegakkan skrip ini:
#   1. Setiap berkas sumber diverifikasi sha256 lawan BERKAS-SHA256.txt sebelum membangun.
#   2. Tiga jar Maven dipin sha256; unduhan yang hash-nya tidak cocok menghentikan skrip.
#      (lib/ diisi lebih dulu supaya build.sh bawaan tidak mengunduh apa pun sendiri.)
#   3. Server MCP hanya mengikat 127.0.0.1 dengan token Bearer acak per sesi
#      (berkas ~/.burp-mcp-token, izin 0600, dibuat ekstensi sendiri; tidak pernah dicetak).
# Jalankan sesudah pasang-tools-berat.sh (butuh JDK 21; skrip memasangnya bila belum ada).
set -u
TOOLS=/content/tools
BURPDIR="$TOOLS/burp"
SRC="$(cd "$(dirname "$0")" && pwd)/burp-mcp-full"
say(){ echo "[burp-mcp] $*"; }

# 1. perkakas sistem: JDK 21 + layar virtual untuk Burp
if ! command -v javac >/dev/null 2>&1; then
  say "memasang openjdk-21-jdk-headless"
  apt-get update -qq && apt-get install -y -qq openjdk-21-jdk-headless >/dev/null 2>&1
fi
if ! command -v Xvfb >/dev/null 2>&1 || ! command -v openbox >/dev/null 2>&1 || ! command -v fc-list >/dev/null 2>&1; then
  apt-get update -qq && apt-get install -y -qq xvfb xdotool imagemagick openbox fontconfig fonts-dejavu-core >/dev/null 2>&1
fi
say "java: $(java -version 2>&1 | head -1)"

# 2. verifikasi sumber teraudit, per berkas (sha256sum -c; urutan dan locale tidak berpengaruh)
if (cd "$SRC" && sha256sum -c BERKAS-SHA256.txt --quiet); then
  say "semua berkas sumber COCOK dengan salinan teraudit ($(wc -l < "$SRC/BERKAS-SHA256.txt") berkas)"
else
  say "BAHAYA: ada berkas sumber yang TIDAK cocok, berhenti"
  (cd "$SRC" && sha256sum -c BERKAS-SHA256.txt) | grep -v ': OK$' | head -5
  exit 1
fi

# 3. jar Maven terpin (diunduh dari repo1.maven.org, diverifikasi sha256)
mkdir -p "$SRC/lib"
pin(){
  if [ -f "$SRC/lib/$1" ] && echo "$3  $SRC/lib/$1" | sha256sum -c - >/dev/null 2>&1; then
    say "$1 sudah ada, hash cocok"
    return 0
  fi
  curl -sL -o "$SRC/lib/$1" "$2"
  if echo "$3  $SRC/lib/$1" | sha256sum -c - >/dev/null 2>&1; then
    say "$1 terunduh, hash cocok"
  else
    say "BAHAYA: hash $1 tidak cocok, berhenti"
    exit 1
  fi
}
pin montoya-api.jar https://repo1.maven.org/maven2/net/portswigger/burp/extensions/montoya-api/2025.5/montoya-api-2025.5.jar 72189ffd322763dcf182accb5e742948d6bc203f22e4dce934fb70f9290de57c
pin gson.jar https://repo1.maven.org/maven2/com/google/code/gson/gson/2.11.0/gson-2.11.0.jar 57928d6e5a6edeb2abd3770a8f95ba44dce45f3b23b7a9dc2b309c581552a78b
pin nanohttpd.jar https://repo1.maven.org/maven2/org/nanohttpd/nanohttpd/2.3.1/nanohttpd-2.3.1.jar de864c47818157141a24c9acb36df0c47d7bf15b7ff48c90610f3eb4e5df0e58

# 4. bangun ekstensi (build.sh melewati unduhan karena lib/ sudah terisi dan terverifikasi)
(cd "$SRC" && bash build.sh) || { say "bangun ekstensi GAGAL"; exit 1; }
EXTJAR="$SRC/build/libs/burp-mcp-full.jar"
[ -f "$EXTJAR" ] || { say "jar ekstensi tidak terbentuk"; exit 1; }
say "ekstensi terbangun: $EXTJAR"
say "sha256 ekstensi: $(sha256sum "$EXTJAR" | cut -d' ' -f1)"

# 5. Burp Suite Community lewat pemasang Linux resmi (membawa JRE bawaan PortSwigger).
# Jar mandiri + JRE sistem Ubuntu terbukti gagal di Colab: log Burp sendiri memperingatkan
# "Your JRE appears to be version 21.0.12.1 from Ubuntu. Burp has not been fully tested on
# this platform", lalu UI mati di initialiseToolsUi sebelum config pengguna sempat ditulis.
mkdir -p "$BURPDIR"
if [ ! -x "$BURPDIR/app/BurpSuiteCommunity" ]; then
  if [ ! -f "$BURPDIR/burpsuite_community_linux.sh" ]; then
    say "mengunduh pemasang Burp Suite Community (Linux)"
    curl -sL -o "$BURPDIR/burpsuite_community_linux.sh" "https://portswigger.net/burp/releases/download?product=community&type=Linux"
  fi
  chmod +x "$BURPDIR/burpsuite_community_linux.sh"
  say "memasang Burp (mode senyap install4j)"
  "$BURPDIR/burpsuite_community_linux.sh" -q -dir "$BURPDIR/app" || { say "pemasang Burp GAGAL"; exit 1; }
fi
say "sha256 pemasang burp: $(sha256sum "$BURPDIR/burpsuite_community_linux.sh" | cut -d' ' -f1)"
ls "$BURPDIR/app" | head -5

# 6. konfigurasi pemuat ekstensi + peluncur
cat > "$BURPDIR/burp-user-config.json" <<JSON
{ "user_options": { "extensibility": { "extensions": [ { "extension_file": "$EXTJAR", "extension_type": "java", "loaded": true } ] } } }
JSON
mkdir -p "$TOOLS/bin"
cat > "$TOOLS/bin/burp-mcp-start" <<'EOS'
#!/usr/bin/env bash
# burp-mcp-start — nyalakan Xvfb + Burp dengan ekstensi MCP, tunggu endpoint kesehatan
TOOLS=/content/tools
BURPDIR="$TOOLS/burp"
LOG="$BURPDIR/burp.log"
if ! pgrep -f 'Xvfb :99' >/dev/null 2>&1; then
  Xvfb :99 -screen 0 1280x900x24 >/dev/null 2>&1 &
  sleep 2
fi
export DISPLAY=:99
pgrep -f 'openbox' >/dev/null 2>&1 || { openbox >/dev/null 2>&1 & sleep 1; }
if pgrep -f 'tools/burp/app' >/dev/null 2>&1; then
  echo "burp sudah berjalan"
else
  # stdin diberi "y" permanen: menjawab prompt lisensi jalan-pertama di konsol;
  # sesudah lisensi diterima Burp, prompt tidak muncul lagi dan "y" ini tidak berpengaruh.
  # Biner pemasang resmi dipakai karena membawa JRE bawaan PortSwigger yang teruji.
  nohup "$BURPDIR/app/BurpSuiteCommunity" --user-config-file="$BURPDIR/burp-user-config.json" >"$LOG" 2>&1 <<< $'y\n' &
  echo "burp diluncurkan, log: $LOG"
fi
TOK=""
for i in $(seq 1 45); do
  if [ -f ~/.burp-mcp-token ]; then
    TOK=$(cat ~/.burp-mcp-token)
    break
  fi
  sleep 2
done
if [ -n "$TOK" ]; then
  echo "token MCP ditemukan di ~/.burp-mcp-token"
  curl -s -H "Authorization: Bearer $TOK" http://127.0.0.1:9876/health
  echo
else
  echo "token MCP belum muncul dalam 60 detik; periksa $LOG dan layar :99"
fi
EOS
chmod +x "$TOOLS/bin/burp-mcp-start"

# 7. ringkasan status
{
  echo "STATUS-BURP $(date -Is)"
  echo "verifikasi_berkas: BERKAS-SHA256.txt COCOK ($(wc -l < "$SRC/BERKAS-SHA256.txt") berkas)"
  echo "ekstensi_jar_sha256: $(sha256sum "$EXTJAR" | cut -d' ' -f1)"
  echo "pemasang_burp_sha256: $(sha256sum "$BURPDIR/burpsuite_community_linux.sh" | cut -d' ' -f1)"
  echo "peluncur: $TOOLS/bin/burp-mcp-start"
} > "$TOOLS/STATUS-BURP.txt"
cat "$TOOLS/STATUS-BURP.txt"
say "selesai. Nyalakan dengan: $TOOLS/bin/burp-mcp-start"
