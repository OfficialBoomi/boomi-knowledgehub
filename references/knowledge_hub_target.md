# Loading a source system through a BDI flow

The end-to-end build from a source system to a searchable knowledge base. Knowledge Hub steps use this skill's scripts. Flow, connection and run steps use the **boomi-bdi** skill; load it and follow its credential, connection and authoring rules for those steps.

## Contents

- Before you start
- The build, in order
- The Knowledge Hub target block
- Source-specific behavior
- Proving the build

## Before you start

- **Two credential sets.** This skill's `.env` keys mint the Knowledge Hub token. boomi-bdi's `BDI_*` keys reach the flow API. Run both `kh-env-check.sh` and boomi-bdi's `bdi-env-check.sh`.
- **A `knowledge_hub` connection in BDI.** The flow writes through a BDI connection of type `knowledge_hub`, which holds a Boomi account id, username and platform token. Find it with boomi-bdi's connection listing. If none exists, the user creates it in the BDI console.
- **Matching environments.** That connection authenticates against the Boomi platform environment its credentials belong to. The knowledge base this skill creates must live in the same environment, set by `KH_MGMT_URL`, `KH_RETRIEVE_URL` and `KH_AUTH_URL`. When they differ, every call in this skill succeeds and flow activation fails with a `401` that names neither setting.
- **A source connection.** Resolve the source system's BDI connection with the user, per boomi-bdi.

## The build, in order

1. **Repository and knowledge base.** Create them with this skill (`kh_entities.md`). Include `kb_schema` with the fields you expect to embed and filter on.
2. **Author the flow body.** A `source_to_target` flow whose target is the Knowledge Hub block below. Use boomi-bdi's `source_to_target_authoring.md` for the rest of the body.
3. **Create and activate the flow** with boomi-bdi. Activation sends the configuration to Knowledge Hub and creates the source in the knowledge base.
4. **Find the source.** `kh-knowledge-base.sh sources <kb-id>` returns it with its `schema_mapping_id`. Read its fields with `kh-source.sh get`.
5. **Set the mapping** (`kh_entities.md` § Schema mapping). Choose embedded fields and metadata fields from the source's real fields, with the user.
6. **Activate the mapping, then enable the source.** A run before the source is enabled fails with `[RVR-KH-200] This source is disabled`.
7. **Run the flow** with boomi-bdi and wait for it to finish.
8. **Check the ingestion jobs.** `kh-job.sh list --source-id <id>`. A successful flow run does not mean the jobs succeeded; read each job's status and record counts.
9. **Publish the knowledge base.** `kh-knowledge-base.sh status <kb-id> --status enabled`.
10. **Prove retrieval.** Run a search whose answer you know is in the source (`retrieval.md`).

Each write in this sequence needs the user's go-ahead, per SKILL.md § Mutations.

## The Knowledge Hub target block

```json
"target": {
  "name": "knowledge_hub",
  "connection_id": "<knowledge_hub connection id>",
  "repository_id": "<repository id>",
  "knowledge_base_id": "<knowledge base id>"
}
```

- The flow also carries a load mode. Its field name and accepted values differ between BDI API hosts. A `422` on create names the field and the accepted values; author it from that response.
- Do not add per-table `additional_target_settings`. A `knowledge_hub` target rejects them with `422`.
- Do not use log-based CDC (`extract_method: "log"`) into a knowledge base.
- An incremental extract paired with a replacing load mode empties the knowledge base over time, because each run presents only new records.
- Knowledge Hub does not support schema drift.

## Source-specific behavior

- **Amazon S3.** The unit of ingestion is the folder. The target loads every file in the bucket path, whatever `file_pattern` selected. Point the flow at a folder that holds only the files you want.
- **SharePoint.** `file_pattern` is a regular expression, not a glob. A glob such as `*.pdf` matches nothing, and the run still reports success.
- **Jira.** Use one report per flow. A multi-report flow creates one Knowledge Hub source per report, each with its own fields and mapping.
- **Salesforce.** An empty `modified_columns` means all columns. Naming a subset drops the others silently.
- **Files staged for ingestion** report the staging location in `bucket`, `key` and `storage_type`, not the original system. A SharePoint file reports `storage_type: "s3"`. The `source` field carries the original location.

The Knowledge Hub documentation lists the supported data sources at `https://help.boomi.com/md/docs/Atomsphere/KnowledgeHub/managing-knowledge-bases/sources/supported-data-sources.md`. A connector outside that list may connect in BDI and fail at ingestion.

## Proving the build

A green flow run and green jobs prove data moved. They do not prove it is searchable. Before reporting success:

- Read the mapping back with `kh-mapping.sh get` and compare it to the mapping you set.
- Run one retrieval for content you know is in the source, and one for content you know is not. Report both results.
- If the user's question set matters, run the check in `retrieval_evaluation.md`.
