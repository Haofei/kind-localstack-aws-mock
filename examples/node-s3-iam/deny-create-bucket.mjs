import { CreateBucketCommand, S3Client } from "@aws-sdk/client-s3";

const endpoint = process.env.MINIO_ENDPOINT ?? "http://localhost:9000";
const region = process.env.AWS_REGION ?? "us-east-1";
const bucketName = process.env.BUCKET_NAME;
const minioUserName = process.env.MINIO_USER_NAME;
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

const s3 = new S3Client({
  region,
  endpoint,
  credentials,
  forcePathStyle: true
});

try {
  await s3.send(new CreateBucketCommand({ Bucket: bucketName }));

  console.error(
    JSON.stringify(
      {
        endpoint,
        region,
        bucketName,
        minioUserName,
        status: "unexpected-success",
        message: "CreateBucket succeeded, but this example expects a permission failure."
      },
      null,
      2
    )
  );

  process.exitCode = 1;
} catch (error) {
  const reason = error.Code ?? error.code ?? error.name;

  console.log(
    JSON.stringify(
      {
        endpoint,
        region,
        bucketName,
        minioUserName,
        status: "denied",
        reason,
        message: error.message
      },
      null,
      2
    )
  );

  console.error(
    "Note: this demo uses a MinIO user without CreateBucket permission, so the request should fail with AccessDenied."
  );
}