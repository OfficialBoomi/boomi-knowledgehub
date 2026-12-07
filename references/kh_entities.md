# Knowledge Hub entities

Body grammar for every `--body <file.json>` write, and the order the platform enforces when bringing a knowledge base into service.

## Contents

- Reading the current shape
- Repository
- Knowledge base
- Source
- Schema mapping
- Ingestion job
- Bringing a knowledge base into service

## Reading the current shape

Each service serves its own OpenAPI document. `kh-catalog.sh openapi` returns the Management document; `--api retrieve` returns the Retrieval one. When a field, enum value or status name below doesn't match what the platform accepts, the served document is the authority. Grep it for the schema name (for example `KnowledgeBaseCreate`, `SourceUpdate`, `SchemaMappingUpdate`).

Status values differ per entity:

| Entity | Values |
|---|---|
| Repository | `enabled`; deleted ones appear as `archived` only under `list --status archived` (`get` returns 404) |
| Knowledge base | `draft`, `enabled`, `disabled`; deleted ones appear as `archived` only under `list --status archived` (`get` returns 404) |
| Source | `draft`, `active`, `disabled`; `list` also shows deleted sources as `archived` (ignore them) |
| Schema mapping | `active`, `disabled` |

No status change returns an entity to `draft` or sets `archived`; only a delete produces `archived`. A `draft` source can't be set to `disabled` (`409 invalid_transition`).

A `422` names the offending field. A rejected create leaves nothing behind.

## Repository

The container a knowledge base lives in. A knowledge base belongs to exactly one repository and cannot be moved.

```json
{
  "name": "Customer Support",
  "description": "Tickets, macros and runbooks.",
  "repository_type": "managed"
}
```

All three fields are required. Response: `{"repository_id": "…"}`. A new repository is `enabled`.

- `repository_type`: always `managed` (Boomi-hosted storage). `owned` (customer-provided vector store) is not available. Its `422 "vector_store is required for owned repository type"` does not mean "add a `vector_store`"; send `managed` instead.
- `edit` takes `name` and `description`.
- Repositories have no disable action.
- Deleting a repository does not delete its knowledge bases. They stay listed, and a `get` on their `repository_id` returns 404.

## Knowledge base

```json
{
  "name": "Support KB",
  "description": "Chunked support content for retrieval.",
  "repository_id": "<repository-id>",
  "retrieval_mode": "hybrid",
  "kb_schema": {
    "fields": [
      {"name": "title", "type": "string"},
      {"name": "body", "type": "string"},
      {"name": "category", "type": "string"}
    ]
  }
}
```

`description` is required. Response: `{"knowledge_base_id": "…"}`.

**Declare the fields you expect to embed and filter on in `kb_schema` at creation.** A mapping that names a field the knowledge base lacks is refused unless it is sent with `ensure_target_fields: true`. Declare only fields the source will not supply, then read `kb_schema` after activation (§ Source) and add the rest.

Knowledge base field types are `string`, `integer`, `float`, `boolean` and `datetime`. A source field may also be `array` or `object`; those have no same-typed knowledge base field.

`retrieval_mode` is `semantic`, `lexical` or `hybrid`. Omit `embedding_model` unless the user asks for a specific model. `create` accepts every id in `kh-catalog.sh embedding-models`, but ingestion fails for `amazon.titan-embed-text-v2` and `openai.text-embedding-3-large`, and the model cannot be changed afterward: `edit` ignores it.

### Editing `kb_schema`

`edit` replaces `kb_schema` wholesale: omitted fields are removed. **Send the schema as `get` returned it, field `id`s included.** The ids let the platform cascade a removal: the field is dropped from every mapping that used it, and each affected active source and its mapping are disabled. The response's `cascade.disabled_source_names` lists them; `edit --dry-run` returns the same cascade without applying it. Without ids, the field is removed but mappings keep entries for it and stay active.

After a cascade, re-enable each source with `kh-source.sh status --status active`.

## Source

You do not create sources: activating a BDI flow with a Knowledge Hub target creates the source in the knowledge base, in `draft`, with a default mapping. Find it with `kh-knowledge-base.sh sources <kb-id>`.

Activation also adds every target field of that default mapping to `kb_schema` (for a file source, `text` included). Read the knowledge base after activation before editing its schema or the mapping.

`file_type` is `pdf`, `json`, `csv`, `txt`, `docx`, `xlsx`, `html`, `md` or `xml`, or null. It is not the BDI file filter's `file_type`, which has its own values.

`edit` changes a source's name and descriptive fields; `source_schema` is fixed (SKILL.md § Platform behavior).

## Schema mapping

The binding between one source and one knowledge base. It decides what gets embedded, what becomes filterable metadata, and the match key.

```json
{
  "mappings": [
    {"target_field": "title", "source_field": "title", "query_order": 1},
    {"target_field": "body", "source_field": "body", "query_order": 2},
    {"target_field": "category", "source_field": "category"}
  ],
  "chunking_config": {"strategy": "fixed", "chunk_size": 4000, "overlap_percent": 20},
  "ensure_target_fields": true
}
```

- `target_field` is the knowledge base field. Each entry takes exactly one of `source_field` or `expression`.
- `query_order` (integer from 1, or null) puts the field in the embedded text, which search returns as `content`; the number does not set the order. A field with `query_order` is returned only inside `content`, unless another entry maps the same source field without `query_order` or `match_order`: metadata then carries both target fields. Map a source field twice this way to get it both in the embedded text and as a plain metadata value. A mapped field with null `query_order` is returned as metadata and is not matched by lexical search. On a file source, search matches and returns the file's chunked text, whatever the `query_order` on file attributes such as `file_name` or `title`.
- `match_order` (integer from 1, or null) makes the field part of the upsert match key. Choose fields whose value is unique per document. On a file source, files that share a key value overwrite each other, and the job still reports `success`.
- `ensure_target_fields: true` creates any knowledge base field the mapping names that the knowledge base lacks, typed from the entry's `target_field_type`, or `string` when that is null, whatever the source field's type. It works only while the knowledge base is `draft` or `disabled`.
- `chunking_config.overlap_percent` must be 10–30.
- `chunking_config.chunk_size` is in characters and is a hard maximum: `fixed` keeps whole paragraphs together when they fit and splits a longer paragraph at word boundaries. `strategy` is `fixed` or `structural`. Any other strategy is stored without error, and the next ingestion job fails with `Unknown chunking strategy`.

A mapping has its own status. A new mapping starts `disabled`. An active mapping refuses `set` with `409 mapping_not_editable`: run `kh-mapping.sh status --status disabled`, `set`, then `kh-mapping.sh status --status active`.

Enabling a source (`kh-source.sh status --status active`) activates its mapping, and disabling the source disables it. Enabling needs at least one mapped field with `query_order`.

## Ingestion job

A BDI flow run creates the jobs; read them with `kh-job.sh list --source-id <id>`. `cancel` acknowledges; confirm with `get`.

## Bringing a knowledge base into service

Run these in order. A step skipped on the platform's side returns `422 invalid_state` with a message naming what is missing.

1. The knowledge base exists, with `kb_schema` fields for what you will embed and filter on.
2. The source exists (created by flow activation).
3. The source's mapping is set, names real knowledge base fields, and has at least one `query_order`.
4. The source is enabled (`--status active`), which also activates its mapping.
5. Publish: `kh-knowledge-base.sh status <kb-id> --status enabled`.
6. Ingest: run the flow.

Publishing does not check for ingested data. Searching a published knowledge base with nothing ingested returns `409 knowledge_base_not_indexed`.
