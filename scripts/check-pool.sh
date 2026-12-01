#!/data/data/com.termux/files/usr/bin/bash
# check-pool.sh — Cek koneksi ke pool Unmineable (tanpa mining).
# Pakai: bash scripts/check-pool.sh
# Mengecek DNS + koneksi TCP ke rx.unmineable.com di port 3333, 13333, 80, 443.
# Kalau semua gagal: cek internet HP / VPN / provider yang memblokir port.
set -uo pipefail
HOST="rx.unmineable.com"
echo "=== Cek koneksi pool Unmineable: $HOST ==="
echo ""
echo "[1] DNS:"
if getent hosts "$HOST" >/dev/null 2>&1; then
    getent hosts "$HOST" | head -n 3
elif command -v nslookup >/dev/null 2>&1; then
    nslookup "$HOST" 2>&1 | grep -A2 "Name:" | head -n 5
else
    echo "  (tidak ada getent/nslookup — lewati cek DNS)"
fi
echo ""
echo "[2] Koneksi TCP (timeout 5 detik per port):"
OK=0
for PORT in 3333 13333 80 443; do
    if timeout 5 bash -c "cat < /dev/null > /dev/tcp/$HOST/$PORT" 2>/dev/null; then
        echo "  port $PORT : OK (bisa terhubung)"
        OK=1
    else
        echo "  port $PORT : GAGAL"
    fi
done
echo ""
if [ "$OK" -eq 1 ]; then
    echo "KESIMPULAN: Pool bisa dijangkau. Kalau miner tetap tidak connect,"
    echo "kemungkinan masalahnya di config (wallet/worker) atau XMRig."
else
    echo "KESIMPULAN: Pool TIDAK bisa dijangkau dari perangkat ini."
    echo "Cek: internet aktif? VPN/proxy memblokir? Provider memblokir port mining?"
    echo "Coba ganti jaringan (Wi-Fi lain / data seluler) lalu jalankan lagi."
fi
