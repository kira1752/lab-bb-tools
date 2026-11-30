#!/usr/bin/env bash
# Bootstrap perkakas lab divisi BB untuk Google Colab.
# Jalan di runtime lokal Colab (/content). Sumber kanonis skrip ini = repo GitHub
# kira1752/lab-bb-tools: sesi baru cukup git clone repo itu lalu jalankan skrip ini,
# tanpa ijin Google apa pun (keputusan pemilik 2026-11-30 22:31, mengganti jalur
# pulih lewat mount Drive yang memicu prompt klik angka verifikasi berulang).
# Drive hanya salinan pasif opsional, bukan jalur pulih.
# Idempoten: aman dijalankan ulang di sesi baru. Gagal satu alat tidak menghentikan sisanya.
# Dipakai skill: attack-surface-recon, source-leak-hunt, web-attack-methods,
# component-vuln-intel, proxy-tool-bootstrap, zero-day-derivation, bb-blackboard-os.
set -u
TOOLS=/content/tools
BIN=$TOOLS/bin
mkdir -p "$BIN" "$TOOLS/src"
export PATH="$BIN:$PATH"
LOG=$TOOLS/pasang.log
: > "$LOG"
say() { echo "[pasang] $*" | tee -a "$LOG"; }

say "apt dasar"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >>"$LOG" 2>&1
apt-get install -y -qq nmap whois dnsutils jq unzip tar git curl python3-pip >>"$LOG" 2>&1 || say "apt sebagian gagal, lanjut"

dl_gh() {
  local repo="$1" pat="$2" name="$3"
  if [ -x "$BIN/$name" ]; then say "$name sudah ada"; return 0; fi
  local url
  url=$(curl -s "https://api.github.com/repos/$repo/releases/latest" | grep -o '"browser_download_url": *"[^"]*"' | grep -iv 'sha256\|checksum' | grep -i "$pat" | head -1 | cut -d'"' -f4)
  if [ -z "$url" ]; then say "GAGAL url $name"; return 1; fi
  local tmp
  tmp=$(mktemp -d)
  curl -sL "$url" -o "$tmp/pkg" || { say "GAGAL unduh $name"; rm -rf "$tmp"; return 1; }
  case "$url" in
    *.zip) unzip -o -q "$tmp/pkg" -d "$tmp/x" ;;
    *.tar.gz|*.tgz) mkdir -p "$tmp/x"; tar -xzf "$tmp/pkg" -C "$tmp/x" ;;
    *) mkdir -p "$tmp/x"; cp "$tmp/pkg" "$tmp/x/$name" ;;
  esac
  local f
  f=$(find "$tmp/x" -type f -name "$name" | head -1)
  if [ -z "$f" ]; then f=$(find "$tmp/x" -type f | head -1); fi
  if [ -n "$f" ]; then install -m755 "$f" "$BIN/$name"; say "OK $name"; else say "GAGAL ekstrak $name"; fi
  rm -rf "$tmp"
}

say "perkakas rilis GitHub"
dl_gh projectdiscovery/subfinder "linux_amd64.zip" subfinder
dl_gh projectdiscovery/httpx "linux_amd64.zip" httpx
dl_gh projectdiscovery/naabu "linux_amd64.zip" naabu
dl_gh projectdiscovery/katana "linux_amd64.zip" katana
dl_gh projectdiscovery/dnsx "linux_amd64.zip" dnsx
dl_gh projectdiscovery/nuclei "linux_amd64.zip" nuclei
dl_gh projectdiscovery/interactsh "linux_amd64.zip" interactsh-client
dl_gh ffuf/ffuf "linux_amd64.tar.gz" ffuf
dl_gh lc/gau "linux_amd64.tar.gz" gau
dl_gh gitleaks/gitleaks "linux_x64.tar.gz" gitleaks
# dalfox: daftar aset rilisnya besar dan jawaban API rawan terpotong di tengah,
# jadi URL unduhan dibangun langsung dari tag rilis terakhir (redirect ramping).
if [ -x "$BIN/dalfox" ]; then
  say "dalfox sudah ada"
else
  dtag=$(curl -sI "https://github.com/hahwul/dalfox/releases/latest" | tr -d '\r' | grep -i '^location:' | sed 's/.*\///')
  durl="https://github.com/hahwul/dalfox/releases/download/$dtag/dalfox-$dtag-linux-x86_64.tar.gz"
  dtmp=$(mktemp -d)
  if [ -n "$dtag" ] && curl -sL "$durl" -o "$dtmp/pkg"; then
    mkdir -p "$dtmp/x"
    tar -xzf "$dtmp/pkg" -C "$dtmp/x"
    df=$(find "$dtmp/x" -type f -name dalfox | head -1)
    if [ -n "$df" ]; then
      install -m755 "$df" "$BIN/dalfox"
      say "dalfox terpasang $dtag"
    else
      say "GAGAL ekstrak dalfox"
    fi
  else
    say "GAGAL url dalfox"
  fi
  rm -rf "$dtmp"
fi
dl_gh owasp-amass/amass "linux_amd64.tar.gz" amass

say "sqlmap dari git"
if [ ! -d "$TOOLS/src/sqlmap" ]; then
  git clone --depth 1 -q https://github.com/sqlmapproject/sqlmap "$TOOLS/src/sqlmap" >>"$LOG" 2>&1
fi
ln -sf "$TOOLS/src/sqlmap/sqlmap.py" "$BIN/sqlmap"

say "semgrep dari pip"
pip install -q semgrep >>"$LOG" 2>&1 || say "semgrep gagal, lanjut"

say "template nuclei"
nuclei -update-templates >>"$LOG" 2>&1 || say "template nuclei gagal, lanjut"

say "SecLists subset Discovery"
if [ ! -d "$TOOLS/src/SecLists" ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/danielmiessler/SecLists "$TOOLS/src/SecLists" >>"$LOG" 2>&1
  git -C "$TOOLS/src/SecLists" sparse-checkout set Discovery >>"$LOG" 2>&1 || say "sparse SecLists gagal, lanjut"
fi

say "node untuk dekode bundle JS"
if ! command -v node >/dev/null 2>&1; then
  curl -sL https://nodejs.org/dist/v20.18.1/node-v20.18.1-linux-x64.tar.xz -o /tmp/node.tar.xz
  tar -xJf /tmp/node.tar.xz -C "$TOOLS"
  ln -sf "$TOOLS/node-v20.18.1-linux-x64/bin/node" "$BIN/node"
  ln -sf "$TOOLS/node-v20.18.1-linux-x64/bin/npm" "$BIN/npm"
fi

say "verifikasi"
{
  for t in nmap whois dig jq subfinder httpx naabu katana dnsx nuclei interactsh-client ffuf gau gitleaks dalfox amass sqlmap semgrep node; do
    if command -v "$t" >/dev/null 2>&1; then echo "$t: ADA"; else echo "$t: TIDAK ADA"; fi
  done
} | tee "$TOOLS/STATUS.txt"
say "selesai"
