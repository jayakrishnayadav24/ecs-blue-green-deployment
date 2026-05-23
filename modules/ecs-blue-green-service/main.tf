# ============================================================
# Blue-Green ECS Service Module
# Creates blue & green target groups, task definitions, services
# and ALB listener rules for traffic switching
# ============================================================

locals {
  blue_name  = "${var.project_name}-${var.service_name}-blue"
  green_name = "${var.project_name}-${var.service_name}-green"
}

# ============================================================
# TARGET GROUPS
# ============================================================

resource "aws_lb_target_group" "blue" {
  name        = "${var.project_name}-${var.service_name}-blue"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 15
    matcher             = "200"
    path                = var.health_check_path
    port                = "traffic-port"
    timeout             = 5
    unhealthy_threshold = 3
  }

  tags = merge(var.tags, {
    Name    = local.blue_name
    Color   = "blue"
    Service = var.service_name
  })
}

resource "aws_lb_target_group" "green" {
  name        = "${var.project_name}-${var.service_name}-green"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 15
    matcher             = "200"
    path                = var.health_check_path
    port                = "traffic-port"
    timeout             = 5
    unhealthy_threshold = 3
  }

  tags = merge(var.tags, {
    Name    = local.green_name
    Color   = "green"
    Service = var.service_name
  })
}

# ============================================================
# ALB LISTENER RULES
# ============================================================

# Production rule - routes to active color
resource "aws_lb_listener_rule" "production" {
  listener_arn = var.production_listener_arn
  priority     = var.listener_rule_priority

  action {
    type             = "forward"
    target_group_arn = var.active_color == "blue" ? aws_lb_target_group.blue.arn : aws_lb_target_group.green.arn
  }

  # Host-based routing (preferred if host_headers is set)
  dynamic "condition" {
    for_each = length(var.host_headers) > 0 ? [1] : []
    content {
      host_header {
        values = var.host_headers
      }
    }
  }

  # Path-based routing (fallback if no host_headers)
  dynamic "condition" {
    for_each = length(var.host_headers) == 0 && length(var.path_patterns) > 0 ? [1] : []
    content {
      path_pattern {
        values = var.path_patterns
      }
    }
  }
}

# Test rule - routes to INACTIVE color (so you can test new version)
resource "aws_lb_listener_rule" "test" {
  count        = var.enable_test_listener ? 1 : 0
  listener_arn = var.test_listener_arn
  priority     = var.listener_rule_priority

  action {
    type             = "forward"
    target_group_arn = var.active_color == "blue" ? aws_lb_target_group.green.arn : aws_lb_target_group.blue.arn
  }

  # Host-based routing (preferred if host_headers is set)
  dynamic "condition" {
    for_each = length(var.host_headers) > 0 ? [1] : []
    content {
      host_header {
        values = var.host_headers
      }
    }
  }

  # Path-based routing (fallback if no host_headers)
  dynamic "condition" {
    for_each = length(var.host_headers) == 0 && length(var.path_patterns) > 0 ? [1] : []
    content {
      path_pattern {
        values = var.path_patterns
      }
    }
  }
}

# ============================================================
# CLOUDWATCH LOG GROUPS
# ============================================================

resource "aws_cloudwatch_log_group" "blue" {
  name              = "/ecs/${var.project_name}/${var.service_name}-blue"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Color   = "blue"
    Service = var.service_name
  })
}

resource "aws_cloudwatch_log_group" "green" {
  name              = "/ecs/${var.project_name}/${var.service_name}-green"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Color   = "green"
    Service = var.service_name
  })
}

# ============================================================
# TASK DEFINITIONS
# ============================================================

resource "aws_ecs_task_definition" "blue" {
  family                   = local.blue_name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = var.execution_role_arn
  task_role_arn            = var.task_role_arn

  container_definitions = jsonencode([
    {
      name      = "${var.service_name}-blue"
      image     = var.blue_image
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          protocol      = "tcp"
        }
      ]

      entryPoint = length(var.blue_container_entrypoint) > 0 ? var.blue_container_entrypoint : null
      command    = length(var.blue_container_command) > 0 ? var.blue_container_command : null

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = "/ecs/${var.project_name}/${var.service_name}-blue"
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = merge(var.tags, {
    Name    = local.blue_name
    Color   = "blue"
    Service = var.service_name
  })
}

resource "aws_ecs_task_definition" "green" {
  family                   = local.green_name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = var.execution_role_arn
  task_role_arn            = var.task_role_arn

  container_definitions = jsonencode([
    {
      name      = "${var.service_name}-green"
      image     = var.green_image
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          protocol      = "tcp"
        }
      ]

      entryPoint = length(var.green_container_entrypoint) > 0 ? var.green_container_entrypoint : null
      command    = length(var.green_container_command) > 0 ? var.green_container_command : null

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = "/ecs/${var.project_name}/${var.service_name}-green"
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = merge(var.tags, {
    Name    = local.green_name
    Color   = "green"
    Service = var.service_name
  })
}

# ============================================================
# ECS SERVICES
# ============================================================

resource "aws_ecs_service" "blue" {
  name            = local.blue_name
  cluster         = var.cluster_id
  task_definition = aws_ecs_task_definition.blue.arn
  desired_count   = var.desired_count_blue
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.ecs_security_group_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.blue.arn
    container_name   = "${var.service_name}-blue"
    container_port   = var.container_port
  }

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # Ensure target group is attached to ALB via listener rule before creating service
  depends_on = [
    aws_lb_listener_rule.production,
    aws_lb_listener_rule.test
  ]

  tags = merge(var.tags, {
    Name    = local.blue_name
    Color   = "blue"
    Service = var.service_name
  })

  lifecycle {
    ignore_changes = [desired_count]
  }
}

resource "aws_ecs_service" "green" {
  name            = local.green_name
  cluster         = var.cluster_id
  task_definition = aws_ecs_task_definition.green.arn
  desired_count   = var.desired_count_green
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.ecs_security_group_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.green.arn
    container_name   = "${var.service_name}-green"
    container_port   = var.container_port
  }

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # Ensure target group is attached to ALB via listener rule before creating service
  depends_on = [
    aws_lb_listener_rule.production,
    aws_lb_listener_rule.test
  ]

  tags = merge(var.tags, {
    Name    = local.green_name
    Color   = "green"
    Service = var.service_name
  })

  lifecycle {
    ignore_changes = [desired_count]
  }
}
