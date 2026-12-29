## Prerequisites

- An s3 bucket named `$company-infrastructure-cloudtrail` in $region, with versioning turned on, which holds the account's cloudtrail logs and must exist before the global infrastructure is applied. Versioning is required: the logs are locked with object lock, which works only on a versioned bucket, so the apply fails without it. Make the bucket once, by hand, with object lock turned on, which turns on versioning too:

  ```sh
  aws s3api create-bucket --bucket $company-infrastructure-cloudtrail --region $region --create-bucket-configuration LocationConstraint=$region --object-lock-enabled-for-bucket
  ```

  In us-east-1, leave out `--create-bucket-configuration` and its value. The `deploy` image has the aws cli, so once it's built, `IMAGE_TAG="local" docker compose run --rm deploy shell` opens a shell to run it in.

  If the bucket was already made without object lock, turn versioning on, and the apply then turns object lock on:

  ```sh
  aws s3api put-bucket-versioning --bucket $company-infrastructure-cloudtrail --versioning-configuration Status=Enabled
  ```

  `aws s3api get-bucket-versioning --bucket $company-infrastructure-cloudtrail` shows whether it's on. Once object lock is on, neither can be turned off.
- No other trail recording the account's management events, since this one is meant to stand alone for the whole account. `aws cloudtrail describe-trails` lists any there is, whether from another project's repo, made by hand or an organization's. Aws delivers the first copy of those events free and charges $2.00 per 100,000 for each further copy, so where there's a trail already, decide whether the account needs this one too.

## Infrastructure

### Layers

- **Global**:
  - The account's cloudtrail trail, deployed once for the whole account, from this repo alone, whatever other projects the account holds. A second repo deploying it would take over the same bucket's policy and stop this trail's logs from arriving.
  - The trail, `$project-cloudtrail`, records the account's management events, in every region: who created, changed, deleted or read the settings of what, when, from where, and whether it was allowed. It covers every enabled region, one enabled later included, and every stage and project in the account, so nothing has to be added to it as the account grows; most resource names hold their project and stage, which picks one stage's events out. It doesn't record reads and writes of the data in a resource, like the objects in a bucket, or requests to a cluster's kubernetes api.
  - The logs' protection, on the `$company-infrastructure-cloudtrail` bucket. Each log is locked for 400 days from when it's written and expires after them. The bucket's policy lets only the trail write to it, and refuses everyone deleting a log or overriding its lock, so tampering takes changing the policy first, which the trail records. Cloudtrail also writes a signed digest of the logs every hour, which shows whether any was changed or removed.

### Deploying Infrastructure

1. **Deploy the global infrastructure**

   Apply it before the first stage: the trail records only from when it's applied, and cloudtrail's own event history, which needs no trail, goes back only 90 days.

   To keep logs longer or shorter, change `local.cloudtrail_log_retention_days` in `infrastructure/global` and apply again. The expiry applies to every log in the bucket, but the lock only to those written after, and each log already there keeps the lock it has. So after raising it, extend the older logs' locks too, with an s3 batch operations job that sets object lock retention, or they go unlocked for their last days. After lowering it, older logs drop out of listings and queries at the new age, but aren't deleted until their own locks end.

### Accessing Infrastructure

1. **Check the cloudtrail logs**, in the global infrastructure's deploy shell, from the repo root:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure/global common
   aws cloudtrail get-trail-status --name "$CLOUDTRAIL_ARN"
   aws cloudtrail validate-logs --trail-arn "$CLOUDTRAIL_ARN" --start-time <yyyy-mm-dd>T00:00:00Z
   aws s3 ls --recursive "s3://$CLOUDTRAIL_BUCKET_NAME/AWSLogs/" | tail
   ```

   `get-trail-status` shows whether the trail is recording and when it last delivered, usually within minutes of an event. `validate-logs` checks every log since the start time against the digests, and is the proof that none was changed or removed; the first digest comes about an hour after the trail starts.

2. **Query the cloudtrail logs**, whenever there's a question to answer, with athena, which runs sql on the logs where they are. Nothing has to be set up beforehand: a table defined at any time reads every log still in the bucket. Aws gives the table to define in [its athena documentation](https://docs.aws.amazon.com/athena/latest/ug/create-cloudtrail-table-partition-projection.html), for one region's logs at a time; put `$company-infrastructure-cloudtrail` in it as the bucket. Keep athena's query results in another bucket, since this one refuses them. Tools that read cloudtrail logs from s3, like a siem, read the same bucket.

## Teardown

1. **Destroy the global infrastructure**

   It stops the trail for the whole account, so nothing in it is recorded after, whichever project it belongs to. Where other projects or stages stay, `unscaffold.sh` stops their recording too, so have another repo's global infrastructure take the trail on, right after. The `$company-infrastructure-cloudtrail` bucket was made by hand and stays, with every log in it, each still locked until its 400 days end. The bucket's policy and expiry rule go, so the logs no longer expire on their own, and anyone allowed to override locks can delete them. Once the locks have ended and nobody needs the logs, empty the bucket, every version included, and delete it by hand.
