import { readFile } from "node:fs/promises";

import { HeadObjectCommand, PutObjectCommand, S3Client } from "@aws-sdk/client-s3";

const endpoint = process.env.MINIO_ENDPOINT ?? "http://localhost:9000";
const region = process.env.AWS_REGION ?? "us-east-1";
const bucketName = process.env.BUCKET_NAME;
const allowedPrefix = process.env.ALLOWED_PREFIX ?? "incoming/";
const objectKey = process.env.OBJECT_KEY ?? "incoming/customer-profile.json";
const deniedObjectKey = process.env.DENIED_OBJECT_KEY ?? "restricted/customer-profile.json";
const payloadFile = process.env.PAYLOAD_FILE ?? "./customer-profile.json";
const minioUserName = process.env.MINIO_USER_NAME;
const policyName = process.env.POLICY_NAME;
const credentials = {
  accessKeyId: process.env.AWS_ACCESS_KEY_ID,
  secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY
};

if (!bucketName) {
  throw new Error("BUCKET_NAME is required.");
}

if (!credentials.accessKeyId || !credentials.secretAccessKey) {
  throw new Error("AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY are required.");
}

const payloadBody = await readFile(payloadFile);

const s3 = new S3Client({
  region,
  endpoint,
  credentials,
  forcePathStyle: true
});

const uploadObject = async (resourceKey) => {
  await s3.send(
    new PutObjectCommand({
      Bucket: bucketName,
      Key: resourceKey,
      Body: payloadBody,
      ContentType: "application/json"
    })
  );
};

await uploadObject(objectKey);

const headObject = await s3.send(new HeadObjectCommand({ Bucket: bucketName, Key: objectKey }));

let deniedUpload;

try {
  await uploadObject(deniedObjectKey);
  deniedUpload = {
    objectKey: deniedObjectKey,
    status: "unexpected-success"
  };
  process.exitCode = 1;
} catch (error) {
  deniedUpload = {
    objectKey: deniedObjectKey,
    status: "blocked",
    reason: error.code ?? error.name,
    message: error.message
  };
}

console.log(
  JSON.stringify(
    {
      endpoint,
      region,
      bucketName,
      allowedPrefix,
      objectKey,
      deniedObjectKey,
      payloadFile,
      minioUserName,
      policyName,
      uploadedObject: {
        contentType: headObject.ContentType,
        contentLength: headObject.ContentLength,
        etag: headObject.ETag
      },
      deniedUpload
    },
    null,
    2
  )
);

console.error(
  "Note: this demo uses a MinIO policy that allows access only under the configured prefix. The restricted upload should fail with AccessDenied."
);