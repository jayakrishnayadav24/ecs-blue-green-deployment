variable "hosted_zone_id" {
  description = "Route53 hosted zone ID"
  type        = string
}

variable "records" {
  description = "Map of DNS records to create (key = subdomain, value = ignored, all point to ALB)"
  type        = list(string)
}

variable "alb_dns_name" {
  description = "ALB DNS name"
  type        = string
}

variable "alb_zone_id" {
  description = "ALB hosted zone ID"
  type        = string
}
