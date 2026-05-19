#!/bin/bash
# ─────────────────────────────────────────────────────────────
# deploy.sh — Deploy aplikasi Node.js ke EC2
# 
# Cara pakai:
#   chmod +x scripts/deploy.sh
#   ./scripts/deploy.sh
#
# Prasyarat:
#   - Key pair SSH sudah dibuat dan tersimpan di ~/.ssh/
#   - terraform apply sudah dijalankan
#   - Variabel EC2_HOST, KEY_PATH sudah di-set atau akan di-prompt
# ─────────────────────────────────────────────────────────────
set -e

# ── Konfigurasi ───────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
APP_DIR="$PROJECT_ROOT/app"

EC2_HOST="${EC2_HOST:-}"
EC2_USER="${EC2_USER:-ec2-user}"
KEY_PATH="${KEY_PATH:-$HOME/.ssh/aws-practice-key.pem}"
REMOTE_DIR="/opt/app"

# ── Warna output ─────────────────────────────────────────────
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ── Validasi ─────────────────────────────────────────────────
echo -e "\n${GREEN}=== Deploy ke EC2 ===${NC}\n"

if [[ -z "$EC2_HOST" ]]; then
  # Coba ambil dari terraform output
  if command -v terraform &>/dev/null && [[ -d "$PROJECT_ROOT/terraform" ]]; then
    EC2_HOST=$(cd "$PROJECT_ROOT/terraform" && terraform output -raw ec2_public_ip 2>/dev/null || echo "")
  fi
  if [[ -z "$EC2_HOST" ]]; then
    read -rp "Masukkan IP publik EC2: " EC2_HOST
  fi
fi

[[ -z "$EC2_HOST" ]] && error "EC2_HOST tidak ditemukan. Jalankan terraform apply terlebih dahulu."
[[ ! -f "$KEY_PATH" ]] && error "Key file tidak ditemukan: $KEY_PATH"

info "Target : $EC2_USER@$EC2_HOST"
info "Key    : $KEY_PATH"
info "Source : $APP_DIR"

SSH_CMD="ssh -i $KEY_PATH -o StrictHostKeyChecking=no"
SCP_CMD="scp -i $KEY_PATH -o StrictHostKeyChecking=no"

# ── Test koneksi ─────────────────────────────────────────────
info "Mengecek koneksi SSH..."
$SSH_CMD "$EC2_USER@$EC2_HOST" "echo 'Koneksi SSH berhasil!'" || error "Tidak bisa terhubung ke EC2"

# ── Sinkronisasi file ─────────────────────────────────────────
info "Menyalin file aplikasi ke EC2..."
$SSH_CMD "$EC2_USER@$EC2_HOST" "mkdir -p $REMOTE_DIR"

# Gunakan rsync jika tersedia, fallback ke scp
if command -v rsync &>/dev/null; then
  rsync -avz --exclude 'node_modules' --exclude '.env' \
    -e "ssh -i $KEY_PATH -o StrictHostKeyChecking=no" \
    "$APP_DIR/" "$EC2_USER@$EC2_HOST:$REMOTE_DIR/"
else
  $SCP_CMD -r "$APP_DIR/src" "$EC2_USER@$EC2_HOST:$REMOTE_DIR/"
  $SCP_CMD "$APP_DIR/package.json" "$EC2_USER@$EC2_HOST:$REMOTE_DIR/"
  $SCP_CMD "$APP_DIR/.env.example" "$EC2_USER@$EC2_HOST:$REMOTE_DIR/"
fi

# ── Setup di EC2 ─────────────────────────────────────────────
info "Menginstall dependencies dan restart aplikasi..."
$SSH_CMD "$EC2_USER@$EC2_HOST" << 'ENDSSH'
  set -e
  cd /opt/app
  
  # Install dependencies
  npm install --production
  
  # Buat .env dari .env.example jika belum ada
  if [[ ! -f .env ]]; then
    cp .env.example .env
    echo "[INFO] File .env dibuat dari .env.example — harap isi dengan nilai yang benar!"
  fi
  
  # Restart dengan PM2
  if pm2 list | grep -q "aws-practice-app"; then
    pm2 restart aws-practice-app
  else
    pm2 start src/index.js --name "aws-practice-app"
    pm2 save
  fi
  
  echo "Aplikasi berjalan!"
  pm2 status
ENDSSH

echo ""
info "Deploy selesai!"
info "Buka di browser: http://$EC2_HOST:3000"
echo ""
warn "Jangan lupa isi /opt/app/.env di EC2 dengan nilai dari 'terraform output'"
warn "SSH ke EC2: ssh -i $KEY_PATH $EC2_USER@$EC2_HOST"
