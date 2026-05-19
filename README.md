# AWS Practice Project

Proyek latihan untuk mempelajari dan mempraktikkan layanan utama AWS:

- EC2 (compute)
- S3 (object storage)
- Lambda (serverless)

Dokumen ini sudah disesuaikan dengan alur yang sudah terbukti berhasil di environment lab, sehingga mahasiswa bisa mengikuti langkah yang sama dan mendapat hasil serupa.

## Arsitektur

```
Internet
    |
EC2 (Node.js/Express app, port 3000)
    |
    +--> S3 Bucket (uploads/, processed/)
    |
    +--> Lambda hello-world (invoke dari app)
    |
    +--> Lambda api-handler (Function URL)

S3 ObjectCreated (uploads/*)
    |
    +--> Lambda s3-trigger
```

## Struktur Proyek

```
aws-practice-project/
├── README.md
├── .gitignore
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/
│       ├── ec2/
│       ├── s3/
│       └── lambda/
├── app/
│   ├── .env.example
│   ├── package.json
│   ├── public/
│   └── src/
├── lambda/
│   ├── hello-world/
│   ├── s3-trigger/
│   └── api-handler/
└── scripts/
     ├── deploy.sh
     └── cleanup.sh
```

## Prasyarat

- AWS CLI v2+
- Terraform v1.5+
- Node.js v18+
- Akun AWS/lab dengan izin EC2, S3, Lambda, SSM
- Kredensial AWS valid (`aws configure`)

## Hasil Akhir Yang Diharapkan

Jika semua langkah berjalan benar, Anda akan mendapatkan:

- 1 EC2 instance running
- 1 S3 bucket aktif (versioning + encryption + CORS)
- 3 Lambda function aktif
- 1 Lambda Function URL aktif
- Aplikasi web lokal aktif di `http://localhost:3000`
- Aplikasi web EC2 aktif di `http://<EC2_PUBLIC_IP>:3000`

## Praktikum Langkah Demi Langkah

### 1. Clone Proyek

```bash
git clone <repo-url>
cd aws-practice-project
```

### 2. Konfigurasi AWS Credentials

Di environment lab (AWS Academy / Vocareum), kredensial terdiri dari 3 nilai: Access Key ID, Secret Access Key, dan Session Token. Ketiganya bisa dilihat di halaman lab → **AWS Details** → **Show**.

#### Opsi A: Lewat `aws configure` + set token manual

```bash
aws configure
```

Saat diminta, isi:

```
AWS Access Key ID [None]: <isi dari AWS Details>
AWS Secret Access Key [None]: <isi dari AWS Details>
Default region name [None]: us-east-1
Default output format [None]: json
```

Kemudian set session token (wajib untuk lab):

```bash
aws configure set aws_session_token <isi SESSION TOKEN dari AWS Details>
```

#### Opsi B: Set semua sekaligus via perintah langsung

```bash
aws configure set aws_access_key_id     <AWS_ACCESS_KEY_ID>
aws configure set aws_secret_access_key <AWS_SECRET_ACCESS_KEY>
aws configure set aws_session_token     <AWS_SESSION_TOKEN>
aws configure set region                us-east-1
aws configure set output                json
```

#### Opsi C: Export ke environment variable (sesi terminal saat ini saja)

```bash
export AWS_ACCESS_KEY_ID=<AWS_ACCESS_KEY_ID>
export AWS_SECRET_ACCESS_KEY=<AWS_SECRET_ACCESS_KEY>
export AWS_SESSION_TOKEN=<AWS_SESSION_TOKEN>
export AWS_DEFAULT_REGION=us-east-1
```

> **Catatan:** Session token di lab expired setiap beberapa jam. Jika mendapat error `InvalidClientTokenId` atau `ExpiredTokenException`, ulangi langkah ini dengan nilai baru dari AWS Details.

Verifikasi wajib sebelum lanjut:

```bash
aws sts get-caller-identity
```

Jika perintah ini gagal, jangan lanjut ke Terraform dulu.

### 3. Siapkan Terraform (Mac Apple Silicon)

Jika Anda menggunakan Mac arm64 (M1/M2/M3), pastikan Terraform yang dipakai versi arm64:

