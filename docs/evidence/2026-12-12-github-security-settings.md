# Evidence: GitHub security settings and secret deny rules

- **Milestone / issue:** M0 / [#11](https://github.com/shahjahanshahid/aws-secure-delivery-platform/issues/11)
- **Date (UTC):** 2026-12-12
- **Environment:** GitHub
- **Commit:** `a314eb2`
- **PR or CI run:** not applicable (settings read through the API)
- **Result:** pass

## What is being proven

Secret scanning with push protection, Dependabot alerts, malware alerts and private vulnerability reporting are on, and `.gitignore` keeps credential and state files out of commits while public keys and example files stay committable.

## Configuration

```text
$ gh api repos/shahjahanshahid/aws-secure-delivery-platform --jq .security_and_analysis
{"dependabot_security_updates":{"status":"disabled"},"secret_scanning":{"status":"enabled"},"secret_scanning_non_provider_patterns":{"status":"disabled"},"secret_scanning_push_protection":{"status":"enabled"},"secret_scanning_validity_checks":{"status":"disabled"}}
$ gh api -i repos/shahjahanshahid/aws-secure-delivery-platform/vulnerability-alerts | head -1
HTTP/2.0 204 No Content
$ gh api repos/shahjahanshahid/aws-secure-delivery-platform/private-vulnerability-reporting
{"enabled":true}
```

- Secret scanning and push protection are enabled.
- `204 No Content` means Dependabot alerts are enabled; the endpoint returns `404` when they are off.
- Dependabot security updates, which open fix pull requests automatically, are off on purpose until CI security gates exist in M3.
- Private vulnerability reporting is enabled, matching `SECURITY.md`.

Malware alerts have no API setting, so the settings page is the proof:

![Repository settings: Dependabot alerts and malware alerts both on](img/2026-12-12-dependabot-alerts.png)

## Test: secret deny rules

Decoy files were created in a throwaway folder. Credential and state files must be ignored; public keys, example files and ordinary files must stay visible.

```text
$ git check-ignore -v terraform.tfstate prod.tfvars .env kubeconfig id_ed25519 server.pem .env.example id_ed25519.pub notes.txt
.gitignore:3:*.tfstate          terraform.tfstate
.gitignore:8:*.tfvars           prod.tfvars
.gitignore:14:.env              .env
.gitignore:24:kubeconfig        kubeconfig
.gitignore:20:id_*              id_ed25519
.gitignore:17:*.pem             server.pem
.gitignore:16:!.env.example     .env.example
.gitignore:21:!*.pub            id_ed25519.pub
$ git status --short --untracked-files=all .
?? .env.example
?? id_ed25519.pub
?? notes.txt
```

The six credential and state files matched a deny rule and do not appear in `git status`. The two `!` lines are exception rules, which keep `.env.example` and `id_ed25519.pub` visible alongside the ordinary `notes.txt`. The folder was deleted afterwards.

## Limitations

- Push protection was not tested with a real-format credential, because pushing one to a public repository is a risk in itself. Secret detection gets a deliberate, safe test in CI with Gitleaks in M3.
- No dependencies exist until the service arrives in M2, so Dependabot and malware alerts have had nothing to scan. Malware alerts also cover only some package ecosystems.
- `.gitignore` only stops new files from being added. It does not remove anything already committed; a history scan is part of M3.
