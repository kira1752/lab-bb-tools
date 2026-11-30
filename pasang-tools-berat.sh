#!/usr/bin/env bash
# Rak berat lab BB untuk Google Colab: perkakas di luar bootstrap web/recon dasar.
# Jalankan HANYA saat front memang butuh keluarga ini (biner/mobile, AD, cloud);
# sesi Colab fana, jadi pasang per kebutuhan, bukan semuanya di muka.
# Sumber kanonis = repo GitHub kira1752/lab-bb-tools (jalur pulih tanpa ijin
# Google; keputusan pemilik 2026-11-30 22:31). Drive hanya salinan pasif opsional.
# Idempoten; gagal satu alat tidak menghentikan sisanya.
set -u
TOOLS=/content/tools
BIN=$TOOLS/bin
mkdir -p "$BIN" "$TOOLS/src"
export PATH="$BIN:$PATH"
LOG=$TOOLS/pasang-berat.log
: > "$LOG"
say() { echo "[pasang-berat] $*" | tee -a "$LOG"; }

# === Keluarga biner dan mobile (pasangan skill binary-mobile-reversing) ===
say "JDK untuk Ghidra dan jadx"
if ! java -version >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >>"$LOG" 2>&1
  apt-get install -y -qq openjdk-21-jdk-headless >>"$LOG" 2>&1 || say "JDK gagal, Ghidra dan jadx dilewati"
fi

say "Ghidra (headless + GUI dari rilis resmi GitHub)"
if [ ! -d "$TOOLS/ghidra" ]; then
  url=$(curl -s "https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest" | grep -o '"browser_download_url": *"[^"]*"' | grep -i 'ghidra_.*_PUBLIC_.*\.zip' | head -1 | cut -d'"' -f4)
  if [ -n "$url" ]; then
    curl -sL "$url" -o /tmp/ghidra.zip && unzip -o -q /tmp/ghidra.zip -d "$TOOLS" && mv "$TOOLS"/ghidra_*_PUBLIC "$TOOLS/ghidra" && say "OK ghidra"
  else
    say "GAGAL url ghidra"
  fi
fi
ln -sf "$TOOLS/ghidra/support/analyzeHeadless" "$BIN/ghidra-headless" 2>/dev/null

say "jadx dan apktool (reversing Android)"
if [ ! -x "$BIN/jadx" ]; then
  url=$(curl -s "https://api.github.com/repos/skylot/jadx/releases/latest" | grep -o '"browser_download_url": *"[^"]*"' | grep -i 'jadx-.*\.zip' | grep -v gui | head -1 | cut -d'"' -f4)
  if [ -n "$url" ]; then
    mkdir -p "$TOOLS/jadx" && curl -sL "$url" -o /tmp/jadx.zip && unzip -o -q /tmp/jadx.zip -d "$TOOLS/jadx" && ln -sf "$TOOLS/jadx/bin/jadx" "$BIN/jadx" && say "OK jadx"
  else
    say "GAGAL url jadx"
  fi
fi
if [ ! -f "$TOOLS/apktool.jar" ]; then
  url=$(curl -s "https://api.github.com/repos/iBotPeaches/Apktool/releases/latest" | grep -o '"browser_download_url": *"[^"]*"' | grep -i 'apktool_.*\.jar' | head -1 | cut -d'"' -f4)
  if [ -n "$url" ]; then
    curl -sL "$url" -o "$TOOLS/apktool.jar"
    printf '#!/bin/sh\nexec java -jar %s/apktool.jar "$@"\n' "$TOOLS" > "$BIN/apktool"
    chmod +x "$BIN/apktool"
    say "OK apktool"
  else
    say "GAGAL url apktool"
  fi
fi

# === Keluarga Active Directory (pasangan skill active-directory-attack) ===
say "impacket, NetExec, BloodHound collector (pip)"
pip install -q impacket >>"$LOG" 2>&1 || say "impacket gagal, cek log"
pip install -q bloodhound >>"$LOG" 2>&1 || say "bloodhound gagal, cek log"
pip install -q git+https://github.com/Pennyw0rth/NetExec.git >>"$LOG" 2>&1 || say "netexec gagal, cek log"

# === Keluarga cloud (pasangan skill cloud-attack-methods) ===
say "Pacu (AWS) dan Prowler"
if [ ! -d "$TOOLS/src/pacu" ]; then
  git clone --depth 1 -q https://github.com/RhinoSecurityLabs/pacu "$TOOLS/src/pacu" >>"$LOG" 2>&1
  pip install -q -r "$TOOLS/src/pacu/requirements.txt" >>"$LOG" 2>&1 || say "dependensi Pacu sebagian gagal"
fi
pip install -q prowler >>"$LOG" 2>&1 || say "prowler gagal, lanjut"

# === Metasploit + hydra + hashcat (perintah pemilik 2026-11-30 21:36: pasang SEMUA) ===
say "hydra dan hashcat dari apt"
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq hydra hashcat >>"$LOG" 2>&1 || say "hydra/hashcat sebagian gagal, cek log"

say "Metasploit dari installer resmi Rapid7 (besar, beberapa menit)"
if ! command -v msfconsole >/dev/null 2>&1; then
  curl -s https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb > /tmp/msfinstall
  chmod +x /tmp/msfinstall
  /tmp/msfinstall >>"$LOG" 2>&1 || say "metasploit gagal, cek log"
fi

say "verifikasi"
{
  for t in ghidra-headless jadx apktool nxc bloodhound-python prowler msfconsole msfvenom hydra hashcat; do
    if command -v "$t" >/dev/null 2>&1; then echo "$t: ADA"; else echo "$t: TIDAK ADA"; fi
  done
  if python3 -c "import impacket" >/dev/null 2>&1; then echo "impacket: ADA"; else echo "impacket: TIDAK ADA"; fi
  if [ -d "$TOOLS/src/pacu" ]; then echo "pacu: ADA"; else echo "pacu: TIDAK ADA"; fi
} | tee "$TOOLS/STATUS-BERAT.txt"
say "selesai"
