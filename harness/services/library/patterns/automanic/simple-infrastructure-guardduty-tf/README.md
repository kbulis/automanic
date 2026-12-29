## Prerequisites

- Guardduty not yet turned on in the account in $region, since this deployment is meant to stand alone for the whole account there and aws allows one detector per region. `aws guardduty list-detectors --region $region` lists it if there is one. Where another project's repo runs it, leave it there; where it was turned on by hand, turn it off first, or the apply fails.

## Infrastructure

### Layers

- **Global**:
  - The account's guardduty threat detection in $region, shared by every project and stage there. It's deployed once for the whole account in that region, from this repo alone. A second repo deploying it to $region fails, since the region already has its detector.
  - A guardduty detector, which watches api activity, network traffic and dns lookups, bucket access, database logins and eks audit logs in $region for signs of an intrusion, from aws's own copies of them, so nothing has to be deployed or logged for it. It also sees changes to global services, like iam, but nothing else outside $region, so stolen credentials used in another region go undetected there. It blocks nothing, and keeps what it finds for 90 days.
  - An sns topic, `$project-guardduty-findings`, in the `guardduty_topic_arn` output, that receives each finding of high and critical severity, 7 and up, whole, as json, whichever project it's about, though the topic has this one's name. It's there for notifications to subscribe to, like a function that posts to chat or pages someone. Nothing subscribes to it yet, and sns keeps no message it has nobody to send to, so until something does, findings are only in guardduty.

### Deploying Infrastructure

1. **Deploy the global infrastructure**

   It turns guardduty on in $region alone. Each other region to watch takes a deployment of its own, from a repo whose region it is.

   Guardduty bills by the activity it analyzes, about $4.00 per million management events, $0.80 per million reads and writes of bucket objects, $1.60 per million eks audit events, $1.00 per gb of network and dns logs, and $1.00 a month per vcpu of the rds databases it watches. An account that never had guardduty gets 30 days free, and guardduty's usage page estimates the monthly cost from them.

### Accessing Infrastructure

1. **Check guardduty's findings**, in the global infrastructure's deploy shell, from the repo root:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure/global common
   aws guardduty list-findings --detector-id "$GUARDDUTY_DETECTOR_ID"
   aws guardduty get-findings --detector-id "$GUARDDUTY_DETECTOR_ID" --finding-ids <finding id>
   ```

   `list-findings` lists the findings by id and `get-findings` shows what one found, as the guardduty console does, in $region. Findings of severity 7 and up are high or critical, and the ones to look at first.

2. **Test guardduty's topic**, in the same shell, once something subscribes to it:

   ```sh
   aws sns list-subscriptions-by-topic --topic-arn "$GUARDDUTY_TOPIC_ARN"
   aws guardduty create-sample-findings --detector-id "$GUARDDUTY_DETECTOR_ID" --finding-types 'CryptoCurrency:EC2/BitcoinTool.B!DNS'
   ```

   It makes a harmless finding, marked as a sample, that reaches the topic's subscribers within minutes, as a real one would.

   Anyone allowed to in iam can turn the detector off, or remove the topic, its subscriptions or the rule that feeds it, and findings then stop arriving without warning. Where the account has a cloudtrail trail, it records who did, and when.

## Teardown

1. **Destroy the global infrastructure**

   It turns guardduty off in $region for the whole account, and deletes every finding, and the topic with its subscriptions, so export any you want to keep first. Where other projects or stages stay in $region, `unscaffold.sh` leaves them unwatched too, so have another repo's global infrastructure take guardduty on, right after.
