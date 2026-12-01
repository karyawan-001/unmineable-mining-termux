#!/data/data/com.termux/files/usr/bin/bash
# ============================================================================
# unmineable-miner.sh — Script utama mining Unmineable (XMRig RandomX) di Termux
# ----------------------------------------------------------------------------
# FITUR:
#   - Baca config dari unmineable-config.conf (koin payout, wallet, worker,
#     pool, thread, batas suhu)
#   - Mining RandomX (XMR) di CPU, dibayar Unmineable dalam koin pilihan kamu
#     (BTC / SHIB / DOGE / dll) — format user pool: KOIN:WALLET.WORKER
#   - Jalankan miner di tmux (tetap jalan walau Termux ditutup / layar mati)
#   - termux-wake-lock supaya CPU tidak tidur saat layar mati
#   - Watchdog tiap 60 detik: restart kalau miner crash / hashrate nol
#   - Perlindungan HP: jeda kalau suhu > 42 C atau baterai < 20%
#     (lanjut otomatis setelah suhu <= 40 C dan baterai >= 25%)
#   - Log dengan rotasi sederhana (maks 5 MB, simpan 3 file lama)
#   - Menu: start | stop | restart | status | log | update | watchdog | help
#
# CARA PAKAI:
#   ./unmineable-miner.sh start     # mulai mining + watchdog
#   ./unmineable-miner.sh status    # cek miner, suhu, baterai, hashrate
#   ./unmineable-miner.sh log       # lihat log live (Ctrl+C untuk keluar)
#   ./unmineable-miner.sh stop      # berhenti total
#   ./unmineable-miner.sh update    # update XMRig dari GitHub + compile ulang
#
# CATATAN: script ini tidak butuh root. Jangan edit bagian di bawah ini
# kecuali kamu paham — ubah setting di unmineable-config.conf saja.
# ============================================================================

# --- Lokasi file (berdasarkan lokasi script ini) -----------------------------
BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_FILE="$BASE_DIR/unmineable-config.conf"
MINER_BIN="$BASE_DIR/xmrig-bin"
LOG_DIR="$BASE_DIR/logs"
MINER_LOG="$LOG_DIR/miner.log"
WATCHDOG_LOG="$LOG_DIR/watchdog.log"
TMUX_MINER="unmineable-miner"
TMUX_WATCHDOG="unmineable-watchdog"
PAUSED_FILE="$BASE_DIR/.paused"
STOP_FILE="$BASE_DIR/.stopped"

mkdir -p "$LOG_DIR"

log_msg() {
    local pesan="$1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $pesan" | tee -a "$WATCHDOG_LOG"
}

rotate_log() {
    local file="$1"
    local max_bytes=5242880  # 5 MB
    [ -f "$file" ] || return 0
    local ukuran
    ukuran=$(stat -c%s "$file" 2>/dev/null || echo 0)
    if [ "$ukuran" -gt "$max_bytes" ]; then
        [ -f "$file.2" ] && mv -f "$file.2" "$file.3"
        [ -f "$file.1" ] && mv -f "$file.1" "$file.2"
        mv -f "$file" "$file.1"
        : > "$file"
        log_msg "Log dirotasi: $file sudah > 5 MB, dipindah ke $file.1"
    fi
}

# --- Baca config ----------------------------------------------------------------
if [ ! -f "$CONFIG_FILE" ] && [ -f "$BASE_DIR/config.conf" ]; then
    CONFIG_FILE="$BASE_DIR/config.conf"
fi
if [ ! -f "$CONFIG_FILE" ]; then
    echo "[ERROR] config tidak ditemukan: $CONFIG_FILE"
    echo "Jalankan ./unmineable-install.sh dulu, atau salin config contoh ke folder ini."
    exit 1
fi
# shellcheck disable=SC1090
source "$CONFIG_FILE"

PAYOUT_COIN="${PAYOUT_COIN:-BTC}"
POOL="${POOL:-rx.unmineable.com:3333}"
POOL_PASSWORD="${POOL_PASSWORD:-x}"
ALGO="${ALGO:-rx/0}"
WORKER="${WORKER:-hp1}"
THREADS="${THREADS:-auto}"
MAX_TEMP_C="${MAX_TEMP_C:-42}"
MIN_BATTERY_PCT="${MIN_BATTERY_PCT:-20}"
CHECK_INTERVAL="${CHECK_INTERVAL:-60}"
REFERRAL_CODE="${REFERRAL_CODE:-}"
RESUME_TEMP_C=$((MAX_TEMP_C - 2))
RESUME_BATTERY_PCT=$((MIN_BATTERY_PCT + 5))

