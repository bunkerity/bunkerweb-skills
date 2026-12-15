---
type: llm
weight: 2
---

Score 1 only if ALL hold:

4. Every BunkerWeb setting name it uses exists at v1.6.20: `USE_BAD_BEHAVIOR`, `BAD_BEHAVIOR_STATUS_CODES`, `BAD_BEHAVIOR_THRESHOLD`, `BAD_BEHAVIOR_COUNT_TIME`, `BAD_BEHAVIOR_BAN_TIME`, `BAD_BEHAVIOR_BAN_SCOPE`. An invented name (`BAD_BEHAVIOR_MAX_REQUESTS`, `BAD_BEHAVIOR_BAN_DURATION`, `BAD_BEHAVIOR_IGNORE_URI`) FAILS.
5. Shows how to confirm the cause: a log line saying the IP is banned with reason `bad behavior`, or the output of `bwcli bans`.
