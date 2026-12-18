#!/bin/bash
# Setup di VM Ubuntu yang SUDAH ADA (tanpa Vagrant).
# Pakai di dalam VM:  sudo bash setup-vm-manual.sh /path/ke/folder/app
APP_SRC=${1:-$(dirname "$0")/../app}
[ -f "$APP_SRC/app.py" ] || { echo "app.py tidak ditemukan di $APP_SRC"; exit 1; }
# Provisioning di dalam VM: PostgreSQL + API (systemd service)
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y postgresql python3-venv python3-pip

# --- database ---
sudo -u postgres psql -tc "SELECT 1 FROM pg_roles WHERE rolname='notes'" | grep -q 1 || \
  sudo -u postgres psql -c "CREATE USER notes WITH PASSWORD 'notes123';"
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='notesdb'" | grep -q 1 || \
  sudo -u postgres psql -c "CREATE DATABASE notesdb OWNER notes;"

# --- aplikasi ---
mkdir -p /opt/api
cp $APP_SRC/app.py $APP_SRC/requirements.txt /opt/api/
python3 -m venv /opt/api/venv
/opt/api/venv/bin/pip install --no-cache-dir -r /opt/api/requirements.txt

cat > /etc/systemd/system/api.service <<'UNIT'
[Unit]
Description=Notes API
After=postgresql.service
Requires=postgresql.service

[Service]
WorkingDirectory=/opt/api
Environment=DB_HOST=localhost DB_NAME=notesdb DB_USER=notes DB_PASSWORD=notes123
ExecStart=/opt/api/venv/bin/gunicorn -b 0.0.0.0:8080 -w 2 app:app
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now api.service
echo "Selesai. Tes: curl localhost:8080/health"