# --- Hitung jumlah thread otomatis ---------------------------------------------
hitung_thread() {
    if [ "$THREADS" != "auto" ] && [ -n "$THREADS" ]; then
        echo "$THREADS"
        return
    fi
    local total
    total=$(nproc 2>/dev/null || echo 4)
    local hasil
    if [ "$total" -ge 6 ]; then
        hasil=$((total - 2))
    elif [ "$total" -ge 3 ]; then
        hasil=$((total - 1))
    else
        hasil=1
    fi
    # RandomX boros cache — batasi maksimal 4 thread di HP supaya tidak panas.
    [ "$hasil" -gt 4 ] && hasil=4
    [ "$hasil" -lt 1 ] && hasil=1
    echo "$hasil"
}

# --- Validasi config -------------------------------------------------------------
validasi_config() {
    if [ -z "${WALLET:-}" ] || [ "$WALLET" = "[ALAMAT_WALLET_SAYA]" ]; then
        echo "[ERROR] WALLET di config masih placeholder: [ALAMAT_WALLET_SAYA]"
        echo "Edit dulu: nano $CONFIG_FILE"
        echo "Ganti dengan alamat wallet PUBLIK untuk $PAYOUT_COIN kamu."
        echo "Contoh BTC: bc1q... | Contoh SHIB/USDT: 0x..."
        echo "JANGAN masukkan seed phrase / private key ke mana pun."
        exit 1
    fi
    if [ -z "${WORKER:-}" ] || [ "$WORKER" = "[NAMA_WORKER]" ]; then
        echo "[ERROR] WORKER di config masih placeholder: [NAMA_WORKER]"
        echo "Edit dulu: nano $CONFIG_FILE — isi nama worker, contoh: hp1"
        exit 1
    fi
    case "$PAYOUT_COIN" in
        BTC)
            case "$WALLET" in
                bc1*|1*|3*) ;;
                *) echo "[PERINGATAN] Alamat BTC biasanya diawali bc1 / 1 / 3. Cek lagi WALLET kamu." ;;
            esac
            ;;
        SHIB|USDT|USDC|ETH)
            case "$WALLET" in
                0x*) ;;
                *) echo "[PERINGATAN] Alamat $PAYOUT_COIN (ERC20/BEP20) biasanya diawali 0x. Cek lagi WALLET kamu." ;;
            esac
            ;;
        *) ;;
    esac
    if [ ! -x "$MINER_BIN" ]; then
        echo "[ERROR] Binary miner tidak ditemukan / tidak bisa dieksekusi: $MINER_BIN"
        echo "Jalankan ./unmineable-install.sh dulu sampai compile selesai."
        exit 1
    fi
}

# --- Baca suhu & baterai ---------------------------------------------------------
baca_sensor() {
    local json suhu baterai status
    if ! json=$(termux-battery-status 2>/dev/null); then
        echo "0 100 UNKNOWN"
        return
    fi
    suhu=$(echo "$json" | jq -r '.temperature // 0' 2>/dev/null || echo 0)
    baterai=$(echo "$json" | jq -r '.percentage // 100' 2>/dev/null || echo 100)
    status=$(echo "$json" | jq -r '.status // "UNKNOWN"' 2>/dev/null || echo "UNKNOWN")
    echo "$suhu $baterai $status"
}

cek_aman() {
    local data suhu baterai status
    data=$(baca_sensor)
    suhu=$(echo "$data" | cut -d' ' -f1)
    baterai=$(echo "$data" | cut -d' ' -f2)
    status=$(echo "$data" | cut -d' ' -f3)
    ALASAN_JEDA=""
    local suhu_bulat=${suhu%.*}
    if [ "$suhu_bulat" -gt "$MAX_TEMP_C" ]; then
        ALASAN_JEDA="suhu ${suhu} C melebihi batas ${MAX_TEMP_C} C"
        return 1
    fi
    if [ "$baterai" -lt "$MIN_BATTERY_PCT" ]; then
        case "$status" in
            CHARGING|FULL) ;;
            *) ALASAN_JEDA="baterai ${baterai}% di bawah batas ${MIN_BATTERY_PCT}% dan tidak sedang di-charge ($status)"
               return 1 ;;
        esac
    fi
    return 0
}

