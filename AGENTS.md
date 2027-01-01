# AGENTS.md

Guidance for coding agents (and humans) working on this repository. Read this before changing anything.

## What this is

A Terraform module that applies one standard set of GitHub repository settings to an existing repository: squash-only merges, security alerts, read-only Actions tokens and a ruleset on the default branch.

It manages repository settings only. It never creates repositories: callers adopt existing ones with `import` blocks. Account and organisation settings are out of scope.

## Repo layout

```text
main.tf                  the repository, Actions permissions and ruleset
variables.tf             inputs
outputs.tf               outputs
versions.tf              Terraform and provider versions
examples/adopt/          a caller that adopts one repository
tests/*.tftest.hcl       Terraform tests
```

## Running checks

`.github/workflows/ci.yml` is the source of truth. It uses Terraform 1.11.4. Run everything from the repo root:

```bash
terraform fmt -check -recursive

# Root module
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test

# Example (validate only)
terraform -chdir=examples/adopt init -backend=false -input=false -lockfile=readonly
terraform -chdir=examples/adopt validate
```

Terraform tests use `mock_provider "github"`. No GitHub token is needed. Deprecation warnings for `vulnerability_alerts` and for deprecated arguments in `ignore_changes` are expected.

## Guardrails

- **Don't weaken the safety settings.** `github_repository` owns the whole repository. Keep `archive_on_destroy = true`, `prevent_destroy = true`, the `name` postcondition and the `ignore_changes` list. Tests can't see `lifecycle`, so check it by eye in review.
- **Keep `ignore_changes` complete.** It lists every `github_repository` argument the module does not set. Without an entry, a plan can turn off issues or clear a description. To manage a new setting, remove it from the list in the same change.
- **Keep the provider pinned.** `integrations/github` stays at exactly `6.13.0`. Don't change either `.terraform.lock.hcl` file (root, `examples/adopt`). Always run `terraform init` with `-lockfile=readonly`, never `-upgrade`.
- **Never touch real GitHub.** Don't run `terraform plan` or `terraform apply` against real repositories, and don't configure real credentials. Tests are plan only, with the mocked provider.
- **Keep it public-safe.** This repository is public. No real repository names, personal details, private links, tokens or secrets. Use placeholders such as `example-owner` and `example-repo`.
- **Keep the input surface small.** Add an input only when a real caller needs it.
- **Keep `README.md` in sync.** Update it in the same change as any input, output, setting or behaviour.

## Commits and PRs

- **Author:** `Parth Bhatt <359573+parthrbhatt@users.noreply.github.com>`.
- **AI-assisted commits** include a trailer for the AI that helped: `Co-authored-by: Claude <noreply@anthropic.com>` or `Co-authored-by: Cursor Agent <cursoragent@cursor.com>`.
- **PR descriptions** include the same trailer(s) as the commits.
- **No other attribution.** No "Generated with Claude Code" footers or session links in commits or PRs.
