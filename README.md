# Unmineable Mining — Termux (Android) + VPS

Mining RandomX (XMR) di CPU, dibayar Unmineable dalam koin pilihan kamu
(BTC / ETH / DOGE / SHIB / USDT / dll) — otomatis, dengan pengaman suhu
dan baterai, watchdog, dan auto-start.

Pool resmi Unmineable RandomX: `rx.unmineable.com:3333`, password `x`,
user pool: `KOIN:ALAMAT_WALLET.NAMA_WORKER`

> **Baca dulu — jujur:** Unmineable sendiri bilang mining di HP **tidak
> didukung** (aplikasinya hanya untuk monitoring). Hasil mining HP sangat
> kecil (CPU HP biasanya ratusan H/s RandomX) — bisa lama sekali sampai
> minimum payout. Ini untuk coba-coba / belajar, bukan penghasilan utama.
> Mining di VPS berbayar juga biasanya **rugi** (lihat peringatan VPS di
> bawah). Jangan pernah masukkan seed phrase / private key — yang
> dibutuhkan hanya alamat wallet **publik**.

## File

| File | Fungsi |
|---|---|
| `unmineable-install.sh` | Installer Termux: dependensi + compile XMRig + config + Termux:Boot |
| `unmineable-miner.sh` | Script utama: `start` / `stop` / `restart` / `status` / `log` / `update` / `watchdog` / `help` |
| `unmineable-config.conf` | Config: `PAYOUT_COIN` + `WALLET` + `WORKER` (masih placeholder — **wajib diisi**) |
| `unmineable-vps-install.sh` | Installer VPS Ubuntu/Debian: XMRig + systemd service + watchdog timer |
| `start-mining.sh` | Pintasan: mulai mining |
| `stop-mining.sh` | Pintasan: hentikan mining |
| `monitor.sh` | Pintasan: status + log terakhir |
| `scripts/check-pool.sh` | Cek DNS + koneksi TCP ke pool (tanpa mining) |
| `config/unmineable-config.conf.example` | Config contoh (aman untuk dibaca) |
| `docs/INSTALL-TERMUX.md` | Panduan lengkap Termux |
| `docs/INSTALL-VPS.md` | Panduan lengkap VPS |
| `docs/TROUBLESHOOTING.md` | Masalah umum + cara mengatasi |

## Quick start — Termux (Android)

Termux harus dari **F-Droid / GitHub**, bukan Play Store. Install juga
**Termux:API** dan **Termux:Boot** dari F-Droid.

```bash
pkg update -y && pkg install -y git
git clone https://github.com/karyawan-001/unmineable-mining-termux
cd unmineable-mining-termux
chmod +x unmineable-install.sh unmineable-miner.sh

# Jalankan installer (compile XMRig bisa 10-30 menit, HP sambil di-charge)
bash unmineable-install.sh

# Edit config kalau wallet belum diisi saat install
nano ~/unmineable-miner/unmineable-config.conf
# Ganti:
#   PAYOUT_COIN="BTC"
#   WALLET="[ALAMAT_WALLET_SAYA]"  -> alamat wallet PUBLIK kamu
#   WORKER="[NAMA_WORKER]"         -> contoh: hp1

# Mulai mining
~/unmineable-miner/unmineable-miner.sh start
~/unmineable-miner/unmineable-miner.sh status
```

## Quick start — VPS (Ubuntu/Debian)

```bash
git clone https://github.com/karyawan-001/unmineable-mining-termux
cd unmineable-mining-termux
chmod +x unmineable-vps-install.sh
bash unmineable-vps-install.sh
# Isi PAYOUT_COIN + WALLET + WORKER saat ditanya, lalu:
sudo systemctl status unmineable-miner
sudo journalctl -u unmineable-miner -f
```

> **Peringatan VPS — baca dulu:** banyak provider VPS **melarang mining**
> di TOS-nya (DigitalOcean, Vultr, Linode, AWS, GCP, dll) — akun bisa
> di-suspend dan saldo hangus. Cek TOS provider kamu SEBELUM mining.
> Dan secara hitungan, VPS 4 vCPU (~Rp70–150rb/bulan) menghasilkan
> mining hanya ~$1–3/bulan — jadi **rugi** kalau VPS-nya dibeli khusus
> untuk mining. VPS baru masuk akal kalau sudah dibayar untuk keperluan
> lain dan CPU-nya menganggur, atau gratis / sangat murah.

## Perintah miner (Termux)

```bash
./unmineable-miner.sh start      # mulai mining + watchdog
./unmineable-miner.sh stop       # berhenti total
./unmineable-miner.sh restart    # stop lalu start lagi
./unmineable-miner.sh status     # miner, suhu, baterai, hashrate, log
./unmineable-miner.sh log        # log live (Ctrl+C untuk keluar)
./unmineable-miner.sh update     # update XMRig + compile ulang
./unmineable-miner.sh help       # bantuan
```

## Pengaman otomatis (Termux)

- Watchdog tiap 60 detik: restart kalau miner crash / tidak ada share `accepted`
- Jeda kalau suhu baterai > 42°C, lanjut lagi <= 40°C
- Jeda kalau baterai < 20% dan tidak di-charge, lanjut lagi >= 25% atau charging
- tmux + termux-wake-lock, auto-start setelah restart via Termux:Boot
- Log rotasi > 5 MB, simpan 3 file lama
- Thread otomatis: total core - 2 (maks 4 thread, RandomX boros cache)

## Cek saldo

```
https://unmineable.com/coins/BTC?address=ALAMAT_WALLET_KAMU
```

Ganti `BTC` dengan koin payout kamu. Saldo baru muncul setelah ada share
yang diterima pool.

## Keamanan

- Yang dibutuhkan hanya alamat wallet **publik**. Jangan pernah memasukkan
  seed phrase / private key ke mana pun, termasuk ke config.
- Jangan commit config yang sudah berisi wallet asli kamu — `.gitignore`
  sudah menutup `unmineable-miner/unmineable-config.conf`.
- Mining bikin HP panas — jangan mining sambil HP di kasur / tertutup,
  dan jangan pakai HP utama seharian penuh tanpa jeda.

## Lisensi

MIT — lihat `LICENSE`.
