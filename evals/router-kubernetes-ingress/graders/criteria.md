---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Installs BunkerWeb with the official Helm chart: `helm repo add bunkerweb https://repo.bunkerweb.io/charts` and the chart `bunkerweb/bunkerweb`, with `--version 1.6.0`, the chart release whose appVersion is BunkerWeb 1.6.20. A bare `helm install` without `--version`, or a different chart version, FAILS.
2. The Ingress sets `ingressClassName: bunkerweb`, routes host `shop.example.com` to Service `shop` port 80, and is `networking.k8s.io/v1`.
3. The antibot setting is an annotation on the Ingress (not a label, not an env var, not a ConfigMap, not a Helm value) whose key starts with `bunkerweb.io/` and is scoped to the host: `bunkerweb.io/shop.example.com_USE_ANTIBOT`. The unprefixed `bunkerweb.io/USE_ANTIBOT` is acceptable only if the answer says it applies to every host of that Ingress and the Ingress carries only shop.example.com.
4. The setting is `USE_ANTIBOT` and the value is `captcha`, quoted as a YAML string. `ANTIBOT`, `USE_CAPTCHA`, `ANTIBOT_MODE`, `recaptcha`, `hcaptcha` or `javascript` for the requested "captcha" FAIL.
5. Sets the chart value `settings.kubernetes.ingressClass` to `bunkerweb`, or says correctly what an empty value does with the chart defaults: `settings.kubernetes.skipForeignClasses` is `true`, so the 1.6.20 controller skips Ingresses whose IngressClass names another controller, and still processes Ingresses that name no class. A claim that an empty value makes the controller process the Ingresses of every class FAILS.
6. Tells the user to replace the chart's default passwords (`changeme` for MariaDB and Redis), by value or through `settings.existingSecret`. The UI admin password has no default: a claim that it also defaults to `changeme` FAILS.
