# Troubleshooting

Find the symptom, then follow its steps. Read state with the scripts before proposing a fix, and get the user's go-ahead before any write.

## Contents

- `403 kb_inactive` on a search
- `400 search_operation_failed` on a search
- `422 unknown_target_field` when setting a mapping
- `409 mapping_not_editable`
- A source is `disabled` after a knowledge base edit
- A mapping names a field the knowledge base no longer has
- A source won't enable: `422 invalid_state`
- `409 invalid_transition` or `422 invalid_state`
- A list filter returned everything
- `404` when reading a mapping
- `404 not_found` reading a knowledge base
- No sources after the flow was deployed
- A source has only a `content` field
- A run succeeded with "tables metadata is missing"
- Flow activation fails
- A flow run succeeded but the knowledge base is empty or wrong
- Ingestion failed
- An Agentstudio agent answers without knowledge base content
- `503` from either API
- `ERROR: no HTTP response from <host>`

## `403 kb_inactive` on a search

The knowledge base is not published. Walk `kh_entities.md` § Bringing a knowledge base into service and find the first step that doesn't hold: `kh-knowledge-base.sh get`, `kh-knowledge-base.sh sources`, `kh-mapping.sh get`.

## `400 search_operation_failed` on a search

If the request omits `top_k`, check the knowledge base's `default_top_k` with `kh-knowledge-base.sh get`. A value below 1 fails every such search; set it to 1 to 100 with `edit`.

If the request has `filters`, an operator value such as `{"$in": [...]}` fails the search. Use a list value instead.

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

The source and knowledge base aren't bound by a mapping (check the pair with `kh-knowledge-base.sh sources <kb-id>`), or the knowledge base is gone.

## `404 not_found` reading a knowledge base

A knowledge base in another Boomi account reads as `404 not_found`, the same as an id that doesn't exist. If the id came from a console, ask the user to confirm it's the console of the account this workspace uses.

## No sources after the flow was deployed

Activation creates the source. Check boomi-bdi for the flow's activation result and errors. Then confirm the flow's target `knowledge_base_id` is the knowledge base you're listing.

## A source has only a `content` field

The flow was activated before its source connection had column metadata for the table (for an S3 file source, see `knowledge_hub_target.md` § Source-specific behavior). Once the metadata exists, runs fail at Knowledge Hub with "none of the configured source fields ['content'] were found". The source can't be fixed in place: editing or re-activating the flow leaves it unchanged, and only a new flow creates a new source.

To recover, with the user's go-ahead for each step:

1. Get the table metadata onto the connection (`knowledge_hub_target.md` § Source-specific behavior).
2. Copy the flow with boomi-bdi, activate the copy, and disable the old flow. The copy creates a new source.
3. Check the new source's fields, then map and enable it (`knowledge_hub_target.md` steps 4–6).
4. Disable the old source if it was enabled. A `draft` source can't be disabled; ask the user to delete it in the console.

## A run succeeded with "tables metadata is missing"

If no other run of the flow is in progress, the source connection has no column metadata for the table. The run read nothing and created no Knowledge Hub jobs, and running again gives the same result. Get the metadata onto the connection (`knowledge_hub_target.md` § Source-specific behavior), then check the source for a `content`-only schema.

## Flow activation fails

The top-level error is the generic `[RVR-ACTIVATE-500]`. Read the activation result's validation checks; the first `failure` carries the cause in `details`.

- `validate_target_connection`, "Failed to connect to Knowledge Hub: 403 …": the `knowledge_hub` connection's platform token was rejected. The user replaces it in the BDI console, or, once `kh-env-check.sh` passes, you bootstrap a new connection from the current `.env` and point the flow's target at it. This skill's own calls still succeed.
- `validate_knowledge_base`, "Knowledge Base '<id>' not found": no knowledge base with that id exists in the Boomi account the connection's credentials are for. Either the target's `knowledge_base_id` is wrong, or the connection holds another account's credentials. The two read the same. To rule out the connection, check its `kh_account_id` with the user or bootstrap a new one, per `knowledge_hub_target.md` § Before you start.

## A flow run succeeded but the knowledge base is empty or wrong

A successful run does not prove a correct ingestion.

1. `kh-job.sh list --source-id <id>` — read each job's status, record counts and error.
2. A job error that lists available fields means the mapping names fields the source didn't deliver. If the source has only `content`, the listed fields are file attributes (`_unit_key`, `bucket`, …), not the records' fields: see § A source has only a `content` field. Otherwise, map from the listed fields.
3. Run a retrieval and read the chunks. Content from unexpected files on S3 means the folder held more than the intended files.

## Ingestion failed

Common causes, from the Knowledge Hub documentation:

- **Expired credentials.** Update the source's BDI connection, then redeploy the flow.
- **Schema mismatch.** Fix the mapping, then redeploy.
- **Knowledge base disabled during the run.** Enable it, then run again.
- **Chunk size exceeded.** Reduce the chunk size, or exclude oversized records in the source query.

## An Agentstudio agent answers without knowledge base content

This skill cannot see which knowledge base is attached to an agent's task, or what the agent searched.

1. Ask the user to send the question in the agent's Test Agent window and open Show Trace. A retrieval step names the knowledge base searched (`assetName`, `assetId`). No retrieval step means the agent did not search; the user checks which knowledge base is attached to the task.
2. A deployed agent has no trace. Read each candidate knowledge base's retrieval-call total (`retrieval_calls`) with `kh-usage.sh get --knowledge-base-id`, have the user ask one question whose answer is in only one candidate, and read the totals again 10 minutes later. If the boomi-agentstudio skill is installed, it can send the question to the deployed agent instead of the user. Each search adds one call to the knowledge base it searched. Counts take 5 to 10 minutes to appear, so an unchanged total before then proves nothing.

## `503` from either API

Knowledge Hub is under heavy load; the `503` is temporary. Wait a few seconds and retry once. After a `503` on a write, read the entity before retrying, in case the write was applied. If the retry also returns `503`, stop and tell the user. Do not retry in a loop.

## `ERROR: no HTTP response from <host>`

The request never reached Knowledge Hub: nothing changed and credentials were not checked. The message gives the cause. Ask the user to fix it (for a VPN or SSL-inspection cause, check that the client is connected and logged in), then re-run `kh-env-check.sh` once. Do not retry in a loop.
