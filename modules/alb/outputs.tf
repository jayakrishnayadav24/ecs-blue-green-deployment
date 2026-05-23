output "alb_arn" {
  value = aws_lb.this.arn
}

output "alb_dns_name" {
  value = aws_lb.this.dns_name
}

output "alb_zone_id" {
  value = aws_lb.this.zone_id
}

output "alb_security_group_id" {
  value = aws_security_group.alb.id
}

output "production_listener_arn" {
  description = "The main production listener ARN (HTTPS if enabled, else HTTP)"
  value       = var.enable_https ? aws_lb_listener.https[0].arn : aws_lb_listener.production.arn
}

output "test_listener_arn" {
  value = var.enable_test_listener ? aws_lb_listener.test[0].arn : ""
}
