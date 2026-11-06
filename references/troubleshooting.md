# Troubleshooting

Find the symptom, then follow its steps. Read state with the scripts before proposing a fix, and get the user's go-ahead before any write.

## `403 kb_inactive` on a search

The knowledge base is not published. Walk `kh_entities.md` § Bringing a knowledge base into service and find the first step that doesn't hold: `kh-knowledge-base.sh get`, `kh-knowledge-base.sh sources`, `kh-mapping.sh get`, `kh-job.sh list --source-id`.

## `422 unknown_target_field` when setting a mapping

The mapping names fields the knowledge base lacks, and nothing was stored. Add them to `kb_schema`, or send `ensure_target_fields: true` in the mapping body (only while the knowledge base is `draft` or `disabled`).

## `409 mapping_not_editable`

The mapping is active. Run `kh-mapping.sh status --status disabled`, `set`, then `kh-mapping.sh status --status active` (`kh_entities.md` § Schema mapping). A source that was enabled has an active mapping too.

## A source is `disabled` after a knowledge base edit

The edit removed a `kb_schema` field the source's mapping used, which disabled the source and its mapping. Confirm the remaining mapping with `kh-mapping.sh get`, then re-enable the source with `kh-source.sh status --status active`.

## A mapping names a field the knowledge base no longer has

A `kb_schema` edit was sent without field ids, so the mapping kept its entry and stayed active. Run `kh-mapping.sh status --status disabled`, `set` it without that entry, then `kh-mapping.sh status --status active`.

## A source won't enable: `422 invalid_state`

If no mapped field carries `query_order`: `set` the mapping with `query_order` on the fields to embed (if it is active, run `kh-mapping.sh status --status disabled` first), then enable the source with `kh-source.sh status --status active`, which activates the mapping.

## `409 invalid_transition` or `422 invalid_state`

The status change isn't allowed from the current state, or a precondition doesn't hold. Read the entity's current status with `get` and check the order in `kh_entities.md`. Don't retry other values to see which one sticks; ask the user.

## A list filter returned everything

Knowledge Hub ignores an unknown query parameter and returns the full list with HTTP 200. The scripts only send the filters their `--help` lists. A filter that seems ignored is a filter the endpoint doesn't support.

## `404` when reading a mapping

The mapping was never set (a directly created source has none until `kh-mapping.sh set`), or its knowledge base is gone.

## No sources after the flow was deployed

Activation creates the source. Check boomi-bdi for the flow's activation result and errors. Then confirm the flow's target `knowledge_base_id` is the knowledge base you're listing.

## Flow activation fails with `401`

The flow's `knowledge_hub` connection and this workspace point at different Boomi platform environments. See `knowledge_hub_target.md` § Before you start.

## A flow run succeeded but the knowledge base is empty or wrong

A successful run does not prove a correct ingestion.

1. `kh-job.sh list --source-id <id>` — read each job's status, record counts and error.
2. A job error that lists available fields means the mapping names fields the source didn't deliver. Map from the listed fields instead.
3. Run a retrieval and read the chunks. Content from unexpected files on S3 means the folder held more than the intended files.

## Ingestion failed

Common causes, from the Knowledge Hub documentation:

- **Expired credentials.** Update the source's BDI connection, then redeploy the flow.
- **Schema mismatch.** Fix the mapping, then redeploy.
- **Knowledge base disabled during the run.** Enable it, then run again.
- **Chunk size exceeded.** Reduce the chunk size, or exclude oversized records in the source query.

## A `401` partway through a long session

The Knowledge Hub token expired. The scripts mint a new one and retry once. A `KH_JWT` set in `.env` is never refreshed and expires 5 minutes after minting; ask the user to remove it.

## `ERROR: no HTTP response from <host>`

The request never reached Knowledge Hub: nothing changed and credentials were not checked. The message gives the cause. Ask the user to fix it (for a VPN or SSL-inspection cause, check that the client is connected and logged in), then re-run `kh-env-check.sh` once. Do not retry in a loop.
