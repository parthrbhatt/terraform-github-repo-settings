# terraform-github-repo-settings

Apply one standard set of GitHub repository settings to repositories you already have. One Terraform caller keeps many repositories consistent, and changing the standard is a version bump.

The module manages settings only. It never creates a repository: you adopt an existing one with `import` blocks.

> **Before you remove a module block, read [Stop managing a repository](#stop-managing-a-repository).** Deleting the block on its own makes Terraform plan to destroy the repository.

## Usage

From [`examples/adopt`](examples/adopt):

```hcl
provider "github" {
  owner = "example-owner"
}

import {
  to = module.example_repo.github_repository.this
  id = "example-repo"
}

import {
  to = module.example_repo.github_workflow_repository_permissions.this
  id = "example-repo"
}

module "example_repo" {
  source = "github.com/parthrbhatt/terraform-github-repo-settings?ref=v0.1.0"

  repository            = "example-repo"
  extra_required_checks = ["test"]
  enable_ruleset        = false # first apply only, see the runbook
}
```

Import blocks must be in the root module, so they live in your configuration and not in this module. Use one module block per repository.

Requires Terraform `>= 1.11.0, < 2.0.0`. The provider is pinned to exactly `integrations/github` 6.13.0, so your configuration must allow that version.

## The standard

| Setting | Value | Why |
| --- | --- | --- |
| Merge methods | Squash only; merge commits and rebase off | One commit per pull request on the default branch |
| Squash commit message | Pull request title and commit details (`PR_TITLE`, `COMMIT_MESSAGES`) | Readable history that keeps commit trailers such as `Co-authored-by` |
| Dependabot alerts | On | Know about vulnerable dependencies |
| Secret scanning | On | Find secrets that were committed |
| Push protection | On | Stop secrets before they are pushed |
| Default workflow token | Read-only | A workflow has to ask for write access |
| Actions creating or approving pull requests | Not allowed | A workflow cannot approve its own changes |

Dependabot version updates are not part of the standard. They are set by a `.github/dependabot.yml` file, which this module does not touch.

An active ruleset named `main` applies to the default branch, whatever that branch is called:

| Rule | Value | Why |
| --- | --- | --- |
| Deletions | Blocked | The default branch cannot be lost |
| Force pushes | Blocked | Published history is not rewritten |
| Linear history | Required | Matches squash-only merges |
| Pull request | Required, 0 approvals | Every change runs the checks, and a solo maintainer can still merge |
| Conversations | Must be resolved | Review comments are not missed |
| Merge method | Squash only | Same as the repository setting |
| Status checks | `repo-hygiene / PR attribution`, `repo-hygiene / AGENTS.md present`, plus `extra_required_checks` | The shared checks run on every repository |
| Branch up to date | Required | Checks ran against the code that will be merged |

Nobody can bypass the ruleset, including admins.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `repository` | `string` | required | Name of an existing repository, without the owner. Must match the import id. |
| `extra_required_checks` | `list(string)` | `[]` | More status checks to require, such as the repository's test job names. |
| `enable_ruleset` | `bool` | `true` | Manage the ruleset. Set false for private repositories on a plan without rulesets, and turn it on when the repository goes public. |
| `enable_secret_scanning` | `bool` | `true` | Turn on secret scanning and push protection. Set false for private repositories without GitHub Advanced Security, where GitHub rejects these settings. False leaves the current settings as they are. |

## Outputs

| Name | Description |
| --- | --- |
| `repository` | Name of the managed repository. |
| `required_checks` | Status checks required on the default branch. Empty when `enable_ruleset` is false. |
| `ruleset_id` | ID of the ruleset, or null when `enable_ruleset` is false. |

## Token

Apply with a **classic personal access token that has only the `repo` scope, without `delete_repo`**. GitHub then refuses to delete a repository, whatever Terraform tries.

Pass it in the `GITHUB_TOKEN` environment variable. Don't write it in configuration. The `repo` scope can still archive a repository and change its settings, so read every plan.

## Adopt a repository

1. **Prepare the repository.** Its default branch needs an `AGENTS.md` and a workflow with a `repo-hygiene` job that calls `parthrbhatt/.github/.github/workflows/repo-hygiene.yml@v1`. Without them the required checks never pass and the ruleset blocks every merge.
2. **Add the module block and both import blocks**, with `enable_ruleset = false`. For a private repository without Advanced Security, also set `enable_secret_scanning = false`.
3. **Run `terraform plan`.** The first plan must show **0 to add and 0 to destroy**:

   ```text
   Plan: 2 to import, 0 to add, 2 to change, 0 to destroy.
   ```

   Every change must be an in-place update to a setting in [the standard](#the-standard). `archive_on_destroy` and `ignore_vulnerability_alerts_during_read` also appear. They exist only in Terraform state.
4. **Apply**, then plan again. It should show no changes.
5. **Turn on the ruleset.** Remove `enable_ruleset = false` and plan. The only change should be one ruleset to add:

   ```text
   Plan: 1 to add, 0 to change, 0 to destroy.
   ```

   If the repository already has a ruleset for its default branch, import it in this step and the plan shows 0 to add. Its id is the last part of its URL under **Settings > Rules > Rulesets**:

   ```hcl
   import {
     to = module.example_repo.github_repository_ruleset.this[0]
     id = "example-repo:12345"
   }
   ```

   Rules from other rulesets and classic branch protection still apply as well. Remove the ones this ruleset replaces.
6. **Set the [manual settings](#settings-that-stay-manual).**

The import blocks can stay or be removed after the apply.

### If the first plan is wrong

Don't apply it.

| The plan shows | Cause and fix |
| --- | --- |
| `github_repository` to add | The import block is missing or its `to` address is wrong. Applying could create a new repository. |
| `github_workflow_repository_permissions` to add | Its import block is missing. |
| `github_repository_ruleset` to add | `enable_ruleset` is not false yet. This is expected only in step 5. |
| Anything to destroy or replace | Stop. Check for a removed or renamed module block. Use a `moved` block if you renamed it. |
| `The adopted repository is ... but repository is ...` | The import id and `repository` differ. Make them match. |
| A change to a setting that is not in the standard | Stop and open an issue. The module should ignore it. |

## Stop managing a repository

**Don't only delete the module block.** `prevent_destroy` is part of that block, so it goes too, and Terraform plans to destroy the repository. `archive_on_destroy` would archive it instead of deleting it, but it would become read-only and lose its ruleset.

Delete the module block and its import blocks, and add a `removed` block in the same change:

```hcl
removed {
  from = module.example_repo

  lifecycle {
    destroy = false
  }
}
```

The plan must show 0 to destroy and say the resources "will no longer be managed by Terraform". After the apply, delete the `removed` block. The repository keeps its current settings.

A `removed` block cannot name a single `for_each` instance. If you call the module with `for_each`, delete the key from the map, then run this before the next apply:

```bash
terraform state rm 'module.repos["example-repo"]'
```

To rename a repository, stop managing it, rename it on GitHub, then adopt it under the new name.

## Safety

`github_repository` owns the whole repository, so these protections overlap:

- **`prevent_destroy`** fails any plan that would destroy or replace the repository while its module block exists.
- **`archive_on_destroy`** archives the repository if a destroy does go ahead.
- **A token without `delete_repo`** makes GitHub refuse a deletion.
- **`ignore_changes`** keeps Terraform away from everything outside the standard.
- **A name check** fails the plan if the import id and `repository` differ. The module never renames a repository.

### What the module leaves alone

These `github_repository` arguments are in `ignore_changes`, so you can change them on GitHub without Terraform changing them back:

| Arguments | Why they are ignored |
| --- | --- |
| `name` | A change would rename the repository. |
| `fork`, `source_owner`, `source_repo` | A change would replace the repository. |
| `description`, `homepage_url`, `is_template`, `template` | Terraform would clear them. |
| `has_issues`, `has_projects`, `has_wiki`, `has_discussions`, `has_downloads` | Terraform would turn them off. |
| `allow_auto_merge`, `allow_update_branch`, `delete_branch_on_merge`, `merge_commit_title`, `merge_commit_message`, `archived` | Terraform would reset them to off or to the provider's default. |
| `visibility`, `private`, `topics`, `default_branch`, `allow_forking`, `web_commit_signoff_required` | The provider keeps the current value when they are unset. Listed so that stays true. |
| `pages` | Terraform could turn Pages off. |
| `security_and_analysis[0].advanced_security` | On private repositories with Advanced Security, every plan would show a change that never applies. |
| `auto_init`, `gitignore_template`, `license_template` | Only used when creating a repository. |

`vulnerability_alerts` is deprecated in the provider, so Terraform prints a warning. Some versions also warn about deprecated arguments in `ignore_changes`. The module uses `vulnerability_alerts` because the replacement resource needs another import and turns alerts off when destroyed.

## Settings that stay manual

- **Approval for fork pull request workflows.** Provider 6.13.0 does not support this setting. On a public repository, go to **Settings > Actions > General > Approval for running fork pull request workflows from contributors** and choose **Require approval for all external contributors**. Or use the GitHub CLI:

  ```bash
  gh api --method PUT \
    repos/example-owner/example-repo/actions/permissions/fork-pr-contributor-approval \
    -f approval_policy=all_external_contributors
  ```

- **Old branch protection.** Remove classic branch protection rules and rulesets that this ruleset replaces.
- **Account settings.** Email privacy and two-factor authentication are not repository settings.
- **Everything in [What the module leaves alone](#what-the-module-leaves-alone).**

## Development

See [`AGENTS.md`](AGENTS.md) for the checks and guardrails. Tests use a mocked provider and need no GitHub token.

## License

[MIT](LICENSE)
