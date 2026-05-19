"use strict";

require("dotenv").config();
const express = require("express");
const multer = require("multer");
const path = require("path");
const { uploadFile, downloadFile, listFiles, deleteFile, generatePresignedUrl } = require("./s3-operations");
const { invokeHelloWorld, invokeApiHandler } = require("./lambda-invoke");

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(express.static(path.join(__dirname, "../public")));

// Multer untuk upload file (simpan di memory, bukan disk)
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024 }, // Maks 10MB
  fileFilter: (req, file, cb) => {
    // Izinkan hanya tipe file tertentu
    const allowed = ["text/plain", "image/jpeg", "image/png", "application/pdf", "application/json"];
    if (allowed.includes(file.mimetype)) {
      cb(null, true);
    } else {
      cb(new Error(`Tipe file tidak diizinkan: ${file.mimetype}`));
    }
  },
});

// ─────────────────────────────────────────────
// Routes: Info
// ─────────────────────────────────────────────

app.get("/api/info", (req, res) => {
  res.json({
    app: "AWS Practice App",
    version: "1.0.0",
    services: {
      s3_bucket: process.env.S3_BUCKET_NAME || "tidak dikonfigurasi",
      lambda_hello_world: process.env.LAMBDA_HELLO_WORLD || "tidak dikonfigurasi",
      lambda_api_url: process.env.LAMBDA_API_HANDLER_URL || "tidak dikonfigurasi",
      region: process.env.AWS_REGION || "tidak dikonfigurasi",
    },
  });
});

// ─────────────────────────────────────────────
// Routes: S3
// ─────────────────────────────────────────────

// List semua file di S3
app.get("/api/s3/files", async (req, res) => {
  try {
    const files = await listFiles();
    res.json({ success: true, count: files.length, files });
  } catch (err) {
    console.error("Error list files:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// Upload file ke S3
app.post("/api/s3/upload", upload.single("file"), async (req, res) => {
  if (!req.file) {
    return res.status(400).json({ success: false, error: "Tidak ada file yang di-upload" });
  }
  try {
    const result = await uploadFile(req.file.buffer, req.file.originalname, req.file.mimetype);
    res.status(201).json({ success: true, ...result });
  } catch (err) {
    console.error("Error upload:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// Generate presigned URL untuk download
app.get("/api/s3/download/:filename", async (req, res) => {
  try {
    const url = await generatePresignedUrl(req.params.filename);
    res.json({ success: true, download_url: url, expires_in: "15 menit" });
  } catch (err) {
    console.error("Error presigned URL:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// Hapus file dari S3
app.delete("/api/s3/files/:filename", async (req, res) => {
  try {
    await deleteFile(req.params.filename);
    res.json({ success: true, message: `File '${req.params.filename}' berhasil dihapus` });
  } catch (err) {
    console.error("Error delete:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// ─────────────────────────────────────────────
// Routes: Lambda
// ─────────────────────────────────────────────

// Panggil Lambda hello-world
app.post("/api/lambda/hello", async (req, res) => {
  try {
    const { name } = req.body;
    const result = await invokeHelloWorld({ name });
    res.json({ success: true, result });
  } catch (err) {
    console.error("Error invoke Lambda:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// Proxy ke Lambda API Handler
app.all("/api/lambda/proxy/*", async (req, res) => {
  try {
    const proxyPath = req.path.replace("/api/lambda/proxy", "");
    const result = await invokeApiHandler(req.method, proxyPath, req.body);
    res.status(result.statusCode || 200).json(result.body ? JSON.parse(result.body) : {});
  } catch (err) {
    console.error("Error proxy Lambda:", err);
    res.status(500).json({ success: false, error: err.message });
  }
});

// ─────────────────────────────────────────────
// Error handler
// ─────────────────────────────────────────────
app.use((err, req, res, next) => {
  console.error("Unhandled error:", err);
  res.status(err.status || 500).json({ success: false, error: err.message });
});

// ─────────────────────────────────────────────
// Start server
// ─────────────────────────────────────────────
app.listen(PORT, () => {
  console.log(`\n🚀 AWS Practice App berjalan di http://localhost:${PORT}`);
  console.log(`📦 S3 Bucket  : ${process.env.S3_BUCKET_NAME || "belum dikonfigurasi"}`);
  console.log(`λ  Lambda     : ${process.env.LAMBDA_HELLO_WORLD || "belum dikonfigurasi"}`);
  console.log(`🌏 Region     : ${process.env.AWS_REGION || "belum dikonfigurasi"}\n`);
});

module.exports = app;
