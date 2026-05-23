terraform {
  required_version = ">= 1.0"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ============================================================
# VPC
# ============================================================

module "vpc" {
  source = "./modules/vpc"

  project_name       = var.project_name
  vpc_cidr           = var.vpc_cidr
  public_subnets     = var.public_subnets
  private_subnets    = var.private_subnets
  availability_zones = var.availability_zones
  tags               = var.tags
}

# ============================================================
# IAM
# ============================================================

module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  tags         = var.tags
}

# ============================================================
# ALB
# ============================================================

module "alb" {
  source = "./modules/alb"

  project_name                = var.project_name
  vpc_id                      = module.vpc.vpc_id
  public_subnet_ids           = module.vpc.public_subnet_ids
  enable_test_listener        = var.enable_test_listener
  test_listener_port          = var.test_listener_port
  test_listener_allowed_cidrs = var.test_listener_allowed_cidrs
  enable_https                = var.enable_https
  acm_certificate_arn         = var.acm_certificate_arn
  tags                        = var.tags
}

# ============================================================
# ECS CLUSTER
# ============================================================

module "ecs_cluster" {
  source = "./modules/ecs-cluster"

  project_name          = var.project_name
  vpc_id                = module.vpc.vpc_id
  alb_security_group_id = module.alb.alb_security_group_id
  container_insights    = var.container_insights
  tags                  = var.tags
}

# ============================================================
# BLUE-GREEN SERVICES (driven by var.services map)
# ============================================================

module "services" {
  source   = "./modules/ecs-blue-green-service"
  for_each = var.services

  project_name            = var.project_name
  service_name            = each.key
  cluster_id              = module.ecs_cluster.cluster_id
  vpc_id                  = module.vpc.vpc_id
  private_subnet_ids      = module.vpc.private_subnet_ids
  ecs_security_group_id   = module.ecs_cluster.ecs_tasks_security_group_id
  execution_role_arn      = module.iam.ecs_task_execution_role_arn
  task_role_arn           = module.iam.ecs_task_role_arn
  production_listener_arn = module.alb.production_listener_arn
  test_listener_arn       = module.alb.test_listener_arn
  enable_test_listener    = var.enable_test_listener
  aws_region              = var.aws_region

  # Service-specific config from tfvars
  active_color               = each.value.active_color
  enable_canary              = each.value.enable_canary
  activate_canary            = each.value.activate_canary
  canary_source_ips          = var.canary_source_ips
  promote_to_all             = each.value.promote_to_all
  listener_rule_priority     = each.value.listener_rule_priority
  path_patterns              = each.value.path_patterns
  host_headers               = each.value.host_headers
  health_check_path          = each.value.health_check_path
  container_port             = each.value.container_port
  cpu                        = each.value.cpu
  memory                     = each.value.memory
  desired_count_blue         = each.value.desired_count_blue
  desired_count_green        = each.value.desired_count_green
  blue_image                 = each.value.blue_image
  green_image                = each.value.green_image
  blue_container_command     = each.value.blue_container_command
  green_container_command    = each.value.green_container_command
  blue_container_entrypoint  = each.value.blue_container_entrypoint
  green_container_entrypoint = each.value.green_container_entrypoint

  tags = var.tags
}

# ============================================================
# ROUTE53 DNS RECORDS (disabled - manage DNS manually)
# ============================================================

# module "route53" {
#   source = "./modules/route53"
#   count  = var.enable_route53 ? 1 : 0
#
#   hosted_zone_id = var.hosted_zone_id
#   records        = [for name, svc in var.services : "${name}.${var.domain_name}" if length(svc.host_headers) > 0]
#   alb_dns_name   = module.alb.alb_dns_name
#   alb_zone_id    = module.alb.alb_zone_id
# }
