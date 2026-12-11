"""Lambda ShopOps : reçoit une alarme CloudWatch via SNS,
 1) enregistre l'incident dans DynamoDB (table shopops-incidents)
 2) archive un rapport JSON dans S3 (incidents/AAAA-MM-JJ/<id>.json)
"""
import datetime
import json
import os
import uuid

import boto3

TABLE_NAME = os.environ["INCIDENTS_TABLE"]
BUCKET = os.environ["REPORTS_BUCKET"]

table = boto3.resource("dynamodb").Table(TABLE_NAME)
s3 = boto3.client("s3")


def handler(event, context):
    saved = []
    for record in event.get("Records", []):
        raw = record["Sns"]["Message"]
        try:
            alarm = json.loads(raw)  # message d'alarme CloudWatch (JSON)
        except json.JSONDecodeError:
            alarm = {"AlarmName": "inconnue", "NewStateReason": raw}

        incident_id = str(uuid.uuid4())
        now = datetime.datetime.now(datetime.timezone.utc)

        report = {
            "incident_id": incident_id,
            "received_at": now.isoformat(),
            "alarm_name": alarm.get("AlarmName", "inconnue"),
            "new_state": alarm.get("NewStateValue", "inconnu"),
            "reason": alarm.get("NewStateReason", ""),
            "description": alarm.get("AlarmDescription", ""),
            "region": alarm.get("Region", ""),
            "state_change_time": alarm.get("StateChangeTime", ""),
            "raw_alarm": alarm,
        }

        key = f"incidents/{now:%Y-%m-%d}/{incident_id}.json"
        s3.put_object(
            Bucket=BUCKET,
            Key=key,
            Body=json.dumps(report, indent=2).encode("utf-8"),
            ContentType="application/json",
        )

        table.put_item(
            Item={
                "id": incident_id,
                "received_at": report["received_at"],
                "alarm_name": report["alarm_name"],
                "new_state": report["new_state"],
                "reason": report["reason"],
                "report_s3_key": key,
            }
        )
        saved.append(incident_id)
        print(f"Incident {incident_id} enregistré (s3://{BUCKET}/{key})")

    return {"saved": saved}
