#!/data/data/com.termux/files/usr/bin/bash
# start-mining.sh — Mulai mining Unmineable di Termux (pintasan).
# Pakai: bash start-mining.sh
# Syarat: sudah jalankan unmineable-install.sh sekali.
set -euo pipefail
MINER="$HOME/unmineable-miner/unmineable-miner.sh"
if [ ! -x "$MINER" ]; then
    echo "[ERROR] Miner belum terpasang di $HOME/unmineable-miner"
    echo "Jalankan dulu: bash unmineable-install.sh"
    exit 1
fi
exec "$MINER" start
