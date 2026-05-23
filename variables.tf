variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "project_name" {
  description = "Project name prefix for all resources"
  type        = string
}

# ============================================================
# VPC Configuration
# ============================================================

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "public_subnets" {
  description = "Public subnet CIDRs"
  type        = list(string)
}

variable "private_subnets" {
  description = "Private subnet CIDRs"
  type        = list(string)
}

variable "availability_zones" {
  description = "Availability zones"
  type        = list(string)
}

# ============================================================
# ALB Configuration
# ============================================================

variable "enable_test_listener" {
  description = "Enable test listener for testing new version with your IP"
  type        = bool
  default     = true
}

variable "test_listener_port" {
  description = "Port for the test listener"
  type        = number
  default     = 8080
}

variable "test_listener_allowed_cidrs" {
  description = "CIDRs allowed to access test listener (your company/own IPs)"
  type        = list(string)
}

variable "canary_source_ips" {
  description = "Source IPs that see the new version during canary on production port (CIDR format)"
  type        = list(string)
  default     = []
}

variable "enable_https" {
  description = "Enable HTTPS listener with ACM certificate"
  type        = bool
  default     = false
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS (wildcard cert for *.yourdomain.com)"
  type        = string
  default     = ""
}

# ============================================================
# Route53 Configuration
# ============================================================

variable "enable_route53" {
  description = "Enable Route53 DNS records for services"
  type        = bool
  default     = false
}

variable "hosted_zone_id" {
  description = "Route53 hosted zone ID"
  type        = string
  default     = ""
}

variable "domain_name" {
  description = "Base domain name (e.g., jayakrishnayadav.cloud)"
  type        = string
  default     = ""
}

# ============================================================
# ECS Configuration
# ============================================================

variable "container_insights" {
  description = "Enable ECS container insights"
  type        = bool
  default     = true
}

# ============================================================
# Services Configuration - Define all services here
# ============================================================

variable "services" {
  description = "Map of services to deploy with blue-green strategy"
  type = map(object({
    active_color               = string       # "blue" or "green" - which color serves production
    enable_canary              = bool         # Step 1: spin up green service (no traffic yet)
    activate_canary            = bool         # Step 2: route your IPs to green (only after green is healthy)
    promote_to_all             = bool         # Step 3: ALL users see green, blue scales to 0
    listener_rule_priority     = number       # ALB listener rule priority (lower = higher priority)
    path_patterns              = list(string) # URL paths to route to this service
    host_headers               = list(string) # Host headers for routing (e.g., ["nginx.example.com"])
    health_check_path          = string       # Health check endpoint
    container_port             = number       # Container port
    cpu                        = number       # Task CPU units
    memory                     = number       # Task memory in MB
    desired_count_blue         = number       # Number of blue tasks
    desired_count_green        = number       # Number of green tasks
    blue_image                 = string       # Docker image for blue
    green_image                = string       # Docker image for green
    blue_container_command     = list(string) # Command for blue container
    green_container_command    = list(string) # Command for green container
    blue_container_entrypoint  = list(string) # Entrypoint for blue container
    green_container_entrypoint = list(string) # Entrypoint for green container
  }))
}

# ============================================================
# Tags
# ============================================================

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
