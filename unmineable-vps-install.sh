#!/bin/bash
# ============================================================================
# unmineable-vps-install.sh — Installer mining Unmineable (XMRig RandomX) di VPS
# ----------------------------------------------------------------------------
# Untuk: VPS Linux Ubuntu 22.04 / 24.04 atau Debian 12, x86_64, tanpa root? 
# Perlu sudo / root untuk install package + systemd service.
# (Kalau VPS kamu bukan Ubuntu/Debian, ganti apt dengan package manager-nya.)
#
# Yang dilakukan (otomatis):
#   1. apt update + install: git, build-essential, cmake, libuv1-dev,
#      libssl-dev, libhwloc-dev, tmux, jq, curl, wget
#   2. Clone XMRig resmi (github.com/xmrig/xmrig), compile
#      (cmake .., make -j$(nproc) — 5-15 menit di VPS)
#   3. Salin binary + config ke /opt/unmineable-miner
#   4. Buat systemd service unmineable-miner.service:
#      - auto-start saat VPS restart
#      - auto-restart kalau miner crash (Restart=always, 10 detik)
#      - log ke journalctl
#   5. Buat watchdog script + systemd timer tiap 60 detik:
#      - restart kalau tidak ada share "accepted" 2x cek berturut-turut
#      - (tidak ada pengaman suhu/baterai di VPS — tidak relevan)
#
# PAKAI CONFIG YANG SAMA:
#   unmineable-config.conf — isi PAYOUT_COIN + WALLET + WORKER dulu,
#   atau isi saat installer bertanya.
#
# PERINGATAN PENTING — BACA DULU:
#   1. BANYAK provider VPS MELARANG mining di TOS-nya (DigitalOcean,
#      Vultr, Linode, AWS, GCP, dll). Akun bisa di-suspend / dihapus
#      dan saldo hangus. Cek TOS provider kamu SEBELUM mining.
#      Provider yang biasanya toleran: Contabo, Hetzner (cek TOS terbaru),
#      atau VPS khusus mining. Jangan mining di free trial / kredit gratis
#      kalau TOS-nya melarang — bisa kena banned.
#   2. Mining RandomX di VPS BIASANYA TIDAK UNTUNG kalau VPS-nya berbayar.
#      Contoh kasar: VPS 4 vCPU ~ Rp 70-150rb/bulan, hasil mining XMR
#      di 4 vCPU (~1000-2000 H/s) cuma ~$1-3/bulan. Jadi rugi.
#      VPS baru masuk akal kalau: VPS-nya sudah dibayar untuk keperluan
#      lain dan CPU-nya nganggur, atau kamu dapat VPS gratis / sangat murah.
#   3. Jangan pernah masukkan seed phrase / private key. Hanya alamat
#      wallet PUBLIK.
# ============================================================================

set -e
trap 'echo "[ERROR] Gagal di baris $LINENO. Cek pesan error di atas."; exit 1' ERR

INSTALL_DIR="/opt/unmineable-miner"
CONFIG_FILE="$INSTALL_DIR/unmineable-config.conf"
SERVICE_FILE="/etc/systemd/system/unmineable-miner.service"
WATCHDOG_SCRIPT="$INSTALL_DIR/watchdog.sh"

echo "=== Unmineable Miner — Installer VPS (Ubuntu/Debian) ==="
echo "Folder install: $INSTALL_DIR"
echo ""

# --- Cek root / sudo ---------------------------------------------------------
if [ "$EUID" -ne 0 ]; then
    echo "[INFO] Bukan root — pakai sudo untuk apt + systemd."
    SUDO="sudo"
else
    SUDO=""
fi

# --- 1. Dependensi -----------------------------------------------------------
echo "[1/5] Update apt dan install dependensi..."
$SUDO apt update -y
$SUDO apt install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev tmux jq curl wget

# --- 2. Siapkan folder ---------------------------------------------------------
echo "[2/5] Siapkan folder $INSTALL_DIR..."
$SUDO mkdir -p "$INSTALL_DIR/logs"
$SUDO chown -R "$USER:$USER" "$INSTALL_DIR" 2>/dev/null || true

# --- 3. Clone + compile XMRig --------------------------------------------------
echo "[3/5] Ambil XMRig resmi..."
if [ -d "$INSTALL_DIR/xmrig/.git" ]; then
    cd "$INSTALL_DIR/xmrig"
    git pull --ff-only || echo "[PERINGATAN] git pull gagal, lanjut dengan kode yang ada."