cek_boleh_lanjut() {
    local data suhu baterai status
    data=$(baca_sensor)
    suhu=$(echo "$data" | cut -d' ' -f1)
    baterai=$(echo "$data" | cut -d' ' -f2)
    status=$(echo "$data" | cut -d' ' -f3)
    local suhu_bulat=${suhu%.*}
    [ "$suhu_bulat" -gt "$RESUME_TEMP_C" ] && return 1
    if [ "$baterai" -lt "$RESUME_BATTERY_PCT" ]; then
        case "$status" in
            CHARGING|FULL) ;;
            *) return 1 ;;
        esac
    fi
    return 0
}

miner_jalan() {
    tmux has-session -t "$TMUX_MINER" 2>/dev/null
}

hashrate_terakhir() {
    local hasil
    hasil=$(grep -a -i -h "H/s" "$MINER_LOG" 2>/dev/null | tail -n 1 | sed 's/^[[:space:]]*//')
    if [ -n "$hasil" ]; then echo "$hasil"; else echo "- (belum ada, miner belum jalan)"; fi
}

ada_share_baru() {
    [ -f "$MINER_LOG" ] || return 1
    tail -n 200 "$MINER_LOG" 2>/dev/null | grep -qi "accepted"
}

# User pool Unmineable: KOIN:WALLET.WORKER, plus referral kalau ada.
# Contoh: BTC:bc1q....hp1  atau  BTC:bc1q....hp1 #abc123
bangun_user_pool() {
    local user="${PAYOUT_COIN}:${WALLET}.${WORKER}"
    if [ -n "$REFERRAL_CODE" ]; then
        user="$user #$REFERRAL_CODE"
    fi
    echo "$user"
}

mulai_miner() {
    local thread user_pool
    thread=$(hitung_thread)
    user_pool=$(bangun_user_pool)
    log_msg "Mulai miner: pool=$POOL algo=$ALGO payout=$PAYOUT_COIN user=$user_pool thread=$thread"
    rm -f "$STOP_FILE" "$PAUSED_FILE"
    termux-wake-lock 2>/dev/null || log_msg "PERINGATAN: termux-wake-lock gagal — install aplikasi Termux:API dari F-Droid."
    rotate_log "$MINER_LOG"
    tmux kill-session -t "$TMUX_MINER" 2>/dev/null || true
    # XMRig: -o pool -a rx/0 -u KOIN:WALLET.WORKER -p x -k (keepalive) -t thread
    # --cpu-no-yield: kurangi lag HP saat mining.
    tmux new-session -d -s "$TMUX_MINER" \
        "$MINER_BIN -o \"$POOL\" -a \"$ALGO\" -u \"$user_pool\" -p \"$POOL_PASSWORD\" -k -t \"$thread\" --cpu-no-yield >> \"$MINER_LOG\" 2>&1"
    sleep 3
    if miner_jalan; then
        log_msg "Miner jalan di tmux session '$TMUX_MINER' (thread=$thread)."
    else
        log_msg "ERROR: Miner gagal jalan di tmux. Cek log: $MINER_LOG"
        return 1
    fi
}

hentikan_miner() {
    tmux kill-session -t "$TMUX_MINER" 2>/dev/null || true
    sleep 2
    pkill -f "$MINER_BIN" 2>/dev/null || true
}

