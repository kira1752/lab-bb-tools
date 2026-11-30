#!/usr/bin/env bash
# pasang-rscan.sh — bangun rscan dari salinan sumber TERAUDIT (folder rscan/
# di repo ini) di Colab. Perkakas red team: HANYA jalan di Colab.
#
# Adopsi: perintah pemilik 2026-12-01. Lihat rscan/SUMBER-TERAUDIT.txt.
# Yang ditegakkan skrip ini:
#   1. Setiap berkas sumber diverifikasi sha256 lawan BERKAS-SHA256.txt
#      sebelum membangun; ketidakcocokan menghentikan skrip.
#   2. Toolchain Go dipin versi + sha256 (go.dev); unduhan yang hash-nya
#      tidak cocok menghentikan skrip.
#   3. Biner dibangun dari sumber, tidak pernah mengunduh biner rilis.
set -u
TOOLS=/content/tools
SRC="$(cd "$(dirname "$0")" && pwd)/rscan"
GOVER=go1.26.11
GOSHA=9849f4e04ee35303714e34fbc3ac8ab44ea3e448a95aa182f91e3b9b79c710ec
say(){ echo "[rscan] $*"; }
mkdir -p "$TOOLS/bin"

# 1. verifikasi sumber teraudit, per berkas
if (cd "$SRC" && sha256sum -c BERKAS-SHA256.txt --quiet); then
  say "sumber terverifikasi: $(grep -c . "$SRC/BERKAS-SHA256.txt") berkas"
else
  say "HASH SUMBER TIDAK COCOK, berhenti"
  exit 1
fi

# 2. toolchain Go terpin
if [ ! -x "$TOOLS/go/bin/go" ]; then
  say "memasang $GOVER"
  cd /tmp
  curl -fsSLO "https://go.dev/dl/${GOVER}.linux-amd64.tar.gz" || exit 1
  echo "${GOSHA}  ${GOVER}.linux-amd64.tar.gz" | sha256sum -c - || exit 1
  rm -rf "$TOOLS/go"
  tar -C "$TOOLS" -xzf "${GOVER}.linux-amd64.tar.gz" || exit 1
fi
export PATH="$TOOLS/go/bin:$PATH"
export GOPATH="$TOOLS/gopath"
export GOCACHE="$TOOLS/gocache"
say "go: $(go version)"

# 3. bangun dari sumber
cd "$SRC" || exit 1
go build -o "$TOOLS/bin/rscan" ./cmd/rscan || exit 1
go build -o "$TOOLS/bin/rscan-testapp" ./cmd/rscan-testapp || exit 1
{ echo "rscan terpasang: $(date -Is)"
  ls -la "$TOOLS/bin/rscan" "$TOOLS/bin/rscan-testapp"
} > "$TOOLS/STATUS-RSCAN.txt"
say "selesai, status di $TOOLS/STATUS-RSCAN.txt"
