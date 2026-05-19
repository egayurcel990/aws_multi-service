variable "aws_region" {
  description = "AWS region untuk deploy semua resource"
  type        = string
  default     = "us-east-1" # Region lab voaclabs biasanya memberi izin di us-east-1
}

variable "project_name" {
  description = "Nama proyek, digunakan sebagai prefix resource"
  type        = string
  default     = "aws-practice"
}

variable "environment" {
  description = "Environment (dev/staging/prod)"
  type        = string
  default     = "dev"
}

# ─────────────────────────────────────────────
# EC2 Variables
# ─────────────────────────────────────────────
variable "ec2_instance_type" {
  description = "Tipe instance EC2"
  type        = string
  default     = "t2.micro" # Free Tier eligible
}

variable "ec2_ami_id" {
  description = "AMI ID untuk EC2. Kosongkan agar otomatis memakai Amazon Linux 2023 terbaru di region aktif."
  type        = string
  default     = ""
}

variable "key_pair_name" {
  description = "Nama Key Pair EC2 untuk SSH. Buat dulu di AWS Console sebelum apply."
  type        = string
  default     = "handson-key"
}

variable "my_ip_cidr" {
  description = "IP address Anda dalam format CIDR untuk akses SSH (contoh: 203.0.113.10/32)"
  type        = string
  default     = "0.0.0.0/0" # Ganti dengan IP Anda sendiri untuk keamanan!
}

variable "ec2_existing_instance_profile_name" {
  description = "Nama IAM Instance Profile yang sudah ada. Jika diisi, Terraform tidak membuat IAM role/profile baru untuk EC2."
  type        = string
  default     = "LabInstanceProfile"
}

variable "lambda_existing_role_name" {
  description = "Nama IAM role Lambda yang sudah ada. Jika diisi, Terraform tidak membuat IAM role/policy Lambda baru."
  type        = string
  default     = "LabRole"
}
