#!/bin/bash
# EC2 User Data Script — dijalankan otomatis saat instance pertama boot
set -e

echo "=== Memulai setup EC2 untuk ${project_name} ==="

# Tambah port 222 sebagai port SSH alternatif (jika port 22 diblok firewall)
if ! grep -q "^Port 222" /etc/ssh/sshd_config; then
  echo "Port 222" >> /etc/ssh/sshd_config
fi
systemctl restart sshd

# Pastikan SSM Agent berjalan (pre-installed di Amazon Linux 2023)
systemctl enable amazon-ssm-agent || true
systemctl start amazon-ssm-agent || true

# Update sistem
yum update -y

# Install Node.js 20
curl -fsSL https://rpm.nodesource.com/setup_20.x | bash -
yum install -y nodejs git

# Install PM2 untuk menjalankan Node.js sebagai service
npm install -g pm2

# Buat direktori aplikasi
mkdir -p /opt/app
chown ec2-user:ec2-user /opt/app

# Siapkan direktori — app akan di-deploy via SSH setelah instance ready
# Tidak menjalankan placeholder agar tidak konflik dengan app asli

echo "=== Setup EC2 selesai ==="