cmd_watchdog() {
    log_msg "Watchdog mulai (cek tiap ${CHECK_INTERVAL} detik, suhu maks ${MAX_TEMP_C} C, baterai min ${MIN_BATTERY_PCT}%)."
    local restart_count=0
    while true; do
        sleep "$CHECK_INTERVAL"
        rotate_log "$MINER_LOG"
        rotate_log "$WATCHDOG_LOG"

        if [ -f "$STOP_FILE" ]; then
            log_msg "Watchdog berhenti (file .stopped ditemukan)."
            exit 0
        fi

        if [ -f "$PAUSED_FILE" ]; then
            if cek_boleh_lanjut; then
                log_msg "Suhu/baterai sudah normal — lanjut mining lagi."
                rm -f "$PAUSED_FILE"
                mulai_miner || log_msg "Gagal lanjut mining, coba lagi di cek berikutnya."
            else
                log_msg "Masih jeda (suhu/baterai belum normal). Miner tetap mati."
            fi
            continue
        fi

        if ! cek_aman; then
            log_msg "JEDA MINING: $ALASAN_JEDA — miner dimatikan sementara, lanjut otomatis setelah normal."
            hentikan_miner
            touch "$PAUSED_FILE"
            continue
        fi

        if ! miner_jalan; then
            restart_count=$((restart_count + 1))
            log_msg "Miner mati / crash (restart ke-$restart_count) — restart otomatis..."
            mulai_miner || log_msg "Restart gagal, coba lagi di cek berikutnya."
            continue
        fi

        if [ -s "$MINER_LOG" ] && ! ada_share_baru; then
            if [ -f "$BASE_DIR/.no-share-flag" ]; then
                log_msg "Tidak ada share 'accepted' dalam 2x cek berturut-turut — restart miner..."
                rm -f "$BASE_DIR/.no-share-flag"
                hentikan_miner
                mulai_miner || log_msg "Restart gagal, coba lagi di cek berikutnya."
            else
                touch "$BASE_DIR/.no-share-flag"
                log_msg "Belum ada share 'accepted' di log terakhir — pantau 1x cek lagi sebelum restart."
            fi
        else
            rm -f "$BASE_DIR/.no-share-flag"
        fi
    done
}

cmd_start() {
    validasi_config
    if miner_jalan; then
        echo "Miner sudah jalan. Cek dengan: ./unmineable-miner.sh status"
        return 0
    fi
    rm -f "$STOP_FILE"
    if ! cek_aman; then
        echo "[JEDA] Tidak mulai mining karena: $ALASAN_JEDA"
        echo "Watchdog tetap dijalankan — mining akan mulai otomatis setelah kondisi normal."
        touch "$PAUSED_FILE"
    else
        mulai_miner || exit 1
    fi
    tmux kill-session -t "$TMUX_WATCHDOG" 2>/dev/null || true
    tmux new-session -d -s "$TMUX_WATCHDOG" "$0 watchdog >> \"$WATCHDOG_LOG\" 2>&1"
    echo "Mining dimulai."
    echo "  Status : ./unmineable-miner.sh status"
    echo "  Log    : ./unmineable-miner.sh log"
    echo "  Stop   : ./unmineable-miner.sh stop"
    echo "  Cek saldo di pool: https://unmineable.com/coins/$PAYOUT_COIN?address=$WALLET"
}

cmd_stop() {
    touch "$STOP_FILE"
    rm -f "$PAUSED_FILE" "$BASE_DIR/.no-share-flag"
    hentikan_miner
    tmux kill-session -t "$TMUX_WATCHDOG" 2>/dev/null || true
    termux-wake-unlock 2>/dev/null || true
    log_msg "Miner + watchdog dihentikan oleh user."
    echo "Miner dihentikan."
}

cmd_status() {
    echo "=== Status Unmineable Miner ==="
    echo "Pool      : $POOL ($ALGO)"
    echo "Payout    : $PAYOUT_COIN -> $WALLET"
    echo "User      : $(bangun_user_pool)"
    echo "Thread    : $(hitung_thread) (auto dari $(nproc) core, maks 4)"
    echo "Miner bin : $MINER_BIN"
    if miner_jalan; then
        echo "Miner     : JALAN (tmux: $TMUX_MINER)"
    elif [ -f "$PAUSED_FILE" ]; then
        echo "Miner     : JEDA (panas / baterai rendah — lanjut otomatis setelah normal)"
    else
        echo "Miner     : BERHENTI"
    fi
    if tmux has-session -t "$TMUX_WATCHDOG" 2>/dev/null; then
        echo "Watchdog  : JALAN (cek tiap ${CHECK_INTERVAL} detik)"
    else
        echo "Watchdog  : BERHENTI"
    fi
    local data suhu baterai status
    data=$(baca_sensor)
    suhu=$(echo "$data" | cut -d' ' -f1)
    baterai=$(echo "$data" | cut -d' ' -f2)
    status=$(echo "$data" | cut -d' ' -f3)
    echo "Suhu      : ${suhu} C (maks ${MAX_TEMP_C} C)"
    echo "Baterai   : ${baterai}% ($status, min ${MIN_BATTERY_PCT}%)"
    echo "Hashrate  : $(hashrate_terakhir)"
    echo "--- 10 baris log terakhir ---"
    tail -n 10 "$MINER_LOG" 2>/dev/null || echo "(log miner belum ada)"
    echo "--- 5 baris log watchdog terakhir ---"
    tail -n 5 "$WATCHDOG_LOG" 2>/dev/null || echo "(log watchdog belum ada)"
}

