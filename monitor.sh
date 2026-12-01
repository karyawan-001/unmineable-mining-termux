#!/data/data/com.termux/files/usr/bin/bash
# monitor.sh — Pantau mining Unmineable di Termux (status + log).
# Pakai: bash monitor.sh
set -euo pipefail
MINER="$HOME/unmineable-miner/unmineable-miner.sh"
if [ ! -x "$MINER" ]; then
    echo "[ERROR] Miner belum terpasang di $HOME/unmineable-miner"
    echo "Jalankan dulu: bash unmineable-install.sh"
    exit 1
fi
"$MINER" status
echo ""
echo "--- Log miner (20 baris terakhir, tekan Ctrl+C untuk keluar dari tail) ---"
LOG="$HOME/unmineable-miner/logs/miner.log"
if [ -f "$LOG" ]; then
    tail -n 20 "$LOG"
else
    echo "(log miner belum ada — miner belum pernah jalan)"
fi
