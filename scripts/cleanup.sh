#!/bin/bash
# ─────────────────────────────────────────────────────────────
# cleanup.sh — Hapus semua resource AWS (hindari biaya)
#
# Cara pakai:
#   chmod +x scripts/cleanup.sh
#   ./scripts/cleanup.sh
# ─────────────────────────────────────────────────────────────
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

RED='\033[0;31m'; YELLOW='\033[1;33m'; GREEN='\033[0;32m'; NC='\033[0m'

echo -e "\n${RED}╔══════════════════════════════════════╗${NC}"
echo -e "${RED}║  PERINGATAN: Menghapus semua resource ║${NC}"
echo -e "${RED}╚══════════════════════════════════════╝${NC}\n"

echo -e "${YELLOW}Tindakan ini akan MENGHAPUS:${NC}"
echo "  - EC2 instance"
echo "  - S3 bucket dan semua isinya"
echo "  - Lambda functions"
echo "  - IAM roles dan policies"
echo ""

read -rp "Ketik 'hapus' untuk konfirmasi: " CONFIRM
if [[ "$CONFIRM" != "hapus" ]]; then
  echo "Dibatalkan."
  exit 0
fi

echo ""
echo -e "${GREEN}Menjalankan terraform destroy...${NC}"
cd "$PROJECT_ROOT/terraform"
terraform destroy -auto-approve

echo ""
echo -e "${GREEN}✅ Semua resource berhasil dihapus.${NC}"
