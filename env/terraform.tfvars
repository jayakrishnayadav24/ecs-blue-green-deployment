# ============================================================
# CUSTOM BLUE-GREEN DEPLOYMENT - ALL CONFIGURATION
# Change values here to manage everything
# ============================================================

aws_region   = "us-east-1"
project_name = "bg-deploy"

# ============================================================
# VPC Configuration
# ============================================================

vpc_cidr           = "10.0.0.0/16"
public_subnets     = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnets    = ["10.0.3.0/24", "10.0.4.0/24"]
availability_zones = ["us-east-1a", "us-east-1b"]

# ============================================================
# ALB & Listener Configuration
# ============================================================

enable_https        = true
acm_certificate_arn = "arn:aws:acm:us-east-1:863570158116:certificate/abd4cdd8-6bcc-4d10-adda-13ac331c8372"

enable_test_listener = true
test_listener_port   = 8080

# Company/own IPs - used for test listener (port 8080) AND canary on production port
test_listener_allowed_cidrs = [
  "205.254.168.154/32"
]

# Canary IPs - these IPs see the NEW version on production port
# when activate_canary = true for a service
canary_source_ips = [
  "205.254.168.154/32"
]

# ============================================================
# Route53 (disabled - manage DNS manually)
# ============================================================

enable_route53 = false
hosted_zone_id = ""
domain_name    = "jayakrishnayadav.cloud"

# ============================================================
# ECS Configuration
# ============================================================

container_insights = false

# ============================================================
# SERVICES - Blue-Green + Canary Deployment
#
# ZERO DOWNTIME DEPLOYMENT WORKFLOW:
# ─────────────────────────────────────────────────────────────
# Step 1: Normal state (only blue running)
#   enable_canary=false, activate_canary=false, promote_to_all=false
#   → Blue runs, Green = 0 tasks. Everyone sees BLUE.
#
# Step 2: Spin up green (enable_canary=true) → terraform apply
#   → Green tasks start. NO traffic routed to green yet.
#   → Everyone still sees BLUE (no downtime).
#   → Wait for green to be healthy (check ECS console or target group health).
#
# Step 3: Route your IPs to green (activate_canary=true) → terraform apply
#   → Your IPs now see GREEN on production port.
#   → Everyone else still sees BLUE.
#   → Test the new version from your IP.
#
# Step 4: Promote to all (promote_to_all=true) → terraform apply
#   → ALL traffic goes to GREEN. Blue scales to 0.
#   → Zero downtime - green was already healthy.
#
# Rollback: Set promote_to_all=false, activate_canary=false, enable_canary=false
#   → Traffic goes back to BLUE, green scales to 0.
# ─────────────────────────────────────────────────────────────
# ============================================================

