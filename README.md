# boomi-knowledgehub

A Boomi Companion skill for Boomi Knowledge Hub — the retrieval store that serves enterprise content to AI agents.

> **Important:** Boomi Companion is an open source offering, provided as-is and outside the scope of Boomi Support agreements and SLAs. Boomi maintains it on a best-effort basis, and Boomi may update or discontinue it at any time.

This project is licensed under the [BSD-2-Clause License](LICENSE). If you fork or modify this code, you should not use the name "Boomi" for your version.

## Feedback & Issues

Found a bug or have a feature idea? Email developer-offerings@boomi.com with a clear description, steps to reproduce, and any relevant error messages.

## Dependency

Loading a source system into a knowledge base runs through a Boomi Data Integration flow. That flow work uses the [boomi-bdi](https://github.com/OfficialBoomi/boomi-bdi) skill (shipped in the bc-bdi plugin) and its own `.env` keys. Without it, everything on the Knowledge Hub side still works, including retrieval over knowledge bases built in the console.

## Setup

The skill reads credentials from the workspace `.env`. The Boomi platform keys are the same ones boomi-integration uses.

| Key | Notes |
|---|---|
| `BOOMI_USERNAME` | Boomi platform username |
| `BOOMI_ACCOUNT_ID` | Boomi account id |
| `BOOMI_API_TOKEN` | Boomi platform: **Settings → My User Settings → Platform API Tokens**. Needs the API Access privilege |
| `BOOMI_API_URL` | Boomi platform API host (with `https://`), typically `https://api.boomi.com` |
| `KH_MGMT_URL` | Knowledge Hub Management API host (with `https://`), typically `https://management-api.prod.kh.boomi.com` |
| `KH_RETRIEVE_URL` | Knowledge Hub Retrieval API host (with `https://`), typically `https://retrieve-api.prod.kh.boomi.com` |

Run `kh-env-check.sh` from the workspace to verify. Building a knowledge base from a source system also needs boomi-bdi's `BDI_API_URL`, `BDI_API_TOKEN`, `BDI_ACCOUNT_ID` and `BDI_ENVIRONMENT_ID` (see the boomi-bdi README), and a `knowledge_hub` connection in Data Integration whose credentials belong to the same Boomi account as `BOOMI_ACCOUNT_ID`. `kh-connection.sh bootstrap` creates one.

The scripts need `bash` and `curl`.

## Knowledge Hub documentation

- [Knowledge Hub overview](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/knowledge-hub-overview)
- [Getting started](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/getting-started-with-kh) — access, tokens, Data Integration setup
- [Supported data sources](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/managing-knowledge-bases/sources/supported-data-sources)
- [Retrieval modes](https://help.boomi.com/docs/Atomsphere/KnowledgeHub/retrieve/retrieval-modes)

Every page is also served as markdown, indexed at [llms.txt](https://help.boomi.com/md/docs/Atomsphere/KnowledgeHub/llms.txt).
