"use strict";

const { LambdaClient, InvokeCommand } = require("@aws-sdk/client-lambda");

const lambda = new LambdaClient({ region: process.env.AWS_REGION || "ap-southeast-1" });

/**
 * Invoke Lambda hello-world
 * @param {Object} payload - Data yang dikirim ke Lambda
 * @returns {Promise<Object>} Parsed response dari Lambda
 */
async function invokeHelloWorld(payload = {}) {
  const functionName = process.env.LAMBDA_HELLO_WORLD;
  if (!functionName) throw new Error("LAMBDA_HELLO_WORLD belum dikonfigurasi di .env");

  return invokeLambda(functionName, payload);
}

/**
 * Invoke Lambda api-handler via Lambda Function URL
 * @param {string} method - HTTP method (GET, POST, DELETE)
 * @param {string} path - URL path (contoh: /files)
 * @param {Object} body - Request body
 * @returns {Promise<Object>} Response dari Lambda
 */
async function invokeApiHandler(method, path, body = {}) {
  const functionUrl = process.env.LAMBDA_API_HANDLER_URL;
  if (!functionUrl) throw new Error("LAMBDA_API_HANDLER_URL belum dikonfigurasi di .env");

  // Panggil via Function URL menggunakan fetch (Node.js 18+)
  const url = `${functionUrl.replace(/\/$/, "")}${path}`;
  const options = {
    method,
    headers: { "Content-Type": "application/json" },
  };

  if (method !== "GET" && Object.keys(body).length > 0) {
    options.body = JSON.stringify(body);
  }

  const response = await fetch(url, options);
  const data = await response.json();

  return {
    statusCode: response.status,
    body: JSON.stringify(data),
  };
}

/**
 * Helper: Invoke Lambda function secara langsung (synchronous)
 * @param {string} functionName - Nama atau ARN Lambda
 * @param {Object} payload - Event yang dikirim ke Lambda
 * @returns {Promise<Object>} Parsed response
 */
async function invokeLambda(functionName, payload) {
  const command = new InvokeCommand({
    FunctionName: functionName,
    InvocationType: "RequestResponse", // Synchronous
    Payload: Buffer.from(JSON.stringify(payload)),
  });

  const response = await lambda.send(command);

  // Decode response payload
  const resultStr = Buffer.from(response.Payload).toString("utf-8");
  const result = JSON.parse(resultStr);

  // Cek apakah Lambda error
  if (response.FunctionError) {
    throw new Error(`Lambda error: ${result.errorMessage || resultStr}`);
  }

  // Parse body jika ada
  if (result.body && typeof result.body === "string") {
    try {
      result.parsedBody = JSON.parse(result.body);
    } catch {
      result.parsedBody = result.body;
    }
  }

  console.log(`λ Lambda '${functionName}' dipanggil. Status: ${result.statusCode}`);
  return result;
}

module.exports = { invokeHelloWorld, invokeApiHandler, invokeLambda };
