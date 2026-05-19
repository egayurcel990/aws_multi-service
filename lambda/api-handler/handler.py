"""
Lambda Function: api-handler
REST API sederhana yang menangani berbagai endpoint.
Bisa dipanggil via Lambda Function URL (tanpa API Gateway).

Endpoints:
  GET  /           → Info API
  GET  /health     → Health check
  GET  /files      → List file di S3
  POST /files      → Upload file ke S3 (body: {filename, content})
  DELETE /files/{key} → Hapus file dari S3

Cara test:
  curl https://<function-url>/health
  curl -X POST https://<function-url>/files \
    -H "Content-Type: application/json" \
    -d '{"filename":"test.txt","content":"Hello World"}'
"""
import json
import logging
import os
import base64
from datetime import datetime

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3_client = boto3.client("s3")
S3_BUCKET = os.environ.get("S3_BUCKET", "")


def lambda_handler(event, context):
    """Entry point — routing berdasarkan HTTP method dan path."""
    logger.info("Event: %s", json.dumps({k: v for k, v in event.items() if k != "body"}))
    
    method = event.get("requestContext", {}).get("http", {}).get("method", "GET")
    path = event.get("rawPath", "/")
    
    try:
        if path == "/" or path == "":
            return handle_root()
        elif path == "/health":
            return handle_health()
        elif path == "/files" and method == "GET":
            return handle_list_files()
        elif path == "/files" and method == "POST":
            body = parse_body(event)
            return handle_upload_file(body)
        elif path.startswith("/files/") and method == "DELETE":
            file_key = path.replace("/files/", "", 1)
            return handle_delete_file(file_key)
        else:
            return error_response(404, f"Endpoint tidak ditemukan: {method} {path}")
    
    except ClientError as e:
        logger.error("AWS ClientError: %s", str(e))
        return error_response(500, f"AWS error: {e.response['Error']['Message']}")
    except Exception as e:
        logger.exception("Unexpected error")
        return error_response(500, f"Internal server error: {str(e)}")


# ─────────────────────────────────────────────
# Handlers
# ─────────────────────────────────────────────

def handle_root():
    return success_response({
        "api": "AWS Practice API",
        "version": "1.0.0",
        "environment": os.environ.get("ENV", "unknown"),
        "endpoints": [
            "GET  /",
            "GET  /health",
            "GET  /files",
            "POST /files",
            "DELETE /files/{key}",
        ],
    })


def handle_health():
    # Cek koneksi ke S3
    s3_status = "ok"
    try:
        s3_client.head_bucket(Bucket=S3_BUCKET)
    except Exception as e:
        s3_status = f"error: {str(e)}"
    
    return success_response({
        "status": "healthy" if s3_status == "ok" else "degraded",
        "timestamp": datetime.utcnow().isoformat() + "Z",
        "checks": {
            "lambda": "ok",
            "s3": s3_status,
        },
    })


def handle_list_files():
    prefix = "uploads/"
    response = s3_client.list_objects_v2(Bucket=S3_BUCKET, Prefix=prefix)
    
    files = []
    for obj in response.get("Contents", []):
        key = obj["Key"]
        if key == prefix:  # Skip folder marker
            continue
        files.append({
            "key": key,
            "filename": key.split("/")[-1],
            "size_bytes": obj["Size"],
            "last_modified": obj["LastModified"].isoformat(),
        })
    
    return success_response({
        "bucket": S3_BUCKET,
        "prefix": prefix,
        "count": len(files),
        "files": files,
    })


def handle_upload_file(body):
    filename = body.get("filename")
    content = body.get("content")
    
    if not filename or content is None:
        return error_response(400, "Body harus berisi 'filename' dan 'content'")
    
    # Sanitasi nama file (hindari path traversal)
    safe_filename = os.path.basename(filename)
    if not safe_filename:
        return error_response(400, "Nama file tidak valid")
    
    s3_key = f"uploads/{safe_filename}"
    
    # Encode content ke bytes
    if isinstance(content, str):
        content_bytes = content.encode("utf-8")
    else:
        content_bytes = str(content).encode("utf-8")
    
    s3_client.put_object(
        Bucket=S3_BUCKET,
        Key=s3_key,
        Body=content_bytes,
        ContentType="text/plain",
    )
    
    return success_response({
        "message": f"File '{safe_filename}' berhasil di-upload",
        "key": s3_key,
        "bucket": S3_BUCKET,
        "size_bytes": len(content_bytes),
    }, status_code=201)


def handle_delete_file(file_key):
    if not file_key:
        return error_response(400, "File key tidak boleh kosong")
    
    # Pastikan hanya bisa menghapus dari folder uploads/
    if not file_key.startswith("uploads/"):
        file_key = f"uploads/{file_key}"
    
    # Cek apakah file ada
    try:
        s3_client.head_object(Bucket=S3_BUCKET, Key=file_key)
    except ClientError:
        return error_response(404, f"File tidak ditemukan: {file_key}")
    
    s3_client.delete_object(Bucket=S3_BUCKET, Key=file_key)
    
    return success_response({
        "message": f"File '{file_key}' berhasil dihapus",
        "key": file_key,
    })


# ─────────────────────────────────────────────
# Helper Functions
# ─────────────────────────────────────────────

def parse_body(event):
    """Parse request body dari event."""
    body = event.get("body", "{}")
    if not body:
        return {}
    if event.get("isBase64Encoded"):
        body = base64.b64decode(body).decode("utf-8")
    try:
        return json.loads(body)
    except json.JSONDecodeError:
        return {}


def success_response(data, status_code=200):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(data, ensure_ascii=False, default=str),
    }


def error_response(status_code, message):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"error": message}, ensure_ascii=False),
    }
