#!/data/data/com.termux/files/usr/bin/bash
# ============================================================================
# unmineable-install.sh — Installer mining Unmineable (XMRig RandomX) di Termux
# ----------------------------------------------------------------------------
# Yang dilakukan script ini (semua otomatis, tanpa konfirmasi manual):
#   1. pkg update + install dependensi: git, build-essential, cmake,
#      libuv, libzmq, libcurl, tmux, jq, termux-api, wget
#   2. Clone XMRig resmi (github.com/xmrig/xmrig) — JANGAN dari repo lain
#   3. Compile XMRig untuk ARM64 (cmake -DWITH_HWLOC=OFF, make)
#      Compile bisa 10-30 menit, tergantung HP. Jangan tutup Termux.
#   4. Salin binary xmrig + miner.sh + config contoh ke ~/unmineable-miner
#   5. Buat auto-start Termux:Boot (~/.termux/boot/) — mining mulai
#      otomatis setelah HP restart (perlu aplikasi Termux:Boot dari F-Droid)
#   6. Tanya PAYOUT_COIN + WALLET + WORKER (boleh kosongkan dulu,
#      nanti edit di unmineable-config.conf)
#
# SYARAT:
#   - Termux dari F-Droid / GitHub (BUKAN Play Store — build Play Store lama)
#   - Aplikasi Termux:API dari F-Droid (untuk baca suhu & baterai)
#   - Aplikasi Termux:Boot dari F-Droid (untuk auto-start, opsional)
#   - HP di-charge saat install + mining, ruang kosong minimal 1 GB
#   - Tidak butuh root.
#
# PERINGATAN JUJUR:
#   - Unmineable sendiri bilang mining di HP tidak didukung (unsupported),
#     aplikasinya hanya untuk monitoring, tidak bisa mining.
#   - Hasil mining di HP sangat kecil (CPU HP ~ ratusan H/s RandomX).
#     Jangan berharap cepat sampai minimum payout — ini untuk belajar /
#     coba-coba, bukan penghasilan utama.
#   - Mining bikin HP panas dan baterai cepat habis. Script ini ada
#     pengaman suhu 42 C / baterai 20%, tapi tetap awasi HP kamu.
#   - Jangan pernah masukkan seed phrase / private key ke mana pun.
#     Yang dibutuhkan hanya alamat wallet PUBLIK.
# ============================================================================

set -e
# Kalau ada perintah gagal, berhenti dan tampilkan baris yang gagal.
trap 'echo "[ERROR] Gagal di baris $LINENO. Cek pesan error di atas."; exit 1' ERR

INSTALL_DIR="$HOME/unmineable-miner"
CONFIG_FILE="$INSTALL_DIR/unmineable-config.conf"
MINER_SCRIPT="$INSTALL_DIR/unmineable-miner.sh"

echo "=== Unmineable Miner — Installer Termux ==="
echo "Folder install: $INSTALL_DIR"
echo ""

# --- 1. Update package + install dependensi ----------------------------------
echo "[1/6] Update package dan install dependensi..."
pkg update -y
pkg install -y git build-essential cmake libuv libzmq libcurl tmux jq termux-api wget

# --- 2. Siapkan folder ---------------------------------------------------------
echo "[2/6] Siapkan folder $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR/logs"
mkdir -p "$HOME/.termux/boot"

# --- 3. Clone / update XMRig ---------------------------------------------------
echo "[3/6] Ambil XMRig resmi dari github.com/xmrig/xmrig..."
if [ -d "$INSTALL_DIR/xmrig/.git" ]; then
    echo "Repo XMRig sudah ada — update ke versi terbaru..."
    cd "$INSTALL_DIR/xmrig"
    git pull --ff-only || echo "[PERINGATAN] git pull gagal, lanjut dengan kode yang ada."
else
    git clone https://github.com/xmrig/xmrig.git "$INSTALL_DIR/xmrig"
    cd "$INSTALL_DIR/xmrig"
fi

# --- 4. Compile XMRig ------------------------------------------------------------
echo "[4/6] Compile XMRig (bisa 10-30 menit, jangan tutup Termux)..."
mkdir -p build
cd build
# WITH_HWLOC=OFF: hwloc sering bermasalah di Android.
# WITH_OPENCL=OFF, WITH_CUDA=OFF: HP tidak pakai GPU mining di sini (CPU saja).
cmake -DWITH_HWLOC=OFF -DWITH_OPENCL=OFF -DWITH_CUDA=OFF ..
# Pakai maksimal 4 job compile supaya RAM HP tidak habis.
JOBS=$(nproc 2>/dev/null || echo 2)
[ "$JOBS" -gt 4 ] && JOBS=4
make -j"$JOBS" 2>&1 | tee "$INSTALL_DIR/logs/build.log"

if [ ! -x "$INSTALL_DIR/xmrig/build/xmrig" ]; then
    echo "[ERROR] Binary xmrig tidak ditemukan setelah compile."
    echo "Lihat log: $INSTALL_DIR/logs/build.log"
    echo "Coba lagi, atau cek ruang kosong / RAM HP kamu."
    exit 1
fi
cp -f "$INSTALL_DIR/xmrig/build/xmrig" "$INSTALL_DIR/xmrig-bin"
chmod +x "$INSTALL_DIR/xmrig-bin"
echo "Compile selesai. Binary: $INSTALL_DIR/xmrig-bin"
"$INSTALL_DIR/xmrig-bin" --version 2>&1 | head -n 5 || true

