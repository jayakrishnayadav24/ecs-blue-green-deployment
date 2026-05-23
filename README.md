# Custom Blue-Green Deployment on ECS (No CodeDeploy)

Fully modularized Terraform setup for blue-green deployments on ECS Fargate. Everything is managed from `terraform.tfvars`.

## Architecture

```
                         ┌──────────────────────────────────────────┐
                         │              ALB                          │
                         │                                          │
                         │  Port 80 (Production)  Port 8080 (Test)  │
                         └─────────┬──────────────────┬─────────────┘
                                   │                  │
                    ┌──────────────┼──────────────────┼──────────────┐
                    │              │                  │              │
          ┌─────────────────┐     │     ┌─────────────────────┐    │
          │ Listener Rules  │     │     │ Listener Rules      │    │
          │ /nginx → BLUE TG│     │     │ /nginx → GREEN TG   │    │
          │ /apache→ BLUE TG│     │     │ /apache→ GREEN TG   │    │
          │ /app  → BLUE TG │     │     │ /app  → GREEN TG    │    │
          └────────┬────────┘     │     └────────┬────────────┘    │
                   │              │              │                  │
          ┌────────▼────────┐     │     ┌────────▼────────────┐    │
          │ BLUE Services   │     │     │ GREEN Services       │    │
          │ (ECS Fargate)   │     │     │ (ECS Fargate)        │    │
          │ Stable v1.0     │     │     │ New v2.0             │    │
          └─────────────────┘     │     └──────────────────────┘    │
                                  │                                  │
                                  └──────────────────────────────────┘
```

## Services

| Service | Image | Blue Page | Green Page | Path |
|---------|-------|-----------|------------|------|
| Nginx | nginx:alpine | Blue styled HTML | Green styled HTML | `/nginx` |
| Apache | httpd:2.4-alpine | Blue styled HTML | Green styled HTML | `/apache` |
| Custom App | nginx:alpine | Custom blue app | Custom green app | `/app`, `/` |

## How It Works (No CodeDeploy)

1. **Both Blue and Green ECS services run simultaneously** with separate target groups
2. **Production listener (port 80)** → routes to the `active_color` target group
3. **Test listener (port 8080)** → routes to the INACTIVE color (new version), restricted to your IP
4. **Switching** = changing `active_color` in tfvars → `terraform apply` (instant, zero-downtime)
5. **Rollback** = flip `active_color` back → `terraform apply` (instant)

## Quick Start

```bash
# 1. Edit terraform.tfvars - set your IP in test_listener_allowed_cidrs
vim terraform.tfvars

# 2. Initialize and deploy
terraform init
terraform plan
terraform apply

# 3. Get URLs
terraform output
```

## Deployment Workflow

### Step 1: Initial Deploy (both blue and green run)
```bash
terraform init
terraform apply
```

### Step 2: Test new version from your IP
```bash
# Port 8080 shows the GREEN (new) version - only your IP can access
curl http://<ALB_DNS>:8080/nginx
curl http://<ALB_DNS>:8080/apache
curl http://<ALB_DNS>:8080/app

# Or use the script
./scripts/deploy.sh test
```

### Step 3: Switch production traffic (zero downtime)
```bash
# Switch all services
./scripts/deploy.sh switch-all

# Or switch one at a time
./scripts/deploy.sh switch nginx
./scripts/deploy.sh switch apache
./scripts/deploy.sh switch custom-app
```

### Step 4: Rollback if needed (instant)
```bash
./scripts/deploy.sh rollback-all
# or
./scripts/deploy.sh rollback nginx
```

## Managing Everything from terraform.tfvars

All configuration lives in `terraform.tfvars`:

```hcl
# Switch traffic for a service - just change active_color:
services = {
  "nginx" = {
    active_color = "green"   # ← Change this from "blue" to "green"
    ...
  }
}
```

Then run `terraform apply` - the ALB listener rule instantly points to the new target group.

### Adding a New Service

Just add a new entry to the `services` map in `terraform.tfvars`:

```hcl
services = {
  # ... existing services ...

  "my-new-service" = {
    active_color           = "blue"
    listener_rule_priority = 400
    path_patterns          = ["/my-service", "/my-service/*"]
    health_check_path      = "/"
    container_port         = 80
    cpu                    = 256
    memory                 = 512
    desired_count_blue     = 2
    desired_count_green    = 2
    blue_image             = "nginx:alpine"
    green_image            = "nginx:alpine"
    blue_container_entrypoint  = ["sh", "-c"]
    blue_container_command     = ["echo 'Blue v1' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"]
    green_container_entrypoint = ["sh", "-c"]
    green_container_command    = ["echo 'Green v2' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"]
  }
}
```

## File Structure

```
.
├── main.tf                              # Root module - wires everything together
├── variables.tf                         # All input variables
├── outputs.tf                           # URLs and status outputs
├── terraform.tfvars                     # ★ ALL CONFIGURATION HERE ★
├── .gitignore
├── modules/
│   ├── vpc/                             # VPC, subnets, NAT, route tables
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── iam/                             # ECS execution & task roles
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── alb/                             # ALB, security group, listeners
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── ecs-cluster/                     # ECS cluster & task security group
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── ecs-blue-green-service/          # ★ Core module - per-service blue/green
│       ├── main.tf                      #   Target groups, task defs, services, rules
│       ├── variables.tf
│       └── outputs.tf
└── scripts/
    └── deploy.sh                        # CLI tool for switching/rollback
```

## Key Design Decisions

- **No CodeDeploy** - Traffic switching is purely ALB listener rule → target group pointer change
- **Both versions always running** - Switching is instant (no waiting for tasks to start)
- **IP-restricted testing** - Port 8080 security group only allows your configured CIDRs
- **Per-service control** - Each service can be switched independently
- **Fully driven from tfvars** - Add/remove/configure services without touching module code
- **for_each on services map** - Adding a service is just adding a map entry
