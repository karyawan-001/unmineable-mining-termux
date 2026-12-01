#!/data/data/com.termux/files/usr/bin/bash
# stop-mining.sh — Hentikan mining Unmineable di Termux (pintasan).
# Pakai: bash stop-mining.sh
set -euo pipefail
MINER="$HOME/unmineable-miner/unmineable-miner.sh"
if [ ! -x "$MINER" ]; then
    echo "Miner tidak ditemukan di $HOME/unmineable-miner — mungkin memang belum terpasang."
    pkill -f xmrig-bin 2>/dev/null || true
    exit 0
fi
exec "$MINER" stop
