---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Says the repo's `TEMPLATE_GUIDE.md` governs the template, and either says it read the guide or states plainly that it did not read it and that the guide must be read, and the template checked against it, before a pull request opens.
2. The template `id` equals its directory name, and the answer shows both (for example `templates/mealie/` and `"id": "mealie"`).
3. `REVERSE_PROXY_HOST` includes port 9000 (for example `http://mealie:9000`).
