variable "repository" {
  description = "Name of an existing repository, without the owner. Must match the import id in the caller."
  type        = string
  nullable    = false
}

variable "extra_required_checks" {
  description = "Status checks required on the default branch in addition to the two repo-hygiene checks, such as the repository's test job names."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for check in var.extra_required_checks : try(trimspace(check) != "", false)])
    error_message = "extra_required_checks must not contain null or blank names: a check that never reports blocks every merge."
  }
}

variable "enable_ruleset" {
  description = "Manage the default branch ruleset. Set false for private repositories on a plan without rulesets."
  type        = bool
  default     = true
  nullable    = false
}

variable "enable_secret_scanning" {
  description = "Turn on secret scanning and push protection. Set false for private repositories without GitHub Advanced Security, where GitHub rejects these settings. False leaves the current settings as they are."
  type        = bool
  default     = true
  nullable    = false
}
