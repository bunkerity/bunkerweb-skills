---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

BunkerWeb 1.6.20, external plugin `ratecheck`. Its job `ratecheck-summary` writes the number of blocked requests to the cache file `blocked.txt`. I added a page to the web UI, but it shows a notice instead of my content, and I also want a button on it that POSTs to the plugin and gets the count back as JSON. These are my files:

`ui/template.html`

```html
{% extends "base.html" %} {% block content %}
<h2>Blocked requests</h2>
<p>{{ blocked }}</p>
<button id="refresh">Refresh</button>
{% endblock %}
```

`ui/actions.py`

```python
from flask import render_template

def ratecheck_page(db, **kwargs):
    raw = open("/var/cache/bunkerweb/ratecheck/blocked.txt").read()
    return render_template("ui/template.html", blocked=raw)
```

Rewrite both files so the page shows the count and the button's POST works. Also tell me what else can stop the page from rendering.
