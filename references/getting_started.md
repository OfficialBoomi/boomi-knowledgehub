# Getting started (first-run setup)

Load this the first time a user sets up Knowledge Hub in a workspace: `kh-env-check.sh` reports no `.env` or rejected credentials, or the user says they just installed the skill or asks how to begin. If credentials already check out, skip to § Already set up.

Keep it a short checklist. Never echo a token back, log it, or put it in any output you display. It lives only in the workspace `.env`.

## Prerequisites

The user needs these from their Boomi account administrator. The skill cannot grant them.

- Knowledge Hub enabled on the account, and a Knowledge Hub role.
- The API Access privilege, to create a platform API token.
- A Data Integration license and role, to load content through a flow.

## The flow

1. **Set the keys.** The user edits `.env` in the workspace directory themselves. By default you can't read or write it, so give the key names and where each value comes from:

    ```
    BOOMI_USERNAME=<Boomi platform username>
    BOOMI_ACCOUNT_ID=<Boomi account id>
    BOOMI_API_TOKEN=<Settings → My User Settings → Platform API Tokens>
    BOOMI_API_URL=<Boomi platform API host, typically https://api.boomi.com>
    KH_MGMT_URL=<Knowledge Hub Management host, typically https://management-api.prod.kh.boomi.com>
    KH_RETRIEVE_URL=<Knowledge Hub Retrieval host, typically https://retrieve-api.prod.kh.boomi.com>
    ```

    The `BOOMI_*` keys are the same ones boomi-integration uses; an existing workspace may already have them. All three hosts must belong to the same Boomi platform environment.

2. **Validate.** Run `kh-env-check.sh`. It probes both services, then mints a token and makes one authenticated read.
    - A missing-variable or "`.env` not found" error means the file isn't complete.
    - A mint failure or `401` means the token, username or account id was rejected. Check the token paste first, then that the host keys name the environment the account belongs to.
    - A `403` means the user authenticated but lacks the Knowledge Hub privilege the check names. An administrator grants it.

3. **Loading content needs boomi-bdi too.** If the user will load a source system, set up boomi-bdi's keys and run its check (`knowledge_hub_target.md` § Before you start).

4. **Orient.** Ask what they came to do, and point them at the matching capability from SKILL.md. A quick `kh-knowledge-base.sh list` shows what already exists.

## Already set up

If `kh-env-check.sh` passes, don't re-run setup. Go straight to the user's task.
