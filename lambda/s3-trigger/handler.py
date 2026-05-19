"""
Lambda Function: s3-trigger
Fungsi ini otomatis dipanggil saat file baru di-upload ke S3 bucket
di folder "uploads/".

Apa yang dilakukan fungsi ini:
  1. Mendapat notifikasi dari S3 event
  2. Membaca metadata file yang di-upload
  3. Membuat file ringkasan di folder "processed/"

Cara test manual:
  aws s3 cp test.txt s3://<bucket-name>/uploads/test.txt
"""
import json
import logging
import os
import urllib.parse
from datetime import datetime

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3_client = boto3.client("s3")


def lambda_handler(event, context):
    """
    Dipanggil otomatis oleh S3 event notification.
    
    Parameters:
        event (dict): S3 event dengan informasi bucket dan object
        context: Informasi runtime Lambda
    """
    logger.info("S3 event diterima: %s", json.dumps(event))
    
    processed_files = []
    errors = []
    
    for record in event.get("Records", []):
        try:
            result = process_s3_record(record)
            processed_files.append(result)
        except Exception as e:
            logger.error("Error memproses record: %s", str(e))
            errors.append(str(e))
    
    response = {
        "statusCode": 200 if not errors else 207,
        "processed": processed_files,
        "errors": errors,
    }
    
    logger.info("Selesai. Diproses: %d file, Error: %d", len(processed_files), len(errors))
    return response


def process_s3_record(record):
    """Memproses satu S3 event record."""
    # Ambil info bucket dan object dari event
    bucket_name = record["s3"]["bucket"]["name"]
    object_key = urllib.parse.unquote_plus(record["s3"]["object"]["key"])
    object_size = record["s3"]["object"].get("size", 0)
    event_time = record.get("eventTime", datetime.utcnow().isoformat())
    
    logger.info("Memproses file: s3://%s/%s (%d bytes)", bucket_name, object_key, object_size)
    
    # Dapatkan metadata tambahan dari S3
    try:
        head_response = s3_client.head_object(Bucket=bucket_name, Key=object_key)
        content_type = head_response.get("ContentType", "unknown")
        etag = head_response.get("ETag", "").strip('"')
    except Exception as e:
        logger.warning("Tidak bisa mengambil metadata: %s", str(e))
        content_type = "unknown"
        etag = "unknown"
    
    # Buat nama file output di folder processed/
    filename = object_key.split("/")[-1]
    processed_key = f"processed/{filename}.json"
    
    # Buat ringkasan/laporan file
    summary = {
        "original_key": object_key,
        "bucket": bucket_name,
        "filename": filename,
        "size_bytes": object_size,
        "content_type": content_type,
        "etag": etag,
        "event_time": event_time,
        "processed_at": datetime.utcnow().isoformat() + "Z",
        "status": "processed",
        "message": f"File '{filename}' berhasil diproses oleh Lambda s3-trigger",
    }
    
    # Simpan ringkasan ke S3
    s3_client.put_object(
        Bucket=bucket_name,
        Key=processed_key,
        Body=json.dumps(summary, indent=2, ensure_ascii=False),
        ContentType="application/json",
    )
    
    logger.info("Ringkasan disimpan ke: s3://%s/%s", bucket_name, processed_key)
    
    return {
        "original": object_key,
        "processed": processed_key,
    }
