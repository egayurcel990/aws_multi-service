"use strict";

const { S3Client, PutObjectCommand, GetObjectCommand, ListObjectsV2Command, DeleteObjectCommand } = require("@aws-sdk/client-s3");
const { getSignedUrl } = require("@aws-sdk/s3-request-presigner");

const s3 = new S3Client({ region: process.env.AWS_REGION || "ap-southeast-1" });
const BUCKET = process.env.S3_BUCKET_NAME;
const UPLOAD_PREFIX = "uploads/";

/**
 * Upload file ke S3
 * @param {Buffer} fileBuffer - Isi file dalam bentuk Buffer
 * @param {string} filename - Nama file
 * @param {string} contentType - MIME type file
 * @returns {Promise<{key, bucket, message}>}
 */
async function uploadFile(fileBuffer, filename, contentType = "application/octet-stream") {
  if (!BUCKET) throw new Error("S3_BUCKET_NAME belum dikonfigurasi di .env");

  const key = `${UPLOAD_PREFIX}${Date.now()}-${filename}`;

  const command = new PutObjectCommand({
    Bucket: BUCKET,
    Key: key,
    Body: fileBuffer,
    ContentType: contentType,
  });

  await s3.send(command);
  console.log(`✅ Upload berhasil: s3://${BUCKET}/${key}`);

  return {
    key,
    bucket: BUCKET,
    filename,
    size_bytes: fileBuffer.length,
    message: `File '${filename}' berhasil di-upload ke S3`,
  };
}

/**
 * List semua file di folder uploads/
 * @returns {Promise<Array>}
 */
async function listFiles() {
  if (!BUCKET) throw new Error("S3_BUCKET_NAME belum dikonfigurasi di .env");

  const command = new ListObjectsV2Command({
    Bucket: BUCKET,
    Prefix: UPLOAD_PREFIX,
  });

  const response = await s3.send(command);
  const contents = response.Contents || [];

  return contents
    .filter((obj) => obj.Key !== UPLOAD_PREFIX) // Hilangkan folder marker
    .map((obj) => ({
      key: obj.Key,
      filename: obj.Key.replace(UPLOAD_PREFIX, ""),
      size_bytes: obj.Size,
      last_modified: obj.LastModified,
    }));
}

/**
 * Generate presigned URL untuk download file (berlaku 15 menit)
 * @param {string} filename - Nama file (tanpa prefix)
 * @returns {Promise<string>} URL yang bisa diakses langsung
 */
async function generatePresignedUrl(filename) {
  if (!BUCKET) throw new Error("S3_BUCKET_NAME belum dikonfigurasi di .env");

  const key = filename.startsWith(UPLOAD_PREFIX) ? filename : `${UPLOAD_PREFIX}${filename}`;

  const command = new GetObjectCommand({
    Bucket: BUCKET,
    Key: key,
  });

  const url = await getSignedUrl(s3, command, { expiresIn: 900 }); // 15 menit
  return url;
}

/**
 * Download file dari S3 sebagai Buffer
 * @param {string} filename - Nama file (tanpa prefix)
 * @returns {Promise<Buffer>}
 */
async function downloadFile(filename) {
  if (!BUCKET) throw new Error("S3_BUCKET_NAME belum dikonfigurasi di .env");

  const key = filename.startsWith(UPLOAD_PREFIX) ? filename : `${UPLOAD_PREFIX}${filename}`;

  const command = new GetObjectCommand({ Bucket: BUCKET, Key: key });
  const response = await s3.send(command);

  // Konversi stream ke Buffer
  const chunks = [];
  for await (const chunk of response.Body) {
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

/**
 * Hapus file dari S3
 * @param {string} filename - Nama file (tanpa prefix)
 */
async function deleteFile(filename) {
  if (!BUCKET) throw new Error("S3_BUCKET_NAME belum dikonfigurasi di .env");

  const key = filename.startsWith(UPLOAD_PREFIX) ? filename : `${UPLOAD_PREFIX}${filename}`;

  const command = new DeleteObjectCommand({ Bucket: BUCKET, Key: key });
  await s3.send(command);
  console.log(`🗑️  Dihapus: s3://${BUCKET}/${key}`);
}

module.exports = { uploadFile, downloadFile, listFiles, deleteFile, generatePresignedUrl };
