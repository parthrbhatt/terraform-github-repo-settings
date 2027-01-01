locals {
  required_checks = distinct(concat(
    ["repo-hygiene / PR attribution", "repo-hygiene / AGENTS.md present"],
    var.extra_required_checks,
  ))
}

# Adopted with an import block in the caller, never created here.
resource "github_repository" "this" {
  name = var.repository

  # Merge settings: squash only.
  allow_squash_merge          = true
  allow_merge_commit          = false
  allow_rebase_merge          = false
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "COMMIT_MESSAGES"

  # Deprecated in favour of github_repository_vulnerability_alerts, which would
  # need its own import and turns alerts off when destroyed.
  vulnerability_alerts = true

  dynamic "security_and_analysis" {
    for_each = var.enable_secret_scanning ? [1] : []

    content {
      secret_scanning {
        status = "enabled"
      }

      secret_scanning_push_protection {
        status = "enabled"
      }
    }
  }

  archive_on_destroy = true

  lifecycle {
    prevent_destroy = true

    # Everything the module does not manage. See "What the module leaves alone" in README.md.
    ignore_changes = [
      # A changed name would rename the repository. The postcondition reports it instead.
      name,

      # Changing these replaces the repository.
      fork,
      source_owner,
      source_repo,

      # Identity and visibility.
      archived,
      default_branch,
      description,
      homepage_url,
      is_template,
      private,
      template,
      topics,
      visibility,

      # Features.
      has_discussions,
      has_downloads,
      has_issues,
      has_projects,
      has_wiki,
      pages,

      # Other pull request and commit options.
      allow_auto_merge,
      allow_forking,
      allow_update_branch,
      delete_branch_on_merge,
      merge_commit_message,
      merge_commit_title,
      web_commit_signoff_required,

      # GitHub reports this on private repositories that have Advanced Security.
      # Without this, every plan shows a change that never applies.
      security_and_analysis[0].advanced_security,

      # Only used when creating a repository.
      auto_init,
      gitignore_template,
      license_template,
    ]

    postcondition {
      condition     = self.name == var.repository
      error_message = "The adopted repository is \"${self.name}\" but repository is \"${var.repository}\". The module does not rename repositories: make the import id and the repository input match."
    }
  }
}

resource "github_workflow_repository_permissions" "this" {
  repository = github_repository.this.name

  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = false
}

resource "github_repository_ruleset" "this" {
  count = var.enable_ruleset ? 1 : 0

  name        = "main"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = true

    pull_request {
      required_approving_review_count   = 0
      required_review_thread_resolution = true
      allowed_merge_methods             = ["squash"]
    }

    required_status_checks {
      strict_required_status_checks_policy = true

      dynamic "required_check" {
        for_each = local.required_checks

        content {
          context = required_check.value
        }
      }
    }
  }
}