# --- 5. Salin script miner + config ----------------------------------------------
echo "[5/6] Salin script miner dan config..."
# File-file ini harus ada di folder yang sama dengan installer ini saat dijalankan.
# Kalau kamu menjalankan installer dari folder download, pastikan 3 file ini
# ada di folder yang sama: unmineable-miner.sh, unmineable-config.conf
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/unmineable-miner.sh" ]; then
    cp -f "$SCRIPT_DIR/unmineable-miner.sh" "$MINER_SCRIPT"
else
    echo "[PERINGATAN] unmineable-miner.sh tidak ditemukan di $SCRIPT_DIR"
    echo "Download dulu file unmineable-miner.sh ke folder yang sama, lalu jalankan installer lagi."
    exit 1
fi
if [ -f "$SCRIPT_DIR/unmineable-config.conf" ]; then
    # Jangan timpa config lama kalau sudah diisi wallet — simpan sebagai .example
    if [ -f "$CONFIG_FILE" ]; then
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE.example"
        echo "Config lama dipertahankan. Config contoh baru: $CONFIG_FILE.example"
    else
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE"
    fi
else
    echo "[PERINGATAN] unmineable-config.conf tidak ditemukan di $SCRIPT_DIR"
    exit 1
fi
chmod +x "$MINER_SCRIPT"

# --- 6. Isi config (interaktif, boleh dilewati) ------------------------------------
echo "[6/6] Isi config (boleh kosongkan dulu dengan Enter)..."
# Baca nilai lama kalau ada, supaya tidak menimpa yang sudah benar.
# shellcheck disable=SC1090
[ -f "$CONFIG_FILE" ] && source "$CONFIG_FILE" || true

echo "Koin payout yang mau diterima (BTC/ETH/DOGE/SHIB/USDT/dll) [${PAYOUT_COIN:-BTC}]:"
read -r INPUT_COIN || true
[ -n "$INPUT_COIN" ] && PAYOUT_COIN="$INPUT_COIN"

echo "Alamat wallet $PAYOUT_COIN kamu (alamat PUBLIK saja, bukan seed/private key) [${WALLET:-}]:"
read -r INPUT_WALLET || true
[ -n "$INPUT_WALLET" ] && WALLET="$INPUT_WALLET"

echo "Nama worker (huruf/angka/_ saja, contoh: hp1) [${WORKER:-hp1}]:"
read -r INPUT_WORKER || true
[ -n "$INPUT_WORKER" ] && WORKER="$INPUT_WORKER"

# Tulis ulang config dengan nilai yang diisi (sambil pertahankan baris lain).
# Cara aman: pakai sed untuk ganti 3 baris itu saja.
sed -i "s|^PAYOUT_COIN=.*|PAYOUT_COIN=\"${PAYOUT_COIN:-BTC}\"|" "$CONFIG_FILE"
sed -i "s|^WALLET=.*|WALLET=\"${WALLET:-[ALAMAT_WALLET_SAYA]}\"|" "$CONFIG_FILE"
sed -i "s|^WORKER=.*|WORKER=\"${WORKER:-hp1}\"|" "$CONFIG_FILE"

# --- Auto-start saat HP restart (Termux:Boot) --------------------------------------
BOOT_SCRIPT="$HOME/.termux/boot/unmineable-miner.sh"
cat > "$BOOT_SCRIPT" << 'EOF'
#!/data/data/com.termux/files/usr/bin/bash
# Auto-start Unmineable miner setelah HP restart (Termux:Boot).
# Tunggu 30 detik supaya jaringan siap dulu.
sleep 30
$HOME/unmineable-miner/unmineable-miner.sh start >> $HOME/unmineable-miner/logs/boot.log 2>&1
EOF
chmod +x "$BOOT_SCRIPT"

echo ""
echo "=== INSTALL SELESAI ==="
echo "Folder      : $INSTALL_DIR"
echo "Miner       : $INSTALL_DIR/xmrig-bin"
echo "Script      : $MINER_SCRIPT"
echo "Config      : $CONFIG_FILE"
echo "Pool        : rx.unmineable.com:3333 (RandomX)"
echo "Payout      : ${PAYOUT_COIN:-BTC} -> ${WALLET:-[ALAMAT_WALLET_SAYA]}"
echo ""
if [ "${WALLET:-}" = "[ALAMAT_WALLET_SAYA]" ] || [ -z "${WALLET:-}" ]; then
    echo "[PENTING] Wallet masih placeholder. Edit dulu sebelum mining:"
    echo "  nano $CONFIG_FILE"
    echo "  Ganti WALLET dengan alamat wallet kamu, dan WORKER dengan nama worker."
    echo ""
fi
echo "Cara pakai:"
echo "  $MINER_SCRIPT start    # mulai mining + watchdog"
echo "  $MINER_SCRIPT status   # cek miner, suhu, baterai, hashrate"
echo "  $MINER_SCRIPT log      # lihat log live"
echo "  $MINER_SCRIPT stop     # berhenti total"
echo ""
echo "Cek saldo di: https://unmineable.com/coins/${PAYOUT_COIN:-BTC}?address=${WALLET:-}"
echo "(Buka setelah mining jalan beberapa saat — saldo baru muncul setelah ada share.)"
