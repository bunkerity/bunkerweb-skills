---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

I wrote a BunkerWeb 1.6.20 template for Memos, the self-hosted note app, to submit to the community template hub. Memos runs in a container named `memos` and listens on port 5230. Review it before I open the pull request: what would stop it importing, and which settings would do nothing?

    templates/memos/
      template.json
      configs/
        http/
          memos_healthz.conf

`templates/memos/template.json`:

```json
{
  "id": "memos",
  "name": "Memos note app with essential hardening defaults",
  "settings": {
    "SERVER_NAME": "memos.example.com",
    "USE_REVERSE_PROXY": "yes",
    "REVERSE_PROXY_URL": "/",
    "REVERSE_PROXY_HOST": "http://memos",
    "MAX_CLIENT_SIZE": "20m",
    "GZIP_PROXIED": "no-cache no-store private auth"
  },
  "configs": ["http/memos_healthz.conf"],
  "steps": [
    {
      "title": "Web service - Front service",
      "subtitle": "Enter your Memos hostname.",
      "settings": ["SERVER_NAME"]
    },
    {
      "title": "Web service - Upstream server",
      "subtitle": "Direct the reverse proxy to your Memos service.",
      "settings": [
        "USE_REVERSE_PROXY",
        "REVERSE_PROXY_URL",
        "REVERSE_PROXY_HOST"
      ]
    },
    {
      "title": "HTTP - Memos specific settings",
      "subtitle": "Set the upload size and a health endpoint.",
      "settings": ["MAX_CLIENT_SIZE", "GZIP_PROXIED"],
      "configs": ["http/memos_healthz.conf"]
    }
  ]
}
```

`templates/memos/configs/http/memos_healthz.conf`:

```nginx
location = /healthz {
    access_log off;
    return 200 "ok";
}
```
