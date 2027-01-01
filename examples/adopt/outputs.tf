output "required_checks" {
  description = "Status checks required on the default branch."
  value       = module.example_repo.required_checks
}
