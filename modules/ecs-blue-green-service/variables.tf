variable "project_name" {
  type = string
}

variable "service_name" {
  description = "Name of the service (e.g., nginx, apache, custom-app)"
  type        = string
}

variable "cluster_id" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "ecs_security_group_id" {
  type = string
}

variable "execution_role_arn" {
  type = string
}

variable "task_role_arn" {
  type = string
}

variable "production_listener_arn" {
  type = string
}

variable "test_listener_arn" {
  description = "Test listener ARN (empty string if disabled)"
  type        = string
  default     = ""
}

variable "enable_test_listener" {
  type    = bool
  default = true
}

variable "active_color" {
  description = "Which color is serving production traffic (blue or green)"
  type        = string
  default     = "blue"

  validation {
    condition     = contains(["blue", "green"], var.active_color)
    error_message = "active_color must be 'blue' or 'green'."
  }
}

variable "listener_rule_priority" {
  description = "Priority for the ALB listener rule"
  type        = number
}

variable "path_patterns" {
  description = "URL path patterns for routing (e.g., [\"/nginx\", \"/nginx/*\"])"
  type        = list(string)
  default     = []
}

variable "host_headers" {
  description = "Host headers for routing (e.g., [\"nginx.example.com\"])"
  type        = list(string)
  default     = []
}

variable "health_check_path" {
  description = "Health check path"
  type        = string
  default     = "/"
}

variable "container_port" {
  description = "Container port"
  type        = number
  default     = 80
}

variable "cpu" {
  description = "Task CPU units"
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory in MB"
  type        = number
  default     = 512
}

variable "desired_count_blue" {
  description = "Desired count for blue service"
  type        = number
  default     = 2
}

variable "desired_count_green" {
  description = "Desired count for green service"
  type        = number
  default     = 2
}

variable "blue_image" {
  description = "Docker image for blue version"
  type        = string
}

variable "green_image" {
  description = "Docker image for green version"
  type        = string
}

variable "blue_container_command" {
  description = "Command to run in blue container (for custom HTML injection)"
  type        = list(string)
  default     = []
}

variable "green_container_command" {
  description = "Command to run in green container (for custom HTML injection)"
  type        = list(string)
  default     = []
}

variable "blue_container_entrypoint" {
  description = "Entrypoint for blue container"
  type        = list(string)
  default     = []
}

variable "green_container_entrypoint" {
  description = "Entrypoint for green container"
  type        = list(string)
  default     = []
}

variable "aws_region" {
  type = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

variable "enable_canary" {
  description = "Step 1: Spin up the green (new) service. Does NOT route traffic yet."
  type        = bool
  default     = false
}

variable "canary_source_ips" {
  description = "Source IPs that will see the new version during canary (CIDR format)"
  type        = list(string)
  default     = []
}

variable "activate_canary" {
  description = "Step 2: Route canary IPs to green. Only set true AFTER green is healthy (tasks running)."
  type        = bool
  default     = false
}

variable "promote_to_all" {
  description = "Step 3: Route ALL traffic to green, scale down blue."
  type        = bool
  default     = false
}

variable "tags" {
  type    = map(string)
  default = {}
}
