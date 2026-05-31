import { readFile } from "node:fs/promises";

import { HeadObjectCommand, PutObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { GetCallerIdentityCommand, STSClient } from "@aws-sdk/client-sts";

const endpoint = process.env.LOCALSTACK_ENDPOINT ?? "http://localhost:4566";
const region = process.env.AWS_REGION ?? "us-east-1";
const bucketName = process.env.BUCKET_NAME;
const objectKey = process.env.OBJECT_KEY ?? "incoming/customer-profile.json";
const payloadFile = process.env.PAYLOAD_FILE ?? "./customer-profile.json";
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

const sts = new STSClient({
  region,
  endpoint,
  credentials
});

const identity = await sts.send(new GetCallerIdentityCommand({}));

await s3.send(
  new PutObjectCommand({
    Bucket: bucketName,
    Key: objectKey,
    Body: payloadBody,
    ContentType: "application/json"
  })
);

const headObject = await s3.send(new HeadObjectCommand({ Bucket: bucketName, Key: objectKey }));

console.log(
  JSON.stringify(
    {
      endpoint,
      region,
      bucketName,
      objectKey,
      payloadFile,
      iamUserName: process.env.IAM_USER_NAME,
      callerArn: identity.Arn,
      uploadedObject: {
        contentType: headObject.ContentType,
        contentLength: headObject.ContentLength,
        etag: headObject.ETag
      }
    },
    null,
    2
  )
);

console.error(
  "Note: IAM users and access keys are real LocalStack resources here, but community-mode policy enforcement is not equivalent to real AWS."
);