# Retrieval

Search runs against one knowledge base on the Retrieval service. The knowledge base must be published (status `enabled`).

```bash
bash <skill-path>/scripts/kh-retrieve.sh search --kb <kb-id> --query "how do I reset a device?" --mode hybrid --top-k 10
```

## The request

| Flag | Body field | Notes |
|---|---|---|
| `--query` | `query` | required |
| `--top-k` | `top_k` | 1 to 100; omit to use the knowledge base's `default_top_k` (read it with `kh-knowledge-base.sh get`) |
| `--mode` | `retrieval_mode` | `semantic`, `lexical` or `hybrid` |
| `--filters` | `filters` | JSON object matched against chunk metadata |

`--body <file.json>` sends a complete request for shapes the flags don't cover. Read the `RetrievalRequest` schema from `kh-catalog.sh openapi --api retrieve` for the full field set.

## Modes

- `semantic` compares the query's embedding to chunk embeddings.
- `lexical` is keyword matching.
- `hybrid` combines both. By default it adds each mode's normalized score, weighted 0.7 semantic and 0.3 lexical (`weighted_sum`). The fusion applied is in the response's `settings_used.retrieval_config.hybrid_fusion`.

There is no `keyword` mode. Mode and Top-K are settings: changing them, on the knowledge base or per request, needs no re-ingestion. That makes mode the cheapest thing to try when results are poor.

A request can change the fusion with a `--body` file:

```json
{
  "query": "ERR-4021 on startup",
  "retrieval_mode": "hybrid",
  "retrieval_config_override": {
    "hybrid_fusion": {"algorithm": "weighted_sum", "semantic_weight": 0.4, "lexical_weight": 0.6}
  }
}
```

`algorithm` is `weighted_sum` or `rrf` (reciprocal rank fusion, with `rrf_rank_constant`). Fields you omit keep their defaults, and the weights apply under either algorithm.

Relevance scores are on different scales per mode and per fusion algorithm, and a hybrid score depends on the other chunks in the same response. Compare ranks within one response. Never compare a raw score across modes or requests, and never hard-code a score threshold.

## The response

Each returned chunk carries its text, a relevance score, and the metadata fields the mapping stored. The response also reports the settings the knowledge base applied; read them rather than assuming your flags took effect.

Semantic and hybrid retrieval return `top_k` chunks however poor the match, so an unrelated query still returns a full set. Lexical returns only chunks that contain query terms, and can return fewer. A result is not evidence of relevance; read the content.

Provenance comes from a field the mapping stored as metadata, or from `source` on a file source.

## Filters

```bash
--filters '{"category": "billing"}'
```

A list value matches any of its values: `{"file_name": ["a.md", "b.md"]}`. Values match exactly, including case: `Billing` and `bill` do not match `billing`. A key or value that matches nothing returns zero chunks without an error; run the query unfiltered and copy the key and value from a result's `metadata`, then check the mapping before doubting the data.

## When results are poor

In cost order. The first three need no re-ingestion:

1. **Mode.** Compare `semantic`, `lexical` and `hybrid` on the same query. For hybrid, try shifting the fusion weights (toward lexical for codes and identifiers). An identifier containing `*` or `_` from a `.md` file may have been altered at ingestion; see `knowledge_hub_target.md`.
2. **Top-K.** A recall problem may need a wider window.
3. **The knowledge base's retrieval settings.** Set the default mode and Top-K with `kh-knowledge-base.sh edit`. The platform stores any integer as `default_top_k`; keep it 1 to 100.
4. **The mapping.** Is the field that answers the question embedded (does it carry `query_order`)? Lexical search matches only the chunk text returned as `content`; a value held only in metadata, such as a file name, is reached with a filter.
5. **Chunking.** `chunk_size` and `overlap_percent`. Changing these requires re-ingestion.

To measure whether a change helped, use `retrieval_evaluation.md`.

## Errors

- `403 kb_inactive` — the knowledge base is not published. See `kh_entities.md` § Bringing a knowledge base into service.
- `400 validation_error` is checked before publishing state, so it says nothing about whether the knowledge base is published.
- The Retrieval service reports errors flat (`{"error": …, "message": …}`). The Management service wraps them in `detail`.
