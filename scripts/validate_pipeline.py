import os
import time
import json
from datetime import datetime, timezone
from azure.identity import DefaultAzureCredential
from azure.mgmt.datafactory import DataFactoryManagementClient
from azure.storage.blob import BlobServiceClient

SUBSCRIPTION_ID  = os.environ.get("AZURE_SUBSCRIPTION_ID", "")
RESOURCE_GROUP   = "rg-superstore-pipeline"
ADF_NAME         = "adf-superstore-pipeline"
PIPELINE_NAME    = "pl_superstore_ingestion"
STORAGE_ACCOUNT  = "stsupertore001"
RAW_CONTAINER    = "superstore-raw"
PROCESSED_CONTAINER = "superstore-processed"
SOURCE_BLOB      = "Sample-Superstore.csv"


def get_clients():
    credential = DefaultAzureCredential()
    adf_client = DataFactoryManagementClient(credential, SUBSCRIPTION_ID)
    blob_client = BlobServiceClient(
        account_url=f"https://{STORAGE_ACCOUNT}.blob.core.windows.net",
        credential=credential,
    )
    return adf_client, blob_client


def validate_source_file(blob_client: BlobServiceClient) -> dict:
    print("\n[1/3] Validating source file in Blob Storage...")
    container = blob_client.get_container_client(RAW_CONTAINER)
    blob = container.get_blob_client(SOURCE_BLOB)
    props = blob.get_blob_properties()

    result = {
        "exists": True,
        "name": props.name,
        "size_bytes": props.size,
        "last_modified": props.last_modified.isoformat(),
    }
    print(f"  ✔ File found: {result['name']}")
    print(f"  ✔ Size      : {result['size_bytes']:,} bytes")
    print(f"  ✔ Modified  : {result['last_modified']}")
    return result


def trigger_pipeline(adf_client: DataFactoryManagementClient) -> str:
    print("\n[2/3] Triggering pipeline...")
    run = adf_client.pipelines.create_run(
        resource_group_name=RESOURCE_GROUP,
        factory_name=ADF_NAME,
        pipeline_name=PIPELINE_NAME,
    )
    print(f"  ✔ Run ID    : {run.run_id}")
    return run.run_id


def monitor_pipeline(adf_client: DataFactoryManagementClient, run_id: str) -> dict:
    print(f"\n[3/3] Monitoring pipeline run: {run_id}")
    terminal_states = {"Succeeded", "Failed", "Cancelled"}
    poll_interval = 10

    while True:
        run = adf_client.pipeline_runs.get(
            resource_group_name=RESOURCE_GROUP,
            factory_name=ADF_NAME,
            run_id=run_id,
        )
        status = run.status
        print(f"  Status: {status}  [{datetime.now(timezone.utc).strftime('%H:%M:%S')} UTC]")

        if status in terminal_states:
            activities = adf_client.activity_runs.query_by_pipeline_run(
                resource_group_name=RESOURCE_GROUP,
                factory_name=ADF_NAME,
                run_id=run_id,
                filter_parameters={"lastUpdatedAfter": "1970-01-01T00:00:00Z",
                                   "lastUpdatedBefore": "9999-12-31T23:59:59Z"},
            )
            return {
                "run_id": run_id,
                "status": status,
                "start": run.run_start.isoformat() if run.run_start else None,
                "end": run.run_end.isoformat() if run.run_end else None,
                "duration_seconds": run.duration_in_ms // 1000 if run.duration_in_ms else None,
                "activities": [
                    {
                        "name": a.activity_name,
                        "type": a.activity_type,
                        "status": a.status,
                        "duration_ms": a.duration_in_ms,
                    }
                    for a in activities.value
                ],
            }

        time.sleep(poll_interval)


def validate_output(blob_client: BlobServiceClient) -> bool:
    print("\nValidating destination output...")
    container = blob_client.get_container_client(PROCESSED_CONTAINER)
    blobs = list(container.list_blobs(name_starts_with="output/"))
    if blobs:
        for b in blobs:
            print(f"  ✔ Output blob: {b.name} ({b.size:,} bytes)")
        return True
    print("  ✘ No output blobs found in superstore-processed/output/")
    return False


def main():
    if not SUBSCRIPTION_ID:
        print("Set AZURE_SUBSCRIPTION_ID environment variable before running.")
        return

    adf_client, blob_client = get_clients()

    source_meta = validate_source_file(blob_client)

    run_id = trigger_pipeline(adf_client)

    result = monitor_pipeline(adf_client, run_id)

    output_ok = validate_output(blob_client)

    report = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "source_validation": source_meta,
        "pipeline_result": result,
        "output_validated": output_ok,
    }

    with open("pipeline_run_report.json", "w") as f:
        json.dump(report, f, indent=2)

    print("\n" + "="*50)
    print(f"Pipeline : {result['status']}")
    print(f"Duration : {result['duration_seconds']}s")
    print(f"Output   : {'✔ Valid' if output_ok else '✘ Missing'}")
    print("Report   : pipeline_run_report.json")
    print("="*50)


if __name__ == "__main__":
    main()
