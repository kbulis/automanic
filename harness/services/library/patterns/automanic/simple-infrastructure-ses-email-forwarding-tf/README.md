## Infrastructure

### Layers

- **Global**:
  - Ses receiving email for $email_domain, verified as an ses identity with its mail exchange record pointing to ses in $region, and signing email it sends from $email_domain with easy dkim, so forwarded email is authenticated as $email_domain's own. They exist once in the account, whichever stage receives email.
  - The forwarding recipients, $recipients, each verified as an ses identity.
- **$application**:
  - An ses receipt rule set, one per stage, named `<project>-$application-<stage>-emails`; read it from the `rule_set_name_emails` output rather than spelling it out. Ses reads only one active rule set per account and region, so only one stage receives email at a time, and terraform doesn't choose which; you activate it by hand.
  - A forwarder lambda, named in the `function_name_forwarder` output, that forwards each email ses receives, from an address at $email_domain, to the recipients that the stage's forwarding configuration maps the receiving address to. The configuration, `configuration/$email_domain.json` in the $bucket bucket, maps each address at $email_domain to one or more of $recipients. Terraform uploads it with no entries once and never changes it after, so its entries are edited in s3.
  - Retries: an email the forwarder fails on stays on the queue and is retried until sqs expires its notification, 7 days after it arrived, so fixing the cause within that time delivers it. Received emails expire from the bucket after 30 days, long after their notifications.

### Deploying Infrastructure

1. **Deploy the global infrastructure**

   Apply it before the $application application's first stage, so $email_domain is verified before ses delivers to it; each stage reads $email_domain and its recipients from the global infrastructure's outputs, so it can't plan until then. Applying it makes ses email each recipient a verification link: click every one, since ses refuses an email while any of its recipients is unverified. The apply waits for $email_domain to be verified but not for its dkim records, which ses can take up to 72 hours to detect; until it does, forwarded email isn't signed as $email_domain's.

2. **Activate the $application receipt rule set** of the stage that should receive email, here `prod`, from `$application`, once that stage's $application infrastructure is applied:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure prod
   aws ses set-active-receipt-rule-set --rule-set-name "$RULE_SET_NAME_EMAILS"
   ```

   Activating it replaces whichever rule set was active before, from any stage or application in the account.

3. **Add forwarding entries** to the stage's `configuration/$email_domain.json` in the $bucket bucket, mapping each address at $email_domain to the recipients it forwards to. Until it has entries, nothing is forwarded.

4. **Request ses production access** in $region, once per account, from the ses console, before relying on forwarding. Ses accounts start in the sandbox, where ses sends only to addresses verified in the account, so until then the forwarder reaches only $recipients, not an outside address like a gmail inbox.

## Teardown

1. **Deactivate the $application receipt rule set** of the stage, if it's the active one, from `$application`, since ses won't delete the active rule set, so destroying the stage fails until it's deactivated:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure dev
   aws ses set-active-receipt-rule-set
   ```

2. **Destroy the $application infrastructure**

   Destroying it deletes the forwarding configuration with the $bucket bucket, entries edited in s3 included, so copy it out first to keep them.

3. **Destroy the global infrastructure**

   Destroy it only after every stage that receives email is gone.