services = {

  # ─────────────────────────────────────────────────────────
  # NGINX SERVICE → nginx.jayakrishnayadav.cloud
  # ─────────────────────────────────────────────────────────
  "nginx" = {
    active_color           = "blue"
    enable_canary          = true  # Step 2: set true to spin up green
    activate_canary        = true   # Step 3: set true AFTER green is healthy
    promote_to_all         = true   # Step 4: set true to switch all traffic
    listener_rule_priority = 100
    host_headers           = ["nginx.jayakrishnayadav.cloud"]
    path_patterns          = []
    health_check_path      = "/"
    container_port         = 80
    cpu                    = 256
    memory                 = 512
    desired_count_blue     = 2
    desired_count_green    = 2

    blue_image  = "nginx:alpine"
    green_image = "nginx:alpine"

    blue_container_entrypoint = ["sh", "-c"]
    blue_container_command = [
      "echo '<html><body style=\"background-color:#1a73e8;color:white;text-align:center;padding:50px;font-family:Arial,sans-serif;\"><h1>NGINX Service</h1><h2 style=\"background:rgba(255,255,255,0.2);display:inline-block;padding:10px 30px;border-radius:50px;\">BLUE - v1.0 (Stable)</h2><p>Production Release</p><p>Host: nginx.jayakrishnayadav.cloud</p><hr style=\"border-color:rgba(255,255,255,0.3);\"><p><small>Custom Blue-Green Deployment | No CodeDeploy</small></p></body></html>' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"
    ]

    green_container_entrypoint = ["sh", "-c"]
    green_container_command = [
      "echo '<html><body style=\"background-color:#0f9d58;color:white;text-align:center;padding:50px;font-family:Arial,sans-serif;\"><h1>NGINX Service</h1><h2 style=\"background:rgba(255,255,255,0.2);display:inline-block;padding:10px 30px;border-radius:50px;\">GREEN - v2.0 (New)</h2><p>Latest Release with New Features</p><p>Host: nginx.jayakrishnayadav.cloud</p><hr style=\"border-color:rgba(255,255,255,0.3);\"><p><small>Custom Blue-Green Deployment | No CodeDeploy</small></p></body></html>' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"
    ]
  }

  # ─────────────────────────────────────────────────────────
  # APACHE SERVICE → apache.jayakrishnayadav.cloud
  # ─────────────────────────────────────────────────────────
  "apache" = {
    active_color           = "blue"
    enable_canary          = true   # Step 2: set true to spin up green
    activate_canary        = true   # Step 3: set true AFTER green is healthy
    promote_to_all         = true   # Step 4: set true to switch all traffic
    listener_rule_priority = 200
    host_headers           = ["apache.jayakrishnayadav.cloud"]
    path_patterns          = []
    health_check_path      = "/"
    container_port         = 80
    cpu                    = 256
    memory                 = 512
    desired_count_blue     = 2
    desired_count_green    = 2

    blue_image  = "httpd:2.4-alpine"
    green_image = "httpd:2.4-alpine"

    blue_container_entrypoint = ["sh", "-c"]
    blue_container_command = [
      "echo '<html><body style=\"background-color:#1a73e8;color:white;text-align:center;padding:50px;font-family:Arial,sans-serif;\"><h1>Apache HTTPD Service</h1><h2 style=\"background:rgba(255,255,255,0.2);display:inline-block;padding:10px 30px;border-radius:50px;\">BLUE - v1.0 (Stable)</h2><p>Production Release</p><p>Host: apache.jayakrishnayadav.cloud</p><hr style=\"border-color:rgba(255,255,255,0.3);\"><p><small>Custom Blue-Green Deployment | No CodeDeploy</small></p></body></html>' > /usr/local/apache2/htdocs/index.html && httpd-foreground"
    ]

    green_container_entrypoint = ["sh", "-c"]
    green_container_command = [
      "echo '<html><body style=\"background-color:#0f9d58;color:white;text-align:center;padding:50px;font-family:Arial,sans-serif;\"><h1>Apache HTTPD Service</h1><h2 style=\"background:rgba(255,255,255,0.2);display:inline-block;padding:10px 30px;border-radius:50px;\">GREEN - v2.0 (New)</h2><p>Latest Release with New Features</p><p>Host: apache.jayakrishnayadav.cloud</p><hr style=\"border-color:rgba(255,255,255,0.3);\"><p><small>Custom Blue-Green Deployment | No CodeDeploy</small></p></body></html>' > /usr/local/apache2/htdocs/index.html && httpd-foreground"
    ]
  }

  # ─────────────────────────────────────────────────────────
  # CUSTOM HTML APP SERVICE → app.jayakrishnayadav.cloud
  # ─────────────────────────────────────────────────────────
  "custom-app" = {
    active_color           = "blue"
    enable_canary          = false   # Step 2: set true to spin up green
    activate_canary        = false   # Step 3: set true AFTER green is healthy
    promote_to_all         = false   # Step 4: set true to switch all traffic
    listener_rule_priority = 300
    host_headers           = ["app.jayakrishnayadav.cloud"]
    path_patterns          = []
    health_check_path      = "/"
    container_port         = 80
    cpu                    = 256
    memory                 = 512
    desired_count_blue     = 2
    desired_count_green    = 2

    blue_image  = "nginx:alpine"
    green_image = "nginx:alpine"

    blue_container_entrypoint = ["sh", "-c"]
    blue_container_command = [
      "echo '<!DOCTYPE html><html><head><title>Custom App - Blue</title><style>*{margin:0;padding:0;box-sizing:border-box}body{font-family:Segoe UI,sans-serif;background:linear-gradient(135deg,#1a73e8,#0d47a1);min-height:100vh;display:flex;align-items:center;justify-content:center;color:white}.container{text-align:center;padding:40px;background:rgba(255,255,255,0.1);border-radius:20px;backdrop-filter:blur(10px)}h1{font-size:2.5em;margin-bottom:20px}.version{font-size:1.5em;background:rgba(255,255,255,0.2);padding:10px 30px;border-radius:50px;display:inline-block;margin:10px 0}.info{margin-top:20px;opacity:0.8}</style></head><body><div class=\"container\"><h1>Custom Application</h1><div class=\"version\">BLUE - Version 1.0</div><p class=\"info\">Stable Production Release</p><p class=\"info\">Host: app.jayakrishnayadav.cloud</p><p class=\"info\">Custom Blue-Green Deployment | No CodeDeploy</p></div></body></html>' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"
    ]

    green_container_entrypoint = ["sh", "-c"]
    green_container_command = [
      "echo '<!DOCTYPE html><html><head><title>Custom App - Green</title><style>*{margin:0;padding:0;box-sizing:border-box}body{font-family:Segoe UI,sans-serif;background:linear-gradient(135deg,#0f9d58,#1b5e20);min-height:100vh;display:flex;align-items:center;justify-content:center;color:white}.container{text-align:center;padding:40px;background:rgba(255,255,255,0.1);border-radius:20px;backdrop-filter:blur(10px)}h1{font-size:2.5em;margin-bottom:20px}.version{font-size:1.5em;background:rgba(255,255,255,0.2);padding:10px 30px;border-radius:50px;display:inline-block;margin:10px 0}.info{margin-top:20px;opacity:0.8}.badge{background:#ff6f00;padding:5px 15px;border-radius:20px;font-size:0.8em;display:inline-block;margin-top:10px}</style></head><body><div class=\"container\"><h1>Custom Application</h1><div class=\"version\">GREEN - Version 2.0</div><span class=\"badge\">NEW RELEASE</span><p class=\"info\">Latest Features and Improvements</p><p class=\"info\">Host: app.jayakrishnayadav.cloud</p><p class=\"info\">Custom Blue-Green Deployment | No CodeDeploy</p></div></body></html>' > /usr/share/nginx/html/index.html && nginx -g 'daemon off;'"
    ]
  }
}

# ============================================================
# Tags
# ============================================================

tags = {
  Environment = "dev"
  ManagedBy   = "terraform"
  Project     = "blue-green-deployment"
}
