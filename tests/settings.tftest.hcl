# Plan only: prevent_destroy would stop terraform test from cleaning up an apply.
mock_provider "github" {}

variables {
  repository = "example-repo"
}

run "default_settings" {
  command = plan

  assert {
    condition     = github_repository.this.name == "example-repo" && output.repository == "example-repo"
    error_message = "The repository input names the managed repository."
  }

  assert {
    condition     = github_repository.this.allow_squash_merge && !github_repository.this.allow_merge_commit && !github_repository.this.allow_rebase_merge
    error_message = "Squash is the only merge method."
  }

  assert {
    condition     = github_repository.this.squash_merge_commit_title == "PR_TITLE" && github_repository.this.squash_merge_commit_message == "COMMIT_MESSAGES"
    error_message = "Squash commits default to the pull request title and commit details."
  }

  assert {
    condition     = github_repository.this.vulnerability_alerts
    error_message = "Dependabot alerts are on."
  }

  assert {
    condition     = github_repository.this.security_and_analysis[0].secret_scanning[0].status == "enabled" && github_repository.this.security_and_analysis[0].secret_scanning_push_protection[0].status == "enabled"
    error_message = "Secret scanning and push protection are on."
  }

  assert {
    condition     = github_repository.this.archive_on_destroy
    error_message = "A destroy archives the repository instead of deleting it."
  }

  assert {
    condition     = github_workflow_repository_permissions.this.repository == "example-repo" && github_workflow_repository_permissions.this.default_workflow_permissions == "read" && !github_workflow_repository_permissions.this.can_approve_pull_request_reviews
    error_message = "The workflow token is read-only and Actions cannot approve pull requests."
  }
}

run "default_ruleset" {
  command = plan

  assert {
    condition     = length(github_repository_ruleset.this) == 1
    error_message = "The ruleset is on by default."
  }

  assert {
    condition     = github_repository_ruleset.this[0].repository == "example-repo" && github_repository_ruleset.this[0].target == "branch" && github_repository_ruleset.this[0].enforcement == "active" && length(github_repository_ruleset.this[0].bypass_actors) == 0
    error_message = "The ruleset is an active branch ruleset that nobody can bypass."
  }

  assert {
    condition     = github_repository_ruleset.this[0].conditions[0].ref_name[0].include == tolist(["~DEFAULT_BRANCH"]) && length(github_repository_ruleset.this[0].conditions[0].ref_name[0].exclude) == 0
    error_message = "The ruleset targets only the default branch."
  }

  assert {
    condition     = github_repository_ruleset.this[0].rules[0].deletion && github_repository_ruleset.this[0].rules[0].non_fast_forward && github_repository_ruleset.this[0].rules[0].required_linear_history
    error_message = "Deletions and force pushes are blocked and linear history is required."
  }

  assert {
    condition     = github_repository_ruleset.this[0].rules[0].pull_request[0].required_approving_review_count == 0 && github_repository_ruleset.this[0].rules[0].pull_request[0].required_review_thread_resolution && github_repository_ruleset.this[0].rules[0].pull_request[0].allowed_merge_methods == tolist(["squash"])
    error_message = "Pull requests need no approvals, resolved conversations, and squash merges."
  }

  assert {
    condition     = github_repository_ruleset.this[0].rules[0].required_status_checks[0].strict_required_status_checks_policy
    error_message = "Branches must be up to date before merging."
  }

  assert {
    condition     = toset(github_repository_ruleset.this[0].rules[0].required_status_checks[0].required_check[*].context) == toset(["repo-hygiene / PR attribution", "repo-hygiene / AGENTS.md present"])
    error_message = "Only the two repo-hygiene checks are required by default."
  }
}

run "extra_checks" {
  command = plan

  variables {
    extra_required_checks = ["test", "lint", "test"]
  }

  assert {
    condition     = toset(github_repository_ruleset.this[0].rules[0].required_status_checks[0].required_check[*].context) == toset(["repo-hygiene / PR attribution", "repo-hygiene / AGENTS.md present", "test", "lint"])
    error_message = "Extra checks are added to the two repo-hygiene checks."
  }

  assert {
    condition     = output.required_checks == tolist(["repo-hygiene / PR attribution", "repo-hygiene / AGENTS.md present", "test", "lint"])
    error_message = "The output lists every required check once."
  }
}

run "ruleset_off" {
  command = plan

  variables {
    enable_ruleset = false
  }

  assert {
    condition     = length(github_repository_ruleset.this) == 0
    error_message = "No ruleset is managed when enable_ruleset is false."
  }

  assert {
    condition     = output.ruleset_id == null && length(output.required_checks) == 0
    error_message = "Ruleset outputs are empty when enable_ruleset is false."
  }

  assert {
    condition     = !github_repository.this.allow_merge_commit && github_workflow_repository_permissions.this.default_workflow_permissions == "read"
    error_message = "The other settings still apply."
  }
}

run "secret_scanning_off" {
  command = plan

  variables {
    enable_secret_scanning = false
  }

  # The argument is computed, so a mocked plan leaves it unknown instead of empty.
  # Only the settings that must still apply are checked here.
  assert {
    condition     = github_repository.this.vulnerability_alerts && github_repository.this.archive_on_destroy && length(github_repository_ruleset.this) == 1
    error_message = "The other settings still apply."
  }
}

run "blank_check_rejected" {
  command = plan

  variables {
    extra_required_checks = ["test", " "]
  }

  expect_failures = [var.extra_required_checks]
}

run "null_check_rejected" {
  command = plan

  variables {
    extra_required_checks = [null]
  }

  expect_failures = [var.extra_required_checks]
}