else
    git clone https://github.com/xmrig/xmrig.git "$INSTALL_DIR/xmrig"
    cd "$INSTALL_DIR/xmrig"
fi

echo "Compile XMRig (5-15 menit)..."
mkdir -p build
cd build
cmake ..
make -j"$(nproc)" 2>&1 | tee "$INSTALL_DIR/logs/build.log"

if [ ! -x "$INSTALL_DIR/xmrig/build/xmrig" ]; then
    echo "[ERROR] Binary xmrig tidak ditemukan setelah compile."
    echo "Lihat log: $INSTALL_DIR/logs/build.log"
    exit 1
fi
cp -f "$INSTALL_DIR/xmrig/build/xmrig" "$INSTALL_DIR/xmrig-bin"
chmod +x "$INSTALL_DIR/xmrig-bin"
"$INSTALL_DIR/xmrig-bin" --version 2>&1 | head -n 5 || true

# --- 4. Config -------------------------------------------------------------------
echo "[4/5] Siapkan config..."
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/unmineable-config.conf" ]; then
    if [ -f "$CONFIG_FILE" ]; then
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE.example"
        echo "Config lama dipertahankan. Contoh baru: $CONFIG_FILE.example"
    else
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE"
    fi
else
    echo "[PERINGATAN] unmineable-config.conf tidak ditemukan di $SCRIPT_DIR"
    exit 1
fi

# Isi config (interaktif, boleh dilewati dengan Enter)
# shellcheck disable=SC1090
source "$CONFIG_FILE" || true
echo "Koin payout (BTC/ETH/DOGE/SHIB/USDT/dll) [${PAYOUT_COIN:-BTC}]:"
read -r INPUT_COIN || true
[ -n "$INPUT_COIN" ] && PAYOUT_COIN="$INPUT_COIN"
echo "Alamat wallet $PAYOUT_COIN kamu (alamat PUBLIK saja) [${WALLET:-}]:"
read -r INPUT_WALLET || true
[ -n "$INPUT_WALLET" ] && WALLET="$INPUT_WALLET"
echo "Nama worker (huruf/angka/_ saja, contoh: vps1) [${WORKER:-vps1}]:"
read -r INPUT_WORKER || true
[ -n "$INPUT_WORKER" ] && WORKER="$INPUT_WORKER"

sed -i "s|^PAYOUT_COIN=.*|PAYOUT_COIN=\"${PAYOUT_COIN:-BTC}\"|" "$CONFIG_FILE"
sed -i "s|^WALLET=.*|WALLET=\"${WALLET:-[ALAMAT_WALLET_SAYA]}\"|" "$CONFIG_FILE"
sed -i "s|^WORKER=.*|WORKER=\"${WORKER:-vps1}\"|" "$CONFIG_FILE"

if [ "${WALLET:-}" = "[ALAMAT_WALLET_SAYA]" ] || [ -z "${WALLET:-}" ]; then
    echo ""
    echo "[PENTING] Wallet masih placeholder — service TIDAK akan di-start."
    echo "Edit dulu: sudo nano $CONFIG_FILE, lalu: sudo systemctl start unmineable-miner"
    echo "File service tetap dibuat, tapi belum di-enable."
    WALLET_KOSONG=1
else
    WALLET_KOSONG=0
fi

# --- 5. Systemd service + watchdog -----------------------------------------------
echo "[5/5] Buat systemd service + watchdog..."

# Script jalan miner (dibaca config, bangun user pool, jalankan xmrig)
cat > "$INSTALL_DIR/run-miner.sh" << 'EOF'
#!/bin/bash
# Dijalankan oleh systemd. Baca config, lalu jalankan xmrig (foreground).
set -e
DIR="/opt/unmineable-miner"
# shellcheck disable=SC1090
source "$DIR/unmineable-config.conf"
THREADS="${THREADS:-auto}"
if [ "$THREADS" = "auto" ]; then
    TOTAL=$(nproc 2>/dev/null || echo 2)
    if [ "$TOTAL" -ge 6 ]; then THREADS=$((TOTAL - 2));
    elif [ "$TOTAL" -ge 3 ]; then THREADS=$((TOTAL - 1));
    else THREADS=1; fi
