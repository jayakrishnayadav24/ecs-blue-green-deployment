variable "project_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "enable_test_listener" {
  type    = bool
  default = true
}

variable "test_listener_port" {
  type    = number
  default = 8080
}

variable "test_listener_allowed_cidrs" {
  description = "CIDRs allowed to access the test listener (your IP)"
  type        = list(string)
}

variable "enable_https" {
  description = "Enable HTTPS listener on port 443"
  type        = bool
  default     = false
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS listener"
  type        = string
  default     = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}
