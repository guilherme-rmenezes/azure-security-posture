variable "subscription_id" {
  type      = string
  sensitive = true
}

variable "email_alerta" {
  type      = string
  sensitive = true
}

variable "location" {
  type    = string
  default = "eastus2"
}

variable "fase" {
  description = "antes = ambiente vulneravel, depois = corrigido"
  type        = string
  default     = "antes"
  validation {
    condition     = contains(["antes", "depois"], var.fase)
    error_message = "Use antes ou depois."
  }
}
