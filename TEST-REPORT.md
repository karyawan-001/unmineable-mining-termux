# Test Report — unmineable-mining-termux

Tanggal: 2026-12-02. Semua pengujian dilakukan di VM Linux (bukan HP Android).

## Yang sudah dites (lolos)

| Tes | Hasil |
|---|---|
| `bash -n` unmineable-install.sh | OK |
| `bash -n` unmineable-miner.sh | OK |
| `bash -n` unmineable-vps-install.sh | OK |
| `bash -n` start-mining.sh | OK |
| `bash -n` stop-mining.sh | OK |
| `bash -n` monitor.sh | OK |
| `bash -n` scripts/check-pool.sh | OK |
| `bash -n` unmineable-config.conf (source-able) | OK |
| TCP connect rx.unmineable.com:3333 | OK |
| TCP connect rx.unmineable.com:13333 | OK |
| TCP connect rx.unmineable.com:80 | OK |
| TCP connect rx.unmineable.com:443 | OK |
| https://github.com/xmrig/xmrig | HTTP 200 |
| https://unmineable.com/ | HTTP 200 |
| Config masih placeholder (WALLET / WORKER) | Ya — sengaja, wajib diisi pemilik sebelum mining |

## Yang BELUM bisa dites di sini (harus di HP / VPS asli)

- `pkg install` + compile XMRig di Termux (butuh Android + Termux).
- `termux-battery-status` / `termux-wake-lock` (butuh Termux:API).
- Menjalankan XMRig + menerima share dari pool (butuh wallet asli).
- `apt install` + systemd service di VPS (butuh VPS Ubuntu/Debian).
- Termux:Boot auto-start (butuh aplikasi Termux:Boot + restart HP).

## Catatan

- Script Termux (`unmineable-install.sh`, `unmineable-miner.sh`) dan
  script VPS (`unmineable-vps-install.sh`) sebelumnya sudah dibuat
  2026-11-30 dan dipakai sebagai dasar repo ini; di repo ini ditambah
  wrapper (`start-mining.sh`, `stop-mining.sh`, `monitor.sh`),
  `scripts/check-pool.sh`, config contoh, `.gitignore`, dan dokumentasi.
