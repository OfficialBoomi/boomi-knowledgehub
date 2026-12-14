---
name: boomi-knowledgehub
description: "Operates Boomi Knowledge Hub — the retrieval store behind RAG for AI agents: repositories hold knowledge bases, knowledge bases hold chunked and embedded content from sources, and a retrieval API serves semantic, lexical or hybrid search over them. Use for Knowledge Hub repositories, knowledge bases, sources, schema mappings, ingestion jobs, publishing a knowledge base, retrieval queries, loading a system (S3, Jira, Salesforce, SharePoint, etc.) into a knowledge base, and judging whether a knowledge base retrieves well. Also catches 'vector store', 'RAG store', 'KB' and 'ingest documents for an agent'. Not for ELT into a data warehouse or lake where no knowledge base is involved (use boomi-bdi); not for application integration processes (use boomi-integration); not for master-data golden records (use boomi-datahub)."
---

# boomi-knowledgehub

## Scope

Knowledge Hub is the retrieval store behind retrieval-augmented generation. Content is ingested into a knowledge base, chunked and embedded, and served back by search to AI agents (for example, Agentstudio agents).

The entity chain is **Repository → Knowledge Base → Source → Schema Mapping → Ingestion Job → Retrieve**. Each entity needs the one before it.

This skill loads content through a Boomi Data Integration (BDI) flow with a Knowledge Hub target. Activating the flow creates the source, and each run creates the ingestion jobs.

## Dependency: boomi-bdi

Loading a source system into a knowledge base runs through a BDI flow. This skill does not ship BDI tooling. Building, activating, and running that flow uses the **boomi-bdi** skill and its `.env` keys. Without boomi-bdi, this skill still covers everything on the Knowledge Hub side, including retrieval over knowledge bases built in the console.

If boomi-bdi is not among this session's skills, say the flow work needs it and stop there. Do not author flow bodies or call the BDI API from any other source, including boomi-bdi files found on disk.

## Capabilities

In:

- Repositories and knowledge bases: list, read, create, edit, change status.
- Sources and schema mappings: list, read, edit, change status. A BDI flow creates the source.
- Publishing a knowledge base, and taking it out of service.
- Ingestion jobs: inspect the jobs a flow run created, and cancel one.
- Retrieval search with mode, Top-K and metadata-filter control.
- Consumption usage by scope and date range.
- Each service's served OpenAPI document.
- The end-to-end build of a source system into a searchable knowledge base, with boomi-bdi doing the flow work (`references/knowledge_hub_target.md`).
- Judging retrieval quality against a question set (`references/retrieval_evaluation.md`).

Out:

- The Scripts inventory below is the exhaustive Knowledge Hub surface. If no script covers it, it's out of scope. Do not call the API directly (curl); if a task seems to require it, flag that to the user as unexpected rather than working around the scripts.
- Deleting repositories, knowledge bases, sources or mappings. These are console tasks. To take a knowledge base out of service, set its status to `disabled`.
- Flow, connection and run operations in BDI. Those belong to boomi-bdi. The exception is creating the `knowledge_hub` connection (`kh-connection.sh bootstrap`).
- Ingesting without a BDI flow. Knowledge Hub cannot read a customer's S3 bucket on its own; load it through a BDI flow from the customer's S3 connection.
- Attaching a knowledge base to an Agentstudio agent, roles, and token generation. These are console tasks. When handing off a task attachment, give the user the repository name and the knowledge base's exact name and id.

When the user asks an open-ended "what can you do?", orient them from Scope and Capabilities, grouped by the goal they are pursuing. Don't recite the scripts inventory.

## Terminology

Knowledge Hub and BDI share words that mean different things.

- **Source** is a Knowledge Hub entity: a named schema bound to a knowledge base. It is not a BDI flow's source connector, though activating a flow creates one.
- **Target** is a BDI concept. A flow's target is `knowledge_hub`. Knowledge Hub itself has no targets.
- **Job** is a Knowledge Hub ingestion job. A BDI **run** is a different thing. One run produces Knowledge Hub jobs, and each reports its own status.
- **Mapping** is a Knowledge Hub schema mapping (`target_field`, `query_order`, `match_order`). It is not BDI's `modified_columns`.
- **Publish** is not an API verb. Publishing a knowledge base is setting its status to `enabled`.
- **Rivery** is BDI's former name. It survives in `api.rivery.io` and in `river` field names.

## Disambiguation

- **boomi-bdi** is ELT into a data warehouse or lake. The test is whether a knowledge base is the destination. If the destination is Snowflake and no knowledge base appears, it is boomi-bdi. When a knowledge base is the destination, this skill leads and hands flow work to boomi-bdi.
- **boomi-integration** connects applications to run a business process. A process that calls an agent which uses a knowledge base is integration work; the knowledge base itself is here.

When it's ambiguous, ask the user.

## Credentials

Three layers. Only the first lives in this workspace.