```bash
export PATH="/opt/homebrew/bin:$PATH"
terraform version
```

### 4. Deploy Infrastruktur

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

Catat output berikut setelah apply sukses:

- `ec2_public_ip`
- `s3_bucket_name`
- `lambda_hello_world_arn`
- `lambda_api_handler_url`
- `app_env_template`

### 5. Jalankan dan Uji Aplikasi Lokal

```bash
cd ../app
npm install
cp .env.example .env
```

Isi file `.env` menggunakan nilai dari:

```bash
cd ../terraform
terraform output -raw app_env_template
```

Kembali ke folder app, lalu uji:

```bash
cd ../app
npm test
npm start
```

Uji endpoint lokal:

```bash
curl -sS http://localhost:3000/api/info
curl -sS -X POST http://localhost:3000/api/lambda/hello -H 'Content-Type: application/json' -d '{"name":"Mahasiswa"}'
```

### 6. Deploy Aplikasi ke EC2

Ada 2 opsi, tergantung environment Anda.

#### Opsi A: Deploy via SSH (umum)

```bash
cd ../scripts
chmod +x deploy.sh
EC2_HOST=<EC2_PUBLIC_IP> KEY_PATH=<PATH_KE_PEM> ./deploy.sh
```

#### Opsi B: Deploy via SSM (jika SSH timeout)

Gunakan SSM jika port 22 diblok oleh policy jaringan lab meskipun security group sudah benar.

Catatan penting: di sebagian environment lab, instance EC2 bisa saja tidak pernah muncul di SSM meskipun instance `running`, IAM profile sudah benar, dan security group sudah membuka egress. Pada kondisi itu, anggap jalur SSM tidak tersedia di lab tersebut dan lanjutkan dengan opsi lain.

Indikasi SSM siap:

```bash
aws ssm describe-instance-information --output table
```

Instance harus muncul dengan status `Online`.

Jika output tetap kosong setelah menunggu 5-10 menit, jangan lanjut ke langkah `send-command` karena hasilnya biasanya `TargetNotConnected`.

Langkah deploy via SSM:

1. Ambil variabel dari output Terraform.

```bash
cd ../terraform
export PATH="/opt/homebrew/bin:$PATH"

INSTANCE_ID=$(terraform output -raw ec2_instance_id)
REGION=$(terraform output -raw app_env_template | awk -F= '/^AWS_REGION=/{print $2}')
BUCKET=$(terraform output -raw s3_bucket_name)
EC2_HOST=$(terraform output -raw ec2_public_ip)
LAMBDA_HELLO_WORLD=$(terraform output -raw lambda_hello_world_arn | awk -F: '{print $NF}')
LAMBDA_API_HANDLER_URL=$(terraform output -raw lambda_api_handler_url)
```

2. Buat paket aplikasi dan upload ke S3.

```bash
cd ../app
TMP_TGZ="/tmp/aws-practice-app-$(date +%s).tgz"
tar --exclude='node_modules' -czf "$TMP_TGZ" .

aws s3 cp "$TMP_TGZ" "s3://$BUCKET/deploy/app.tgz" --region "$REGION"
URL=$(aws s3 presign "s3://$BUCKET/deploy/app.tgz" --expires-in 3600 --region "$REGION")
```

3. Kirim perintah deploy ke EC2 lewat SSM.

