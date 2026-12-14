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
- **A `knowledge_hub` connection in BDI.** The flow writes through a BDI connection of type `knowledge_hub`, which holds a Boomi account id, username and platform token. Find it with boomi-bdi's connection listing. If none exists, create it with `kh-connection.sh bootstrap <name>`, which fills in the account id, username and token from this workspace's `.env`.
- **Same Boomi account.** The `knowledge_hub` connection's credentials must be for this workspace's Boomi account (`BOOMI_ACCOUNT_ID`). Activation looks up the target knowledge base with the connection's credentials, and a knowledge base in another account fails as `not found`, exactly like an id that doesn't exist. For a connection you did not bootstrap, show the user its `kh_account_id` from boomi-bdi's connection `get` and ask them to confirm it is this workspace's Boomi account. If they can't, recommend `kh-connection.sh bootstrap <name>` instead. The BDI account that hosts the flow can be tied to any Boomi account.
- **A supported source system.** Confirm the source system is on the documented supported data sources list (`https://help.boomi.com/md/docs/Atomsphere/KnowledgeHub/managing-knowledge-bases/sources/supported-data-sources.md`), then resolve its BDI connection with the user, per boomi-bdi.

## The build, in order

1. **Repository and knowledge base.** Create them with this skill (`kh_entities.md`). Include `kb_schema` with only the fields you expect to embed and filter on that the source will not supply, and add the rest after activation (step 3).
2. **Author the flow body.** A `source_to_target` flow whose target is the Knowledge Hub block below. Use boomi-bdi's `source_to_target_authoring.md` for the rest of the body.
3. **Create and activate the flow** with boomi-bdi. Activation sends the configuration to Knowledge Hub and creates the source in the knowledge base, with a default mapping. It also creates that mapping's fields (`kh_entities.md` § Source). The source's fields come from the table's column metadata on the source connection at activation. Without it, the source has only `content`, and re-activating or editing the flow doesn't rebuild it.
4. **Find the source and check its fields.** `kh-knowledge-base.sh sources <kb-id>` returns it with its `schema_mapping_id` and `source_schema`. If the source has only `content`, stop before mapping or running: see § Source-specific behavior for S3 and Confluence, and `troubleshooting.md` § A source has only a `content` field.
5. **Set the mapping** (`kh_entities.md` § Schema mapping). Choose embedded fields and metadata fields from the source's real fields, with the user.
6. **Enable the source.** `kh-source.sh status <source-id> --status active`.
7. **Publish the knowledge base.** `kh-knowledge-base.sh status <kb-id> --status enabled`.
8. **Run the flow** with boomi-bdi and wait for it to finish.
9. **Check the ingestion jobs.** `kh-job.sh list --source-id <id>`. A successful flow run does not mean the jobs succeeded; read each job's status and record counts. A run's jobs are those whose `external_run_id` equals the BDI run id. `records_processed` counts chunks, not records; `records_received` counts files received, and a structured extract arrives as one file. On S3, unchanged files are received but not processed, so a `success` job can show `percent_complete` below 100.
10. **Prove retrieval.** Run a search whose answer you know is in the source (`retrieval.md`).

Each write in this sequence needs the user's go-ahead, per SKILL.md § Mutations.

## The Knowledge Hub target block

```json
"target": {
  "name": "knowledge_hub",
  "connection_id": "<knowledge_hub connection id>",
  "repository_id": "<repository id>",
  "knowledge_base_id": "<knowledge base id>",
  "loading_method": "merge"
}
```

- Leave out `merge_method`; Knowledge Hub flows carry none.
- Leave each table's `additional_target_settings.target_loading` null. A value that contradicts `loading_method` is stored without error.
- Do not use log-based CDC (`extract_method: "log"`) into a knowledge base.
- Knowledge Hub does not support schema drift.

## Source-specific behavior

- **Amazon S3.** The unit of ingestion is the folder. The target loads every file in the bucket path, whatever `file_pattern` selected. Point the flow at a folder that holds only the files you want.
  - Set `source.additional_settings.file_type` to `"other"` in the flow body (a BDI flow value, not the Knowledge Hub `file_type`). Without it, the Knowledge Hub source gets a single `content` field: chunks carry no file metadata (`source`, `key`, `file_name`) and the mapping has no match key.
  - A `.md` file is rendered as Markdown before chunking. Headings, emphasis markers, backticks, table pipes and link URLs are dropped, and paired `*` or `_` vanish from strings such as `MEA*WT*N` (stored as `MEAWTN`) and `__init__`. Lexical search then matches only the rendered text. When exact characters matter, ask the user to store the file as `.txt`, which is kept verbatim.
  - Under any load mode, an edited file's chunks are replaced on the next run, and deleting a file from the folder does not remove its chunks. To retire a file, ask the user to replace it in the bucket with a near-empty file of the same name, then run the flow; its content becomes one chunk of that text, which stays searchable.
  - A run re-processes only files whose extracted text has changed. A file re-uploaded with the same text is received but not processed, even with a new timestamp or an added trailing newline. A chunking change therefore reaches only files whose text changes afterwards, and until then the knowledge base holds chunks made under both configurations.
- **Confluence.** Before activating, have the user open the flow in the BDI console, select the space on each table, and reload its metadata. boomi-bdi's metadata pull can't set the space, and a run on a flow without metadata ends `succeeded` with "tables metadata is missing" and reads nothing. A table in boomi-bdi's table listing can still have no columns, so check the source's fields after activation (step 4).
- **SharePoint.** `file_pattern` is a regular expression, not a glob. A glob such as `*.pdf` matches nothing, and the run still reports success.
- **Jira.** Use one report per flow. A multi-report flow creates one Knowledge Hub source per report, each with its own fields and mapping. The Issue report's description text is in `fields_description_content`, as Atlassian Document Format JSON, and is embedded and indexed as that JSON; `fields_description` is empty. Its `key` field holds a staging file path, not the issue key: identify issues by `id`.
- **Salesforce.** An empty `modified_columns` means all columns. Naming a subset drops the others silently.
- **SharePoint file metadata.** A SharePoint file reports a staging location in `bucket`, `key` and `storage_type` (`"s3"`), not SharePoint. The `source` field carries the original location.

## Proving the build

A green flow run and green jobs prove data moved. They do not prove it is searchable. Before reporting success:

- Read the mapping back with `kh-mapping.sh get` and compare it to the mapping you set.
- Run one retrieval for content you know is in the source, and one for content you know is not. Run the second with `--mode lexical`: semantic and hybrid return chunks for any query. Report both results.
- If the user's question set matters, run the check in `retrieval_evaluation.md`.
