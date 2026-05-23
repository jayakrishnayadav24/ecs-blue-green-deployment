output "blue_target_group_arn" {
  value = aws_lb_target_group.blue.arn
}

output "green_target_group_arn" {
  value = aws_lb_target_group.green.arn
}

output "blue_service_name" {
  value = aws_ecs_service.blue.name
}

output "green_service_name" {
  value = aws_ecs_service.green.name
}

output "blue_task_definition_arn" {
  value = aws_ecs_task_definition.blue.arn
}

output "green_task_definition_arn" {
  value = aws_ecs_task_definition.green.arn
}

output "active_color" {
  value = var.active_color
}

output "production_target_group_arn" {
  description = "The target group currently serving production traffic"
  value       = var.active_color == "blue" ? aws_lb_target_group.blue.arn : aws_lb_target_group.green.arn
}

output "test_target_group_arn" {
  description = "The target group serving test traffic (new version)"
  value       = var.active_color == "blue" ? aws_lb_target_group.green.arn : aws_lb_target_group.blue.arn
}
