output "alb_dns_name" {
  description = "ALB DNS name"
  value       = module.alb.alb_dns_name
}

output "production_url" {
  description = "Production URL"
  value       = var.enable_https ? "https://${module.alb.alb_dns_name}" : "http://${module.alb.alb_dns_name}"
}

output "test_url" {
  description = "Test URL (your IP only)"
  value       = var.enable_test_listener ? "http://${module.alb.alb_dns_name}:${var.test_listener_port}" : "Test listener disabled"
}

output "service_endpoints" {
  description = "Service endpoints"
  value = {
    for name, svc in var.services :
    name => length(svc.host_headers) > 0 ? (
      var.enable_https ? "https://${svc.host_headers[0]}" : "http://${svc.host_headers[0]}"
    ) : "http://${module.alb.alb_dns_name}${svc.path_patterns[0]}"
  }
}

output "service_test_endpoints" {
  description = "Test endpoints for new version (your IP only, port 8080)"
  value = {
    for name, svc in var.services :
    name => length(svc.host_headers) > 0 ? (
      "http://${svc.host_headers[0]}:${var.test_listener_port}"
    ) : "http://${module.alb.alb_dns_name}:${var.test_listener_port}${svc.path_patterns[0]}"
  }
}

output "active_colors" {
  description = "Currently active color for each service"
  value = {
    for name, svc in module.services :
    name => svc.active_color
  }
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "ecs_cluster_id" {
  value = module.ecs_cluster.cluster_id
}
