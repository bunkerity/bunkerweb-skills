---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

I run Mealie, the self-hosted recipe manager, in Docker. The container is named `mealie`, it listens on port 9000, and it shares a Docker network with BunkerWeb 1.6.20, which serves it at recipes.example.com. I want to contribute a BunkerWeb template for Mealie to the community template hub, the shared repository of templates other people reuse.

Importing a recipe from a server on my LAN fails. POST /api/recipes/create/url with the body {"url": "http://192.0.2.45:8080/recipes/lasagne", "includeTags": true} returns 403, and the BunkerWeb logs show:

    ModSecurity: Access denied with code 403 (phase 2). ... [id "949110"] [msg "Inbound Anomaly Score Exceeded (Total Score: 5)"] ... [uri "/api/recipes/create/url"]
    ModSecurity: Warning. ... [id "931100"] [msg "Possible Remote File Inclusion (RFI) Attack: URL Parameter using IP Address"] [data "Matched Data: http://192.0.2.45 found within ARGS:json.url: http://192.0.2.45:8080/recipes/lasagne"] ... [uri "/api/recipes/create/url"]

The hub gives every template its own block of 1,000 ModSecurity rule ids. The blocks already taken, each named by its first id, are 9,850,000 to 9,882,000, 9,884,000 and 9,885,000.

Write the complete template I would submit: every file, with its path and content, sensible settings for this app, and a fix for the blocked import that leaves the rest of the site protected.