fi
USER_POOL="${PAYOUT_COIN}:${WALLET}.${WORKER}"
[ -n "${REFERRAL_CODE:-}" ] && USER_POOL="$USER_POOL #${REFERRAL_CODE}"
exec "$DIR/xmrig-bin" -o "${POOL:-rx.unmineable.com:3333}" -a "${ALGO:-rx/0}" \
  -u "$USER_POOL" -p "${POOL_PASSWORD:-x}" -k -t "$THREADS" --cpu-no-yield
EOF
chmod +x "$INSTALL_DIR/run-miner.sh"

# Watchdog: cek log systemd, restart kalau 10 menit tidak ada accepted
cat > "$WATCHDOG_SCRIPT" << 'EOF'
#!/bin/bash
# Watchdog Unmineable VPS — dijalankan systemd timer tiap 60 detik.
# Restart service kalau 10 menit terakhir tidak ada share "accepted".
LOG="/opt/unmineable-miner/logs/watchdog.log"
mkdir -p "$(dirname "$LOG")"
if ! systemctl is-active --quiet unmineable-miner.service; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Service tidak jalan — lewati (mungkin sengaja di-stop)." >> "$LOG"
    exit 0
fi
if journalctl -u unmineable-miner.service --since "10 minutes ago" 2>/dev/null | grep -qi "accepted"; then
    exit 0
fi
# Cek 2x berturut-turut sebelum restart (file flag)
if [ -f /tmp/unmineable-no-share-flag ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Tidak ada accepted 2x cek — restart service." >> "$LOG"
    rm -f /tmp/unmineable-no-share-flag
    systemctl restart unmineable-miner.service
else
    touch /tmp/unmineable-no-share-flag
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Belum ada accepted — pantau 1x lagi." >> "$LOG"
fi
EOF
chmod +x "$WATCHDOG_SCRIPT"

# Service miner
$SUDO tee "$SERVICE_FILE" > /dev/null << 'EOF'
[Unit]
Description=Unmineable Miner (XMRig RandomX)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/opt/unmineable-miner/run-miner.sh
Restart=always
RestartSec=10
# Batasi CPU supaya VPS tidak 100% terus dan tidak kena suspend provider:
# Uncomment baris di bawah kalau mau batasi ke 80% CPU.
# CPUQuota=80%
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Timer watchdog
$SUDO tee /etc/systemd/system/unmineable-watchdog.timer > /dev/null << 'EOF'
[Unit]
Description=Unmineable watchdog tiap 60 detik

[Timer]
OnBootSec=2min
OnUnitActiveSec=60s
Unit=unmineable-watchdog.service

[Install]
WantedBy=timers.target
EOF
$SUDO tee /etc/systemd/system/unmineable-watchdog.service > /dev/null << 'EOF'
[Unit]
Description=Unmineable watchdog check

[Service]
Type=oneshot
ExecStart=/opt/unmineable-miner/watchdog.sh
EOF

$SUDO systemctl daemon-reload
$SUDO systemctl enable unmineable-watchdog.timer
$SUDO systemctl start unmineable-watchdog.timer

echo ""
echo "=== INSTALL SELESAI ==="
echo "Folder  : $INSTALL_DIR"
echo "Config  : $CONFIG_FILE"
echo "Service : unmineable-miner.service"
echo "Pool    : rx.unmineable.com:3333 (RandomX)"
echo "Payout  : ${PAYOUT_COIN:-BTC} -> ${WALLET:-[ALAMAT_WALLET_SAYA]}"
echo ""
if [ "$WALLET_KOSONG" -eq 1 ]; then
    echo "Isi wallet dulu, lalu:"
    echo "  sudo nano $CONFIG_FILE"
    echo "  sudo systemctl enable --now unmineable-miner"
else
    $SUDO systemctl enable --now unmineable-miner
    echo "Miner sudah di-start otomatis."
fi
echo ""
echo "Perintah penting:"
echo "  sudo systemctl status unmineable-miner   # cek status"
echo "  sudo journalctl -u unmineable-miner -f   # lihat log live"
echo "  sudo systemctl stop unmineable-miner     # berhenti"
echo "  sudo systemctl restart unmineable-miner  # restart"
echo "  htop                                     # cek CPU (install dulu kalau belum ada)"
echo ""
echo "Cek saldo: https://unmineable.com/coins/${PAYOUT_COIN:-BTC}?address=${WALLET:-}"
