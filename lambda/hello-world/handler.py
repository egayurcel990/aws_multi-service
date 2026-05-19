"""
Lambda Function: hello-world
Fungsi paling sederhana untuk memahami cara kerja AWS Lambda.

Cara test:
  1. Via AWS Console → Lambda → Test
  2. Via AWS CLI: aws lambda invoke --function-name aws-practice-dev-hello-world output.json
  3. Via aplikasi Node.js (s3-operations.js)
"""
import json
import logging
import os
from datetime import datetime

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def lambda_handler(event, context):
    """
    Entry point Lambda function.
    
    Parameters:
        event (dict): Data yang dikirim saat Lambda dipanggil
        context: Informasi runtime Lambda
    
    Returns:
        dict: Response dengan statusCode dan body
    """
    logger.info("Event diterima: %s", json.dumps(event))
    
    # Ambil nama dari event (opsional)
    name = event.get("name", "Dunia")
    
    response_body = {
        "message": f"Halo, {name}! Lambda berhasil dijalankan! 🎉",
        "timestamp": datetime.utcnow().isoformat() + "Z",
        "environment": os.environ.get("ENV", "unknown"),
        "project": os.environ.get("PROJECT_NAME", "unknown"),
        "function_name": context.function_name,
        "request_id": context.aws_request_id,
    }
    
    logger.info("Response: %s", json.dumps(response_body))
    
    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
        },
        "body": json.dumps(response_body, ensure_ascii=False),
    }
