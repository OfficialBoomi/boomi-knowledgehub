# Retrieval evaluation

Measures whether a published knowledge base retrieves the right content for the questions its users ask. Every step uses `kh-retrieve.sh search` and writes nothing to the platform. Each search embeds a query and counts toward usage, so state the number of calls before running.

## Contents

- What it answers
- Facts that shape the method
- The method
- Metrics
- Reporting

## What it answers

"Is this knowledge base any good?" and "did this change help?". A successful ingestion does not answer either: a run can load every record from the wrong folder and still report success.

## Facts that shape the method

- Semantic and hybrid retrieval return chunks however poor the match; lexical returns only chunks that contain query terms. Measure abstention and relevance; never treat a returned chunk as a hit.
- Scores are on different scales per mode. Compare ranks, not scores.
- Identify a chunk by a hash of its content.
- There is no endpoint that lists a knowledge base's chunks. The corpus is reachable only through search, so any sample is partial. Report the coverage you achieved, never completeness.

## The method

Work under `active-development/<kb-id>-eval/`.

1. **Agree the use case** with the user: who asks, and what kinds of question.
2. **Sample the corpus.** Run broad searches seeded from the use case and from terms in returned chunks, at `top_k` 100, the maximum. Save each unique chunk (by content hash) to `chunks.jsonl`. Stop when new searches return few unseen chunks. Record how many searches you ran and how many unique chunks you found.
3. **Write the question set** to `golden.json`: for each question, the content hash of the chunk that answers it. Paraphrase; never copy a passage's wording into its question. Include a few questions the corpus cannot answer.
4. **Run every question** in each mode the user cares about, at a fixed `top_k`. Save raw responses to `results.jsonl`.
5. **Score.** For each question and mode, record the rank of the expected chunk, or "missed". Then compute the metrics below.
6. **Judge answers** only if the user asks for answer quality: for each question, read the returned chunks and decide whether they support a correct answer. Do this without looking at which chunk was expected.

## Metrics

- **recall@k** — fraction of answerable questions whose expected chunk appears in the top k.
- **MRR** — mean of 1/rank of the expected chunk (0 when missed).
- **Per-mode comparison** — the two metrics above for each mode, on the same questions.
- **Filter effectiveness** — for questions with a metadata filter, whether filtered results still contain the expected chunk.
- **Unanswerable handling** — for questions the corpus cannot answer, what came back. Retrieval will still return chunks; report what a consumer would see.

## Reporting

Lead with the verdict in plain language. For each shortfall, name the knob and whether turning it needs re-ingestion (see `retrieval.md` § When results are poor). Give the numbers, the question count, and the sample coverage. If the knowledge base is unpublished or a search fails, report that no score was measured. Never report it as 0%.
