# Retrieval

Search runs against one knowledge base on the Retrieval service. The knowledge base must be published (status `enabled`).

```bash
bash <skill-path>/scripts/kh-retrieve.sh search --kb <kb-id> --query "how do I reset a device?" --mode hybrid --top-k 10
```

## The request

| Flag | Body field | Notes |
|---|---|---|
| `--query` | `query` | required |
| `--top-k` | `top_k` | omit to use the knowledge base's default |
| `--mode` | `retrieval_mode` | `semantic`, `lexical` or `hybrid` |
| `--filters` | `filters` | JSON object matched against chunk metadata |

`--body <file.json>` sends a complete request for shapes the flags don't cover. Read the `RetrievalRequest` schema from `kh-catalog.sh openapi --api retrieve` for the full field set.

## Modes

- `semantic` compares the query's embedding to chunk embeddings.
- `lexical` is keyword matching.
- `hybrid` combines both with reciprocal rank fusion.

There is no `keyword` mode. Mode and Top-K are settings: changing them, on the knowledge base or per request, needs no re-ingestion. That makes mode the cheapest thing to try when results are poor.

Relevance scores are on different scales per mode. Never compare a raw score across modes, and never hard-code a score threshold.

## The response

Each returned chunk carries its text, a relevance score, and the metadata fields the mapping stored. The response also reports the settings the knowledge base applied; read them rather than assuming your flags took effect.

Retrieval returns `top_k` chunks however poor the match. An unrelated query still returns a full set. A result is not evidence of relevance; read the content.

Provenance comes from a field the mapping stored as metadata, or from `source` on a file source. Do not rely on platform chunk-identity fields for provenance.

## Filters

```bash
--filters '{"category": "billing"}'
```

A filter works only on a field the mapping stores and the knowledge base declares in `kb_schema`. Filtering on any other field returns nothing, without an error. When a filter returns zero chunks, check the mapping before doubting the data.

## When results are poor

In cost order. The first three need no re-ingestion:

1. **Mode.** Compare `semantic`, `lexical` and `hybrid` on the same query.
2. **Top-K.** A recall problem may need a wider window.
3. **The knowledge base's retrieval settings.** Set the default mode and Top-K with `kh-knowledge-base.sh edit`.
4. **The mapping.** Is the field that answers the question embedded (does it carry `query_order`)? A metadata-only field is filterable but not searched.
5. **Chunking.** `chunk_size` and `overlap_percent`. Changing these requires re-ingestion.

To measure whether a change helped, use `retrieval_evaluation.md`.

## Errors

- `403 kb_inactive` — the knowledge base is not published. See `kh_entities.md` § Bringing a knowledge base into service.
- `400 validation_error` is checked before publishing state, so it says nothing about whether the knowledge base is published.
- The Retrieval service reports errors flat (`{"error": …, "message": …}`). The Management service wraps them in `detail`.