```bash
cat > /tmp/ssm-deploy.json <<EOF
{
    "commands": [
        "set -e",
        "sudo mkdir -p /opt/app",
        "cd /opt/app",
        "sudo curl -fsSL '$URL' -o /tmp/app.tgz",
        "sudo tar -xzf /tmp/app.tgz -C /opt/app",
        "sudo chown -R ec2-user:ec2-user /opt/app",
        "cd /opt/app",
        "npm install --omit=dev",
        "cat > .env <<'ENVEOF'",
        "AWS_REGION=$REGION",
        "S3_BUCKET_NAME=$BUCKET",
        "LAMBDA_HELLO_WORLD=$LAMBDA_HELLO_WORLD",
        "LAMBDA_API_HANDLER_URL=$LAMBDA_API_HANDLER_URL",
        "EC2_HOST=$EC2_HOST",
        "PORT=3000",
        "ENVEOF",
        "pm2 delete aws-practice-app || true",
        "pm2 start src/index.js --name aws-practice-app",
        "pm2 save",
        "pm2 status"
    ]
}
EOF

CMD_ID=$(aws ssm send-command \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --parameters file:///tmp/ssm-deploy.json \
    --comment "Deploy aws-practice app via SSM" \
    --query 'Command.CommandId' \
    --output text \
    --region "$REGION")

aws ssm wait command-executed --command-id "$CMD_ID" --instance-id "$INSTANCE_ID" --region "$REGION"
aws ssm get-command-invocation --command-id "$CMD_ID" --instance-id "$INSTANCE_ID" --region "$REGION" \
    --query '{Status:Status,StdOut:StandardOutputContent,StdErr:StandardErrorContent}' --output json
```

4. Uji aplikasi di EC2.

```bash
curl -sS http://$EC2_HOST:3000/api/info
curl -sS -X POST http://$EC2_HOST:3000/api/lambda/hello \
    -H 'Content-Type: application/json' \
    -d '{"name":"Mahasiswa"}'
```

### 7. Uji Aplikasi di EC2

URL utama saat ini berjalan di port 3000:

```text
http://<EC2_PUBLIC_IP>:3000/
```

Contoh endpoint:

```bash
curl -sS http://<EC2_PUBLIC_IP>:3000/api/info
curl -sS -X POST http://<EC2_PUBLIC_IP>:3000/api/lambda/hello -H 'Content-Type: application/json' -d '{"name":"Mahasiswa"}'
```

Catatan:

- `http://<EC2_PUBLIC_IP>/` (port 80) tidak aktif secara default pada konfigurasi saat ini.
- Jika ingin tanpa `:3000`, tambahkan reverse proxy (Nginx) atau ubah app listen di port 80.

## Penjelasan Komponen

### EC2

- Instance type: `t2.micro`
- Security group membuka port `22`, `80`, `3000`
- App Node.js berjalan via PM2

### S3

- Bucket private
- Versioning enabled
- Server-side encryption AES256
- Prefix utama: `uploads/`, `processed/`

### Lambda

1. `hello-world` untuk invoke langsung dari app
2. `s3-trigger` otomatis dipanggil saat object dibuat di `uploads/`
3. `api-handler` diakses lewat Lambda Function URL (bukan API Gateway)

## Troubleshooting Cepat

### 1. InvalidClientTokenId

Kredensial atau session token tidak valid/expired.

```bash
aws configure list
aws sts get-caller-identity
```

### 2. Terraform plugin schema timeout di Mac

Biasanya karena binary Terraform Intel di mesin arm64.

```bash
export PATH="/opt/homebrew/bin:$PATH"
terraform version
```

### 3. AccessDenied saat apply

Biasanya karena region policy lab. Gunakan region yang diizinkan (default proyek ini `us-east-1`).

### 4. Aplikasi EC2 tidak bisa diakses di port 80

Aplikasi default berjalan di port 3000:

```text
http://<EC2_PUBLIC_IP>:3000/
```

### 5. `aws ssm describe-instance-information` kosong

Jika output hanya menampilkan header tabel kosong seperti di bawah, berarti instance belum terdaftar sebagai managed instance SSM:

```text
-----------------------------
|DescribeInstanceInformation|
+---------------------------+
```

Checklist cepat:

- Pastikan kredensial masih valid dengan `aws sts get-caller-identity`
- Pastikan EC2 benar-benar `running`
- Tunggu 5-10 menit setelah instance dibuat ulang
- Jika tetap kosong dan `aws ssm start-session --target <INSTANCE_ID>` memberi error `TargetNotConnected`, anggap SSM tidak tersedia di environment lab tersebut

Pada kondisi ini, jangan lanjutkan langkah deploy via SSM di atas.

## Cleanup (Wajib setelah praktikum)

```bash
cd terraform
terraform destroy
```

Ini penting untuk mencegah resource tetap aktif dan menimbulkan biaya.

## Lisensi

MIT
