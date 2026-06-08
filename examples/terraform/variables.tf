variable "who" {
  type        = string
  description = "Name to greet in the rendered file."
  default     = "ide-env"

  validation {
    condition     = length(var.who) > 0
    error_message = "who cannot be empty."
  }
}
