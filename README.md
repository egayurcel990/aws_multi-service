# AWS Multi-Service Deployment

> Infrastructure as Code project deploying a Node.js application on AWS using Terraform — covering EC2, S3, and Lambda in a single automated stack.

---

## Architecture

```
Internet
    │
    ▼
EC2 t2.micro (Node.js/Express — port 3000)
    │
    ├──► S3 Bucket (versioning + AES256 encryption)
    │         │
    │         └──► Lambda: s3-trigger (auto-invoked on uploads/*)
    │
    ├──► Lambda: hello-world (invoked directly from app)
    │
    └──► Lambda: api-handler (exposed via Function URL)
```

All infrastructure is provisioned and torn down with a single `terraform apply` / `terraform destroy`.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Cloud Provider | AWS (us-east-1) |
| IaC | Terraform 1.5+ |
| Compute | EC2 t2.micro (Amazon Linux 2023) |
| Storage | S3 (private, versioned, encrypted) |
| Serverless | AWS Lambda (Python 3.x) |
| App Runtime | Node.js 20 + Express |
| Process Manager | PM2 |
| Auth | IAM Roles + Instance Profile |

---

## Project Structure

```
aws-multi-service-deployment/
├── terraform/
│   ├── main.tf               # Provider, security group, IAM, EC2 instance
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/
│       ├── ec2/              # EC2 + userdata bootstrap script
│       ├── s3/               # S3 bucket with versioning & encryption
│       └── lambda/           # 3 Lambda functions + Function URL
├── app/
│   ├── src/
│   │   ├── index.js          # Express server
│   │   ├── s3-operations.js  # S3 upload/download/list
│   │   ├── lambda-invoke.js  # Lambda invocation helper
│   │   └── test-aws.js       # AWS connectivity tests
│   └── public/
│       └── index.html        # Web UI
├── lambda/
│   ├── hello-world/handler.py
│   ├── s3-trigger/handler.py
│   └── api-handler/handler.py
└── scripts/
    ├── deploy.sh             # SSH-based deploy script
    └── cleanup.sh
```

---

## Prerequisites

- AWS CLI v2+
- Terraform v1.5+
- Node.js v20+
- AWS account with permissions for EC2, S3, Lambda, IAM, SSM
- An EC2 Key Pair created in the target region

---

## Deployment

### 1. Configure AWS Credentials

```bash
aws configure set aws_access_key_id     <ACCESS_KEY>
aws configure set aws_secret_access_key <SECRET_KEY>
aws configure set aws_session_token     <SESSION_TOKEN>
aws configure set region                us-east-1
aws configure set output                json

# Verify
aws sts get-caller-identity
```

### 2. Provision Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

After apply, note the outputs:

```
ec2_public_ip          = "x.x.x.x"
s3_bucket_name         = "aws-practice-dev-xxxxxxxx"
lambda_hello_world_arn = "arn:aws:lambda:..."
lambda_api_handler_url = "https://xxxx.lambda-url.us-east-1.on.aws/"
```

### 3. Run App Locally

```bash
cd ../app
npm install
cp .env.example .env
# Fill .env with values from: terraform output -raw app_env_template

npm test    # verify AWS connectivity
npm start   # start server on localhost:3000
```

Test endpoints:

```bash
curl http://localhost:3000/api/info
curl -X POST http://localhost:3000/api/lambda/hello \
  -H 'Content-Type: application/json' \
  -d '{"name":"YourName"}'
```

### 4. Deploy to EC2

```bash
# Copy key and set permissions
cp /path/to/your-key.pem ~/your-key.pem
chmod 400 ~/your-key.pem

# Upload app files
ssh -i ~/your-key.pem -p 222 ec2-user@<EC2_IP> "mkdir -p ~/app/src ~/app/public"
scp -i ~/your-key.pem -P 222 app/package.json app/package-lock.json ec2-user@<EC2_IP>:~/app/
scp -i ~/your-key.pem -P 222 app/src/*.js ec2-user@<EC2_IP>:~/app/src/
scp -i ~/your-key.pem -P 222 app/public/index.html ec2-user@<EC2_IP>:~/app/public/

# SSH in and start app
ssh -i ~/your-key.pem -p 222 ec2-user@<EC2_IP>
cd ~/app && npm install
# create .env with terraform output values
pm2 start src/index.js --name aws-practice-app
pm2 save
```

App is now live at `http://<EC2_IP>:3000`

---

## Lambda Functions

| Function | Trigger | Description |
|---|---|---|
| `hello-world` | Direct invoke from app | Returns greeting with timestamp |
| `s3-trigger` | S3 ObjectCreated on `uploads/*` | Processes new uploads automatically |
| `api-handler` | HTTP via Function URL | REST-like handler, no API Gateway needed |

---

## Cleanup

```bash
cd terraform
terraform destroy
```

This removes all AWS resources: EC2, S3, Lambda, IAM roles, and security groups.

---

## Key Learnings

- Modular Terraform structure separating EC2, S3, and Lambda concerns
- IAM Instance Profile pattern for EC2-to-AWS service authentication
- Lambda Function URL as a lightweight API Gateway alternative
- Event-driven architecture with S3-triggered Lambda
- SSH over non-standard port (222) as a firewall bypass strategy
- PM2 for Node.js process management in production

---

## Notes

> Session tokens in AWS Academy labs expire every few hours. If you get `ExpiredTokenException`, refresh credentials from the AWS Details panel and re-run `aws configure set`.
