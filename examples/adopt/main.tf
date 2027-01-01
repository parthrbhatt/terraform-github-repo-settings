# Reads the token from GITHUB_TOKEN. Use a classic PAT with only the repo scope,
# never delete_repo.
provider "github" {
  owner = "example-owner"
}

# Adopt the existing repository. Both ids are the repository name.
import {
  to = module.example_repo.github_repository.this
  id = "example-repo"
}

import {
  to = module.example_repo.github_workflow_repository_permissions.this
  id = "example-repo"
}

# Only if the repository already has a ruleset to take over, with
# enable_ruleset = true. The id is <repository>:<ruleset id>.
#
# import {
#   to = module.example_repo.github_repository_ruleset.this[0]
#   id = "example-repo:12345"
# }

module "example_repo" {
  source = "../.." # this module

  repository            = "example-repo"
  extra_required_checks = ["test"]

  # Adopt with the ruleset off so the first plan adds nothing, then set this to
  # true (or remove it) in a second apply.
  enable_ruleset = false
}
