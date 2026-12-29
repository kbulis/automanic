import email
import email.policy
import json
import logging
import os
from email.header import decode_header, make_header
from email.utils import formataddr, parseaddr
from urllib.parse import unquote_plus
import boto3

ses = boto3.client("sesv2")
s3 = boto3.client("s3")

log = logging.getLogger()
log.setLevel(os.environ.get("LOG_LEVEL", "INFO").upper())


def handler(event, context):
    for record in event.get("Records", []):
        for notification in json.loads(record["body"]).get("Records", []):
            key = unquote_plus(notification["s3"]["object"]["key"])
            forward(os.environ["EMAIL_BUCKET"], key)


def forward(bucket, key):
    try:
        raw = s3.get_object(Bucket=bucket, Key=key)["Body"].read()
    except s3.exceptions.NoSuchKey:
        log.warning(f"skipping {key}: no longer in the bucket")
        return
    message = email.message_from_bytes(raw)
    if message.get("X-SES-Virus-Verdict", "").upper() == "FAIL":
        log.warning(f"skipping {key}: ses found a virus")
        return
    sender = message.get("From", "")
    name, address = parseaddr(str(make_header(decode_header(sender))))
    if "Reply-To" not in message and sender:
        message["Reply-To"] = sender
    for header in ("Return-Path", "Sender", "DKIM-Signature", "From"):
        del message[header]
    local, _, host = address.partition("@")
    source = f"{name or local} ({host})" if host else name or address or "unknown sender"
    message["From"] = formataddr((f"{source} via $email_domain", "forwarder@$email_domain"))
    recipient = [receiver.strip() for receiver in "$recipients".split(",")][0]
    ses.send_email(
        Destination={"ToAddresses": [recipient]},
        Content={
            "Raw": {
                "Data": message.as_bytes(
                    policy=email.policy.compat32.clone(linesep="\r\n", mangle_from_=False)
                )
            }
        },
    )
    log.info(f"forwarded {key} from {address} to {recipient}")
