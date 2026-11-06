# boomi-knowledgehub

A Boomi Companion skill for Boomi Knowledge Hub — the retrieval store that serves enterprise content to AI agents.

> **Important:** Boomi Companion is a publicly available developer offering, not an officially supported Boomi product. It is provided as-is and is not covered by Boomi support agreements or SLAs. Boomi curates and maintains this tool on a best-effort basis — treat it as a self-service resource. Boomi reserves the right to modify or discontinue it at any time without notice.

This project is licensed under the [BSD-2-Clause License](LICENSE). If you fork or modify this code, you should not use the name "Boomi" for your version.

## Dependency

Loading a source system into a knowledge base runs through a Boomi Data Integration flow. That flow work uses the [boomi-bdi](https://github.com/OfficialBoomi/boomi-bdi) skill (shipped in the bc-bdi plugin) and its own `.env` keys. Without it, everything on the Knowledge Hub side still works, including retrieval over knowledge bases built in the console.

## Feedback & Issues

Found a bug or have a feature idea? Email developer-offerings@boomi.com with a clear description, steps to reproduce, and any relevant error messages.

## Setup

The skill reads credentials from the workspace `.env`. The Boomi platform keys are the same ones boomi-integration uses.

| Key | Notes |
|---|---|
| `BOOMI_USERNAME` | Boomi platform username |
| `BOOMI_ACCOUNT_ID` | Boomi account id |
| `BOOMI_API_TOKEN` | Boomi platform: **Settings → My User Settings → Platform API Tokens**. Needs the API Access privilege |
| `KH_MGMT_URL`, `KH_RETRIEVE_URL`, `KH_AUTH_URL` | Optional. Management, Retrieval and auth hosts (with `https://`). Default to the production Knowledge Hub hosts and `https://platform.boomi.com`. Set all three together to use another environment |
| `KH_JWT` | Optional. A Knowledge Hub token used as-is instead of minting one; never refreshed |
| `KH_TIMEOUT` | Optional. Per-call timeout in seconds (default 60) |

Run `kh-env-check.sh` from the workspace to verify. Building a knowledge base from a source system also needs boomi-bdi's `BDI_*` keys, and a `knowledge_hub` connection in Data Integration whose credentials belong to the same Boomi platform environment as these hosts.

The scripts need `bash` and `curl`.

## Knowledge Hub documentation

- [Knowledge Hub overview](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/knowledge-hub-overview)
- [Getting started](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/getting-started-with-kh) — access, tokens, Data Integration setup
- [Supported data sources](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/managing-knowledge-bases/sources/supported-data-sources)
- [Retrieval modes](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/retrieve/retrieval-modes)

Every page is also served as markdown, indexed at [llms.txt](https://help.boomi.com/md/docs/Atomsphere/KnowledgeHub/llms.txt).