1. **The Boomi platform API token**, in the workspace `.env`. Scripts source it directly and never accept it as a CLI argument. By default you will be blocked from reading `.env`.
2. **The Knowledge Hub token**, a JWT the scripts mint from the platform token for every API call. You never handle it.
3. **Connector credentials** for the source systems. They live in BDI connections and never enter this skill.

`.env` keys: `BOOMI_USERNAME`, `BOOMI_ACCOUNT_ID`, `BOOMI_API_TOKEN` and `BOOMI_API_URL` (shared with boomi-integration), plus `KH_MGMT_URL` and `KH_RETRIEVE_URL` (the Knowledge Hub Management and Retrieval hosts). All are required.

The BDI flow that feeds a knowledge base authenticates to Knowledge Hub through its own `knowledge_hub` connection, which holds a Boomi account id, username and platform token. Its credentials must be for this workspace's Boomi account (`BOOMI_ACCOUNT_ID`), where this skill creates the knowledge base, or activation can't find the knowledge base. `kh-connection.sh bootstrap <name>` creates one from this workspace's `BOOMI_*` keys, so it always meets that rule.

## First-run setup

The first time a workspace is used — `kh-env-check.sh` reports no `.env` or rejected credentials, or the user says they just installed the skill or asks how to start — walk them through setup before their task. `references/getting_started.md` has the sequenced flow.

## Mutations: confirm before writing

Reads run freely. Every write below needs the user's explicit go-ahead first: show the specific change, say what undoing it would take, and act one change at a time rather than batching several behind one approval.

Two exceptions. The first is the `create` of the asset the user just asked you to build. That call is the task. It does not extend to the writes around it (mappings, status changes, publishing). The second is searches, below.

- **Replaces, no history.** `kh-knowledge-base.sh edit` replaces `kb_schema` wholesale, and `kh-mapping.sh set` replaces the whole mapping. Read the current value first and show it beside the new one — that read is the only rollback these have. Before a `kb_schema` edit, preview it with `--dry-run` and show the user the cascade; the dry run applies nothing and needs no approval.
- **Reversible, but production-affecting.** Every `status` change. Disabling a knowledge base stops retrieval for every agent that uses it.
- **Executes and bills.** `kh-retrieve.sh search` (embeds the query). Searches are the second exception, to one change per approval: tell the user how many you plan to run, and one approval covers that many; ask again before exceeding it.
- **Stops work in progress.** `kh-job.sh cancel` stops a running ingestion. Show the job first.

After an approved write, read the state back and report what you observed, not the HTTP status. Never let an expected rejection stand in for asking.

## Scripts inventory

**Resolve `<skill-path>` at the beginning of each session.** Script invocations below use the placeholder `<skill-path>/scripts/...`; reuse the result for every later call:

- Take the absolute path of this SKILL.md you just read and drop the trailing `/SKILL.md`. That directory is `<skill-path>`.
- Verify by running `bash <skill-path>/scripts/kh-env-check.sh`. If bash reports "No such file," stop and re-locate the skill rather than guessing the path. (It doubles as your `.env` check.)
- Once resolved, treat `<skill-path>` as a fixed value for the session. Every later invocation must re-emit the same path string verbatim.

Run scripts from the project workspace directory (so `.env` and `active-development/` resolve), but always invoke them with the full absolute `<skill-path>/scripts/...` path.

All scripts support `--help`, and running one with no arguments prints its usage. They emit the API's raw response to stdout and errors to stderr, and exit non-zero on any non-2xx. Read the JSON directly rather than transforming it.

**Pipeline discipline.** Pipe script output only to standard text filters (`head`, `tail`, `wc`, `grep`). Do not pipe to `python3 -c`, `jq -r`, `awk`, or other interpreters with inline code — a harness that treats each piped executable as its own trust boundary prompts for approval per pipe.

**Scratch files you create stay in the project tree.** Write request bodies under `active-development/`, not `/tmp/`. Write files with a file-writing tool, not bash heredocs, then invoke the script in a separate shell call.

List subcommands take `--all | --page N | --items N | --max-pages N`. The default is the first 50, with a stderr NOTE when more exist. Never conclude something is absent from a first-page miss.

- `scripts/kh-env-check.sh` — check the host keys in `.env`, probe both services, then check the credential keys, mint a token, and make one authenticated read. Never prints a token. Use when: starting work, or when anything fails in a way that might be credentials.
- `scripts/kh-connection.sh` — `bootstrap <name>`. Creates the BDI `knowledge_hub` connection in the `BDI_*` environment from this workspace's `BOOMI_*` keys and prints its id. It never prints the response body; on failure it prints only the error message fields. Use when: a flow needs a `knowledge_hub` connection and none exists for this account, or an existing one's account can't be confirmed.
- `scripts/kh-repository.sh` — `list | get | create | edit`. Use when: working with repositories, the container a knowledge base lives in.
- `scripts/kh-knowledge-base.sh` — `list | get | sources | create | edit | status`. Use when: anything about a knowledge base itself.
    - Each `list` entry carries the full `kb_schema`, so a `"name"` grep also matches its fields. To count or find knowledge bases, filter with `--status`, `--repository-id` or `--name`.
    - `sources <kb-id>` lists the sources bound to one knowledge base, with their `schema_mapping_id`. `kh-source.sh list` has no knowledge-base filter, so correlating a source to a knowledge base goes through here.
