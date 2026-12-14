# Changelog

## 0.1.34

- One approval covers a stated number of searches


## 0.1.33

- Confirm an existing `knowledge_hub` connection's account by its `kh_account_id`; bootstrap when it can't be confirmed


## 0.1.32

- Steer knowledge base counts and lookups to the `list` filters
- State that the `--name` list filter is case-sensitive


## 0.1.31

- Knowledge Hub uses one embedding model; drop the embedding-model catalog


## 0.1.30

- Drop the claim that semantic and hybrid always return `top_k` chunks


## 0.1.29

- S3 re-processes only files whose text changed
- Document knowledge base refresh and job counts


## 0.1.28

- Map one source field twice to get it in `content` and as metadata


## 0.1.27

- A `content`-only source means no table metadata at activation; check fields before mapping
- Recover a `content`-only source by copying the flow; Confluence needs a console metadata reload
- A `draft` source can't be set to `disabled`


## 0.1.26

- Add `kh-connection.sh bootstrap` to create the Data Integration `knowledge_hub` connection from the workspace `.env`


## 0.1.25

- Give the repository and knowledge base names and id when handing off an Agentstudio task attachment
- Add troubleshooting for finding which knowledge base an agent searched


## 0.1.24

- `knowledge_hub` connection must use the workspace's account.
- Document activation failures.
- Check for absent content with a lexical search.


## 0.1.23

- `kh-env-check.sh` probes `/health` without a token, before minting.


## 0.1.22

- Require `BOOMI_API_URL`, `KH_MGMT_URL` and `KH_RETRIEVE_URL` in `.env`.
- Mint a JWT per API call.
- Report a 503 from the JWT mint as busy or rate-limited.


## 0.1.21

- `query_order` puts a field in `content`, ignoring order
- Activation adds `kb_schema` fields for all sources
- Jira: description in `fields_description_content`; `key` isn't the issue key
- `records_processed` counts chunks


## 0.1.20

- Updated README disclaimer; moved Feedback & Issues under it


## 0.1.19

- Supported data sources: check the documented list before building a flow


## 0.1.18

- Troubleshooting: retry a temporary `503` once


## 0.1.17

- Embedding model: omit `embedding_model` unless the user asks


## 0.1.16

- Filters: any returned metadata key works; list values match any value; operators fail.
- `match_order` fields need a unique value per document; `append` replaces edited files.


## 0.1.15

- Dependency: without boomi-bdi in the session, stop at flow work; no flow bodies authored from other sources


## 0.1.14

- File-source activation creates KB fields; state `ensure_target_fields` typing; drop `title` exception


## 0.1.13

- State that `chunk_size` is a hard maximum that splits longer paragraphs
- Lexical search matches only chunk text; file attributes are reached with a filter


## 0.1.12

- State the 1-100 `top_k` range; `kh-retrieve.sh` enforces it
- Warn that a `default_top_k` below 1 breaks searches; add a troubleshooting entry


## 0.1.11

- Give `chunk_size` units and valid `strategy` values
- Require exact, case-sensitive filter values
- Warn that S3 `.md` files lose Markdown characters; use `.txt`


## 0.1.10

- Set `file_type: "other"` on S3 sources so chunks keep file metadata


## 0.1.9

- Cover edited, deleted, and retired S3 files
- Match runs to jobs by `external_run_id`


## 0.1.8

- Link the published API reference
- Add `kh-usage.sh` and `kh-knowledge-base.sh edit --dry-run`
- Name the missing privilege on a 403
- Drop chunk-identity and field-typing claims


## 0.1.7

- Remove direct ingestion: `kh-job.sh create`, `kh-source.sh create`, `kh-catalog.sh staging-providers` and `data-providers`
- Narrow the staged-file location note to SharePoint files


## 0.1.6

- Correct the build order: publish the knowledge base before the first flow run or ingestion job


## 0.1.5

- Correct hybrid fusion: weighted sum by default, read from settings_used, overridable per request
- Note that lexical can return fewer than top_k and an unindexed knowledge base refuses search


## 0.1.4

- Note that no status change returns an entity to draft or sets archived


## 0.1.3

- Add the load mode to the Knowledge Hub target block
- Correct per-table target settings and source-enable guidance


## 0.1.2

- Document repository status, storage type and lifecycle
- Note that names are not unique and that deletes are soft and do not cascade


## 0.1.1

- Remove delete subcommands; deletes are console tasks
- Correct entity, mapping and publishing behavior in the references
- Harden script input validation, JSON escaping and connection errors
- Add boomi-knowledgehub skill: repository, knowledge base, source, mapping, job and retrieval scripts
- Add references for entities, BDI-fed builds, retrieval, retrieval evaluation and troubleshooting