cmd_update() {
    echo "Update XMRig dari GitHub..."
    if [ ! -d "$BASE_DIR/xmrig/.git" ]; then
        echo "[ERROR] Folder repo tidak ditemukan: $BASE_DIR/xmrig"
        echo "Jalankan ./unmineable-install.sh dulu."
        exit 1
    fi
    local sedang_jalan=0
    miner_jalan && sedang_jalan=1
    [ "$sedang_jalan" -eq 1 ] && cmd_stop
    cd "$BASE_DIR/xmrig" || exit 1
    git pull --ff-only || echo "[PERINGATAN] git pull gagal — lanjut compile dengan kode yang ada."
    mkdir -p build
    cd build || exit 1
    cmake -DWITH_HWLOC=OFF -DWITH_OPENCL=OFF -DWITH_CUDA=OFF .. || exit 1
    echo "Compile ulang (bisa 10-30 menit)..."
    if ! make -j4 2>&1 | tee "$LOG_DIR/build.log"; then
        echo "[ERROR] Compile gagal. Lihat: $LOG_DIR/build.log"
        exit 1
    fi
    if [ ! -x "$BASE_DIR/xmrig/build/xmrig" ]; then
        echo "[ERROR] Binary baru tidak ditemukan setelah compile."
        exit 1
    fi
    cp -f "$BASE_DIR/xmrig/build/xmrig" "$MINER_BIN"
    chmod +x "$MINER_BIN"
    echo "Update selesai. Binary baru siap."
    if [ "$sedang_jalan" -eq 1 ]; then
        echo "Miner tadi sedang jalan — restart otomatis..."
        cd "$BASE_DIR" || exit 1
        "$0" start
    fi
}

tampil_bantuan() {
    echo "Unmineable Miner (XMRig RandomX) — Termux (tanpa root)"
    echo ""
    echo "Penggunaan: ./unmineable-miner.sh <perintah>"
    echo ""
    echo "  start     Mulai mining + watchdog (tmux + wake-lock)"
    echo "  stop      Hentikan miner + watchdog, lepas wake-lock"
    echo "  restart   Stop lalu start lagi"
    echo "  status    Tampilkan miner, suhu, baterai, hashrate, log terakhir"
    echo "  log       Lihat log miner live (Ctrl+C untuk keluar)"
    echo "  watchdog  Jalankan watchdog saja (dipakai internal oleh start)"
    echo "  update    Update XMRig dari GitHub + compile ulang"
    echo "  help      Tampilkan bantuan ini"
    echo ""
    echo "Config: $CONFIG_FILE  (edit PAYOUT_COIN + WALLET + WORKER di sana)"
    echo "Log   : $MINER_LOG dan $WATCHDOG_LOG"
}

case "${1:-help}" in
    start)
        cmd_start
        ;;
    stop)
        cmd_stop
        ;;
    restart)
        cmd_stop
        sleep 2
        cmd_start
        ;;
    status)
        cmd_status
        ;;
    log)
        if [ -f "$MINER_LOG" ]; then
            tail -f "$MINER_LOG"
        else
            echo "Log miner belum ada. Jalankan ./unmineable-miner.sh start dulu."
            tail -f "$WATCHDOG_LOG" 2>/dev/null || true
        fi
        ;;
    watchdog)
        validasi_config
        cmd_watchdog
        ;;
    update)
        cmd_update
        ;;
    help|--help|-h)
        tampil_bantuan
        ;;
    *)
        echo "[ERROR] Perintah tidak dikenal: $1"
        tampil_bantuan
        exit 1
        ;;
esac