- `scripts/kh-source.sh` — `list | get | edit | status`. Use when: working with the sources bound to a knowledge base.
- `scripts/kh-mapping.sh` — `get | set | status`, each taking `--source S --kb K`. Use when: deciding which source fields become embedded text, filterable metadata, or the match key.
- `scripts/kh-job.sh` — `list | get | cancel`. Use when: checking what a flow run ingested, or stopping an ingestion.
- `scripts/kh-retrieve.sh` — `search`. Use when: querying a knowledge base, or proving a build worked.
- `scripts/kh-usage.sh` — `get`. Use when: the user asks how much has been ingested, stored or searched. Read-only.
- `scripts/kh-catalog.sh` — `openapi`. Use when: you need the current request shape and enum values for an endpoint. `openapi --api mgmt|retrieve` returns the document the host serves; grep it for the schema name you need.

## Platform behavior

- **The account is carried in the token**, not the URL. No path has an account segment.
- **Create responses return ids, not objects.** Read the created entity back with `get`.
- **`--name` on a list matches part of a name, case-sensitively,** and can return several entries. Act on the id of the exact match.
- **Names are not unique.** Creating a repository or knowledge base with a name already in use succeeds and makes a second one, so a retried create leaves a duplicate. Before a create, `list --name` (for a knowledge base, add `--repository-id`) and check for an exact match. If one exists, show it to the user and ask whether to use it or create another.
- **A source's schema is fixed at creation.** An edit that changes `source_schema` returns `ok` and changes nothing. The fields come from the source connection's table metadata when the BDI flow is activated; to replace a source with the wrong fields, copy the flow and activate the copy.
- **Knowledge Hub uses one Boomi-managed embedding model, Cohere Embed v4.** Omit `embedding_model` on create; there is no model choice, and `edit` ignores it.
- **Retrieval mode and Top-K are settings, not data.** Changing them takes effect without re-ingestion. A request can override both.
- **Configuration changes do not update existing chunks.** Re-ingestion is manual, and on S3 a run re-processes only files whose text has changed (`references/knowledge_hub_target.md` § Source-specific behavior).
- **Refreshing a knowledge base means running the flow that feeds it.** Run it with boomi-bdi. That flow's target carries the knowledge base's id as `knowledge_base_id`.

## Building a knowledge base from a source system

The user names a source system (S3, Jira, Salesforce, a SharePoint folder) and wants it searchable. Load `references/knowledge_hub_target.md`. It sequences the Knowledge Hub steps in this skill and the flow steps in boomi-bdi.

Keep the first build bare-bones and prove it with one retrieval before building on it. A successful flow run does not prove the content is searchable.

## References

Load the matching reference for the task at hand:

- `references/getting_started.md` — Use when: setting up a workspace for the first time — `.env` missing or credentials rejected by `kh-env-check.sh`, or a new user getting oriented. Triggers: "set me up", "connect my account", "I just installed this", "where do I start".
- `references/kh_entities.md` — Use when: creating or editing any entity, publishing a knowledge base, or working out why one won't enable. Carries the body grammar per entity and the order the platform enforces. Triggers: "create a knowledge base", "what fields does a source need?", "publish the KB", "why is my source stuck in draft?".
- `references/knowledge_hub_target.md` — Use when: loading a source system into a knowledge base through a BDI flow, end to end. Triggers: "put S3 into a knowledge base", "ingest Jira for RAG", "build a knowledge base from Salesforce", "set up a Knowledge Hub pipeline".
- `references/retrieval.md` — Use when: querying, choosing a retrieval mode, filtering on metadata, or reading a result. Triggers: "search the knowledge base", "which retrieval mode?", "filter by metadata", "my results are bad".
- `references/retrieval_evaluation.md` — Use when: judging whether a knowledge base retrieves well, or comparing a change before and after. Triggers: "is this knowledge base any good?", "why do searches miss?", "compare hybrid and semantic".
- `references/troubleshooting.md` — Use when: something failed and the message is not self-explanatory, or an ingestion reported failures. Triggers: "ingestion failed", "no sources after deploy", "the search returns an error", "a mapping is rejected", "a field is missing", "my agent can't find it in the knowledge base".

For product detail these references don't cover, the Knowledge Hub documentation publishes an LLM-oriented index at `https://help.boomi.com/md/docs/Atomsphere/KnowledgeHub/llms.txt`. Any page under `help.boomi.com/md/docs/...` returns clean markdown. Fetch the specific page rather than loading the index speculatively. That documentation describes the console; the API reference is the Knowledge Hub section of `https://developer.boomi.com/md/docs/APIs/llms.txt`.
