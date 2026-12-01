# Troubleshooting

## Termux

### `bash: unmineable-install.sh: No such file or directory`

Kamu belum di folder repo. Jalankan:

```bash
cd ~/unmineable-mining-termux   # atau folder tempat kamu clone
ls
```

### Compile XMRig gagal / berhenti di tengah

- Cek ruang kosong: `df -h` (butuh minimal 1 GB).
- Cek RAM: tutup aplikasi lain, compile pakai maksimal 4 job (sudah
  diatur di installer).
- Lihat log: `~/unmineable-miner/logs/build.log` — baris error terakhir
  biasanya menjelaskan penyebabnya (misal: `cmake` tidak ditemukan,
  kehabisan memori).
- Coba lagi: `bash unmineable-install.sh` (installer akan update repo
  dan compile ulang).

### `WALLET di config masih placeholder`

Edit config:

```bash
nano ~/unmineable-miner/unmineable-config.conf
```

Ganti `WALLET="[ALAMAT_WALLET_SAYA]"` dengan alamat wallet **publik**
kamu, dan `WORKER="[NAMA_WORKER]"` dengan nama worker (contoh: `hp1`).

### Miner jalan tapi tidak ada share `accepted`

- Tunggu 2–5 menit dulu — share pertama butuh waktu.
- Cek pool bisa dijangkau: `bash scripts/check-pool.sh`.
- Cek log: `~/unmineable-miner/unmineable-miner.sh log` — cari baris
  `accepted` atau pesan error (misal: `connection refused`,
  `invalid user`).
- `invalid user` biasanya berarti format `KOIN:WALLET.WORKER` salah —
  cek `PAYOUT_COIN` dan `WALLET` di config.

### Miner mati terus / watchdog restart berkali-kali

- Cek suhu & baterai: `./unmineable-miner.sh status` — kalau suhu
  > 42°C atau baterai < 20%, miner memang sengaja dijeda.
- Cek log watchdog: `tail -n 50 ~/unmineable-miner/logs/watchdog.log`.
- Cek log miner: `tail -n 50 ~/unmineable-miner/logs/miner.log`.

### Termux mati sendiri / miner berhenti saat layar mati

- Jalankan `termux-wake-lock` di Termux.
- Matikan optimasi baterai untuk aplikasi Termux di Pengaturan HP.
- Pastikan miner jalan di tmux: `tmux ls` — harus ada session
  `unmineable-miner` dan `unmineable-watchdog`.

### `termux-battery-status: command not found`

Install aplikasi **Termux:API** dari F-Droid, lalu:

```bash
pkg install -y termux-api
```

Tanpa Termux:API, script tetap jalan tapi suhu/baterai terbaca 0/100
(pengaman suhu tidak aktif — awasi HP manual).

### IP / koneksi SSH ke HP (kalau pakai SSH)

Lihat panduan di repo `termux-ssh-server` / file `setup_ssh.sh`
di proyek Termux-Verus-Mining-VPS.

## VPS

### `systemctl status unmineable-miner` — service failed

```bash
sudo journalctl -u unmineable-miner -n 100 --no-pager
```

Cari baris error — biasanya: wallet masih placeholder, binary tidak
ditemukan, atau pool tidak bisa dijangkau.

### Service jalan tapi hashrate 0

- Cek `THREADS` di `/opt/unmineable-miner/unmineable-config.conf` —
  kalau `auto`, hitungannya total core - 2.
- Cek CPU: `htop` (install dulu: `sudo apt install -y htop`).

### VPS di-suspend provider

Hentikan mining segera dan baca TOS provider. Banyak provider melarang
mining — jangan ulangi di provider yang sama.

## Umum

### Saldo tidak muncul di unmineable.com

- Saldo baru muncul setelah ada share yang diterima pool.
- Pastikan alamat wallet + koin di URL benar:
  `https://unmineable.com/coins/BTC?address=ALAMAT_KAMU`
- Minimum payout tergantung koin — saldo kecil belum tentu bisa
  di-withdraw.

### Lupa koin payout / wallet yang dipakai

Cek config:

```bash
cat ~/unmineable-miner/unmineable-config.conf        # Termux
cat /opt/unmineable-miner/unmineable-config.conf     # VPS
```
