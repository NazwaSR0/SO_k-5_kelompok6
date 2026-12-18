# TK K-5 Kelas B: Implementasi dan Perbandingan VM dan Container

Mata kuliah Sistem Operasi (USA-WP2260110), Kelas B, Minggu ke-12. Kelompok: 6

Proyek ini menjalankan backend REST API sederhana (catatan/notes: Flask + gunicorn + PostgreSQL) di dua lingkungan, lalu membandingkannya:

1. di dalam **VM** (VirtualBox, Ubuntu)
2. di dalam **container Docker**, dengan batas sumber daya (cgroups) dan bukti isolasi (namespaces)

## Isi folder

| Lokasi | Isi |
|---|---|
| `app/` | Kode API (`app.py`) dan `requirements.txt`, sama persis untuk VM dan container |
| `Dockerfile`, `docker-compose.yml` | Konfigurasi container. Batas API: memori 256 MiB, 0,5 CPU, 100 proses |
| `vm/` | `setup-vm-manual.sh` (memasang PostgreSQL dan API di VM yang sudah ada), serta `Vagrantfile` dan `setup-vm.sh` (alternatif otomatis dengan Vagrant) |
| `scripts/` | Skrip uji dan pengukuran (lihat tabel di bawah). `scripts/windows/` berisi skrip PowerShell untuk sisi VM |
| `hasil/` | Tabel hasil (`tabel-hasil.md`) dan data mentah pengukuran (`*.csv`, `vm-info.txt`) |
| `bukti/` | Screenshot bukti pengerjaan |

## Lingkungan uji

- Host: Windows 11, AMD Ryzen 5 5500U, RAM 16 GB
- VM: VirtualBox 7.2.20, Ubuntu 24.04.5 LTS, 2048 MB RAM, 1 vCPU, disk virtual 25 GB. API di dalam VM diakses dari Windows lewat port forwarding NAT: host 8081 ke guest 8080, SSH host 2222 ke guest 22
- Container: Ubuntu 26.04.1 LTS di WSL2, Docker Engine 29.1.3, Compose 2.40.3, cgroup v2 (driver systemd). API diakses di port 8080

## Cara menjalankan

### Sisi container (Linux atau Ubuntu di WSL2)
Salin folder proyek ke home Linux (jangan dijalankan dari `/mnt/c`), lalu:
```bash
chmod +x scripts/*.sh
docker compose up -d --build
./scripts/00-smoke-test.sh 8080
```

### Sisi VM (VM Ubuntu yang sudah ada)
Salin folder `app/` dan `vm/` ke dalam VM, lalu di dalam VM:
```bash
sudo bash vm/setup-vm-manual.sh ./app
curl localhost:8080/health
```
Buat aturan port forwarding NAT di VirtualBox (host 8081 ke guest 8080), lalu uji dari host:
```powershell
Invoke-RestMethod http://localhost:8081/health
```
Alternatif tanpa VM manual: `cd vm; vagrant up` (memakai `Vagrantfile`). Cara ini tidak dipakai pada pengukuran.

## Skrip

Nomor skrip mengikuti urutan pengerjaan (00 sampai 06). Skrip 02 dan 03 untuk sisi VM ada di `scripts/windows/` karena dijalankan dari PowerShell di Windows.

| No | Skrip | Fungsi |
|---|---|---|
| 00 | `scripts/00-smoke-test.sh [port]` | Uji CRUD API (8080 container, 8081 VM) |
| 01 | `scripts/01-start-docker.sh [N]` | Ukur waktu start container sampai `/health` OK: (A) stop lalu start, (B) down lalu up |
| 02 | `scripts/windows/02-start-vm-existing.ps1` | Ukur waktu boot VM sampai `/health` OK |
| 03 | `scripts/windows/03-vm-info-existing.ps1` | Spesifikasi VM, memori dari sisi host, ukuran file disk VM |
| 04 | `scripts/04-cgroups.sh` | Tampilkan batas cgroup container, uji OOM kill, uji batas CPU, dan cgroup buatan sendiri (butuh sudo) |
| 05 | `scripts/05-namespaces.sh` | Bandingkan pandangan container dan host: PID, UTS, NET, MNT, IPC, cgroup (butuh sudo) |
| 06 | `scripts/06-pids.sh` | Uji batas jumlah proses (`pids.max`): buat 200 proses anak di container, harus gagal sebelum mencapai 100 |

`scripts/lib.sh` adalah fungsi bantu yang dipakai `01-start-docker.sh`.

Contoh pengukuran VM (dari PowerShell, di folder proyek):
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\windows\02-start-vm-existing.ps1 -VmName "satriopratama" -N 5
powershell -ExecutionPolicy Bypass -File .\scripts\windows\03-vm-info-existing.ps1 -VmName "satriopratama"
```

## Ringkasan hasil

Rincian lengkap ada di `hasil/tabel-hasil.md`.

| Metrik | VM | Container |
|---|---|---|
| Waktu start sampai `/health` OK (rata-rata, n=5) | 40.107 ms | 5.248 ms (stop-start), 5.632 ms (down-up) |
| Memori idle | 424 MB (termasuk OS tamu) | 79,6 MiB (API + DB) |
| Ukuran penyimpanan | 7.089 MB (file .vdi) | 646 MB (dua image) |

## Catatan dan batasan

Batasan pengukuran (WSL2, spesifikasi VM, swap pada uji cgroups, namespace `user` dan `time` yang masih dibagi dengan host) dicatat di bagian akhir `hasil/tabel-hasil.md`.
