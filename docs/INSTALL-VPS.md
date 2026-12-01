# Install di VPS (Ubuntu / Debian) — Panduan Lengkap

## Syarat

- VPS Linux **Ubuntu 22.04 / 24.04 atau Debian 12**, x86_64.
- Akses root atau `sudo`.
- Kalau VPS kamu bukan Ubuntu/Debian, ganti `apt` dengan package
  manager-nya (misal `dnf` / `yum`).

## PERINGATAN — BACA DULU SEBELUM MINING DI VPS

1. **Banyak provider VPS melarang mining di TOS-nya** (DigitalOcean,
   Vultr, Linode, AWS, GCP, dll). Akun bisa di-suspend / dihapus dan
   saldo hangus. **Cek TOS provider kamu SEBELUM mining.**
   Provider yang biasanya lebih toleran: Contabo, Hetzner (cek TOS
   terbaru), atau VPS khusus mining. Jangan mining di free trial /
   kredit gratis kalau TOS-nya melarang.
2. **Mining RandomX di VPS berbayar biasanya TIDAK UNTUNG.**
   Contoh kasar: VPS 4 vCPU ~Rp70–150rb/bulan, hasil mining XMR di
   4 vCPU (~1000–2000 H/s) cuma ~$1–3/bulan. Jadi rugi.
   VPS baru masuk akal kalau: VPS-nya sudah dibayar untuk keperluan
   lain dan CPU-nya menganggur, atau kamu dapat VPS gratis / sangat murah.

## Langkah 1 — Clone repo

```bash
sudo apt update -y && sudo apt install -y git
git clone https://github.com/karyawan-001/unmineable-mining-termux
cd unmineable-mining-termux
chmod +x unmineable-vps-install.sh
```

## Langkah 2 — Jalankan installer VPS

```bash
bash unmineable-vps-install.sh
```

Yang dilakukan installer (semua otomatis):

1. `apt update` + install: git, build-essential, cmake, libuv1-dev,
   libssl-dev, libhwloc-dev, tmux, jq, curl, wget.
2. Clone XMRig resmi, compile (`cmake ..`, `make -j$(nproc)` —
   5–15 menit di VPS).
3. Salin binary + config ke `/opt/unmineable-miner`.
4. Buat systemd service `unmineable-miner.service` (auto-start saat
   VPS restart, auto-restart kalau crash, log ke journalctl).
5. Buat watchdog script + systemd timer tiap 60 detik (restart kalau
   10 menit tidak ada share `accepted`).
6. Bertanya `PAYOUT_COIN` + `WALLET` + `WORKER` — kalau wallet masih
   placeholder, service dibuat tapi **tidak** di-start sampai config diisi.

## Langkah 3 — Isi wallet (kalau belum diisi saat install)

```bash
sudo nano /opt/unmineable-miner/unmineable-config.conf
# Ganti PAYOUT_COIN, WALLET (alamat PUBLIK), WORKER (contoh: vps1)
sudo systemctl enable --now unmineable-miner
```

## Perintah sehari-hari

```bash
sudo systemctl status unmineable-miner    # cek status
sudo journalctl -u unmineable-miner -f    # log live (Ctrl+C untuk keluar)
sudo systemctl stop unmineable-miner      # berhenti
sudo systemctl restart unmineable-miner   # restart
sudo systemctl disable unmineable-miner   # matikan auto-start
```

## Batasi CPU (opsional, disarankan)

Supaya VPS tidak 100% CPU terus (bisa kena tegur provider), batasi di
service file:

```bash
sudo nano /etc/systemd/system/unmineable-miner.service
# Uncomment baris ini di [Service]:
# CPUQuota=80%
sudo systemctl daemon-reload
sudo systemctl restart unmineable-miner
```

Atau kurangi thread di config (`THREADS="2"` di
`/opt/unmineable-miner/unmineable-config.conf`).

## Cek saldo

```
https://unmineable.com/coins/BTC?address=ALAMAT_WALLET_KAMU
```

## Catatan

- Tidak ada pengaman suhu/baterai di VPS — tidak relevan di server.
- Jangan pernah masukkan seed phrase / private key. Hanya alamat
  wallet publik.
