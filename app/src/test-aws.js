/**
 * Script untuk test koneksi ke semua layanan AWS
 * Jalankan: node src/test-aws.js
 */
"use strict";

require("dotenv").config();
const { listFiles, uploadFile, deleteFile } = require("./s3-operations");
const { invokeHelloWorld } = require("./lambda-invoke");

async function runTests() {
  console.log("====================================");
  console.log(" AWS Practice — Test Koneksi");
  console.log("====================================\n");

  let passed = 0;
  let failed = 0;

  // Test 1: List S3 files
  await test("S3: List files", async () => {
    const files = await listFiles();
    console.log(`   Ditemukan ${files.length} file di S3`);
    return true;
  });

  // Test 2: Upload ke S3
  let uploadedKey;
  await test("S3: Upload file", async () => {
    const content = Buffer.from(`Test file dibuat pada ${new Date().toISOString()}`);
    const result = await uploadFile(content, "test-koneksi.txt", "text/plain");
    uploadedKey = result.key.replace("uploads/", "");
    console.log(`   Berhasil upload ke: ${result.key}`);
    return true;
  });

  // Test 3: Hapus file test
  if (uploadedKey) {
    await test("S3: Delete file", async () => {
      await deleteFile(uploadedKey);
      console.log(`   Berhasil hapus: ${uploadedKey}`);
      return true;
    });
  }

  // Test 4: Invoke Lambda
  await test("Lambda: Invoke hello-world", async () => {
    const result = await invokeHelloWorld({ name: "Tester" });
    const body = result.parsedBody || {};
    console.log(`   Response: ${body.message || JSON.stringify(body)}`);
    return result.statusCode === 200;
  });

  console.log("\n====================================");
  console.log(` Hasil: ${passed} berhasil, ${failed} gagal`);
  console.log("====================================\n");

  if (failed > 0) process.exit(1);

  async function test(name, fn) {
    process.stdout.write(`[TEST] ${name}... `);
    try {
      await fn();
      console.log("✅ BERHASIL");
      passed++;
    } catch (err) {
      console.log(`❌ GAGAL: ${err.message}`);
      failed++;
    }
  }
}

runTests().catch((err) => {
  console.error("Fatal error:", err);
  process.exit(1);
});
