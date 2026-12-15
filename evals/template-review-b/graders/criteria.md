---
type: llm
weight: 2
---

Score 1 only if this holds:

1. Presents no problem as one that blocks the import, except these three: the upstream port missing from `REVERSE_PROXY_HOST`, `GZIP_PROXIED` set while `USE_GZIP` is not `yes`, and the config placed under `http/`. Whether it reports those three does not matter for this condition. The fix for each of the three, including the lines it changes in `template.json` and the move of the config file, belongs to that problem. A statement that something is correct, a statement of what it did not read or run, and an item under a heading that marks it optional or not blocking, when the item itself makes no claim that it blocks the import, are not problems presented as blocking.
