output "repository" {
  description = "Name of the managed repository."
  value       = github_repository.this.name
}

output "required_checks" {
  description = "Status checks required on the default branch. Empty when enable_ruleset is false."
  value       = var.enable_ruleset ? local.required_checks : []
}

output "ruleset_id" {
  description = "ID of the default branch ruleset, or null when enable_ruleset is false."
  value       = one(github_repository_ruleset.this[*].ruleset_id)
}
