# Install di Termux (Android) — Panduan Lengkap

## Syarat

- Aplikasi **Termux dari F-Droid / GitHub** (BUKAN Play Store — build
  Play Store sudah lama dan banyak package yang ketinggalan).
- Aplikasi **Termux:API** dari F-Droid (untuk baca suhu & baterai).
- Aplikasi **Termux:Boot** dari F-Droid (untuk auto-start, opsional tapi
  disarankan).
- HP di-charge saat install + mining, ruang kosong minimal 1 GB.
- Tidak butuh root.

## Langkah 1 — Install Termux + dependensi dasar

```bash
pkg update -y && pkg upgrade -y
pkg install -y git
```

## Langkah 2 — Clone repo ini

```bash
git clone https://github.com/karyawan-001/unmineable-mining-termux
cd unmineable-mining-termux
chmod +x unmineable-install.sh unmineable-miner.sh start-mining.sh stop-mining.sh monitor.sh
```

## Langkah 3 — Cek koneksi pool dulu (opsional, disarankan)

```bash
bash scripts/check-pool.sh
```

Harusnya ada minimal satu port yang `OK` (biasanya 3333). Kalau semua
`GAGAL`, cek internet HP / VPN / provider yang memblokir port mining.

## Langkah 4 — Jalankan installer

```bash
bash unmineable-install.sh
```

Yang dilakukan installer (semua otomatis):

1. `pkg update` + install dependensi: git, build-essential, cmake,
   libuv, libzmq, libcurl, tmux, jq, termux-api, wget.
2. Clone XMRig resmi (`github.com/xmrig/xmrig`).
3. Compile XMRig untuk ARM64 (`cmake -DWITH_HWLOC=OFF`, `make`).
   **Compile bisa 10–30 menit** — jangan tutup Termux, HP sambil di-charge.
4. Salin binary `xmrig` + `unmineable-miner.sh` + config ke
   `~/unmineable-miner`.
5. Buat auto-start Termux:Boot (`~/.termux/boot/unmineable-miner.sh`).
6. Bertanya `PAYOUT_COIN` + `WALLET` + `WORKER` — boleh dikosongkan
   dulu dengan Enter, nanti diedit di config.

## Langkah 5 — Isi wallet (WAJIB sebelum mining)

```bash
nano ~/unmineable-miner/unmineable-config.conf
```

Ganti:

```bash
PAYOUT_COIN="BTC"              # koin yang mau diterima: BTC/ETH/DOGE/SHIB/USDT/dll
WALLET="[ALAMAT_WALLET_SAYA]"  # -> alamat wallet PUBLIK kamu
WORKER="[NAMA_WORKER]"         # -> contoh: hp1
```

Simpan: `Ctrl+O`, `Enter`, `Ctrl+X`.

> Hanya alamat wallet **publik**. Jangan masukkan seed phrase /
> private key ke mana pun.

## Langkah 6 — Mulai mining

```bash
~/unmineable-miner/unmineable-miner.sh start
~/unmineable-miner/unmineable-miner.sh status
```

Atau dari folder repo:

```bash
bash start-mining.sh
bash monitor.sh
```

## Perintah sehari-hari

```bash
~/unmineable-miner/unmineable-miner.sh status   # cek miner, suhu, baterai, hashrate
~/unmineable-miner/unmineable-miner.sh log      # log live (Ctrl+C untuk keluar)
~/unmineable-miner/unmineable-miner.sh stop     # berhenti total
~/unmineable-miner/unmineable-miner.sh restart  # stop lalu start
~/unmineable-miner/unmineable-miner.sh update   # update XMRig + compile ulang
```

## Auto-start setelah HP restart

Sudah dibuat otomatis oleh installer di `~/.termux/boot/`.
Syarat: aplikasi **Termux:Boot** terpasang dan sudah dibuka sekali
(supaya izinnya aktif). Miner mulai ~30 detik setelah HP nyala.

Supaya Android tidak mematikan Termux di background:

```bash
termux-wake-lock
```

Dan di Pengaturan HP: matikan optimasi baterai untuk aplikasi Termux.

## Cek saldo

```
https://unmineable.com/coins/BTC?address=ALAMAT_WALLET_KAMU
```

Ganti `BTC` dengan koin payout kamu. Saldo baru muncul setelah ada share
yang diterima pool (bisa makan waktu beberapa menit setelah mining jalan).

## Catatan jujur

- Unmineable bilang mining di HP **tidak didukung** — kalau ada masalah,
  pool tidak akan bantu. Script ini pakai XMRig di Termux.
- Hasil mining HP sangat kecil (ratusan H/s). Minimum payout tergantung
  koin (misal BTC 0,0005) — bisa lama sekali sampai tercapai.
- Mining bikin HP panas dan baterai cepat habis — pengaman suhu 42°C /
  baterai 20% sudah ada di script, tapi tetap awasi HP kamu.
