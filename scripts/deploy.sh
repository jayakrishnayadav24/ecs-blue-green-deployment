#!/bin/bash
# ============================================================
# Custom Blue-Green Deployment Script (No CodeDeploy)
# Manages traffic switching via ALB listener rules
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(dirname "$SCRIPT_DIR")"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Custom Blue-Green Deployment Tool${NC}"
echo -e "${BLUE}  (No CodeDeploy - ALB Target Group Swap)${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

if [ $# -lt 1 ]; then
    echo -e "${YELLOW}Usage:${NC}"
    echo "  $0 <action> [service]"
    echo ""
    echo -e "${YELLOW}Actions:${NC}"
    echo "  status              - Show current deployment status"
    echo "  test                - Test new version via test listener"
    echo "  switch-all          - Switch ALL services to new version"
    echo "  switch <service>    - Switch one service (nginx|apache|custom-app)"
    echo "  rollback-all        - Rollback ALL services to previous version"
    echo "  rollback <service>  - Rollback one service"
    echo "  health              - Run health checks on all services"
    echo ""
    echo -e "${YELLOW}Examples:${NC}"
    echo "  $0 status"
    echo "  $0 test"
    echo "  $0 switch nginx"
    echo "  $0 switch-all"
    echo "  $0 rollback apache"
    echo "  $0 rollback-all"
    exit 1
fi

ACTION=$1
SERVICE=$2

cd "$TERRAFORM_DIR"

get_alb_dns() {
    terraform output -raw alb_dns_name 2>/dev/null || echo "UNKNOWN"
}

get_active_color() {
    local svc=$1
    terraform output -json active_colors 2>/dev/null | jq -r ".${svc}" 2>/dev/null || echo "unknown"
}

get_inactive_color() {
    local current=$1
    if [ "$current" == "blue" ]; then echo "green"; else echo "blue"; fi
}

status() {
    echo -e "${BLUE}Current Deployment Status:${NC}"
    echo "─────────────────────────────────────────────"

    ALB_DNS=$(get_alb_dns)
    TEST_PORT=$(terraform output -raw test_url 2>/dev/null | grep -oP ':\K[0-9]+' || echo "8080")

    for svc in nginx apache custom-app; do
        COLOR=$(get_active_color "$svc")
        if [ "$COLOR" == "blue" ]; then
            echo -e "  ${svc}:  \t${BLUE}■ BLUE${NC} (production) | ${GREEN}■ GREEN${NC} (test/new)"
        else
            echo -e "  ${svc}:  \t${GREEN}■ GREEN${NC} (production) | ${BLUE}■ BLUE${NC} (test/new)"
        fi
    done

    echo "─────────────────────────────────────────────"
    echo -e "  ALB:        ${ALB_DNS}"
    echo -e "  Production: http://${ALB_DNS}"
    echo -e "  Test:       http://${ALB_DNS}:8080 (your IP only)"
    echo ""
    echo -e "  ${YELLOW}Service Paths:${NC}"
    echo -e "    /nginx   → Nginx service"
    echo -e "    /apache  → Apache service"
    echo -e "    /app or / → Custom App"
    echo ""
}

test_services() {
    ALB_DNS=$(get_alb_dns)
    echo -e "${YELLOW}Testing NEW version via test listener (port 8080)...${NC}"
    echo -e "${YELLOW}(Only accessible from your whitelisted IP)${NC}"
    echo ""

    for path in "/nginx" "/apache" "/app"; do
        echo -n "  Testing http://${ALB_DNS}:8080${path} ... "
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "http://${ALB_DNS}:8080${path}" 2>/dev/null || echo "000")
        if [ "$HTTP_CODE" == "200" ]; then
            echo -e "${GREEN}✓ OK (HTTP $HTTP_CODE)${NC}"
        elif [ "$HTTP_CODE" == "000" ]; then
            echo -e "${YELLOW}⚠ TIMEOUT (check IP whitelist in tfvars)${NC}"
        else
            echo -e "${RED}✗ FAILED (HTTP $HTTP_CODE)${NC}"
        fi
    done

    echo ""
    echo -e "${YELLOW}If all services look good, run:${NC}"
    echo -e "  $0 switch-all     (switch all services)"
    echo -e "  $0 switch nginx   (switch one service)"
}

switch_service() {
    local svc=$1
    local current=$(get_active_color "$svc")
    local new_color=$(get_inactive_color "$current")

    echo -e "${GREEN}Switching ${svc}: ${current} → ${new_color}${NC}"

    # Read current tfvars and update the active_color for this service
    # We use terraform apply with -var override
    cd "$TERRAFORM_DIR"

    # Build the services variable with updated color
    # Use sed to update the tfvars file directly
    if [[ "$OSTYPE" == "darwin"* ]]; then
        sed -i '' "s/\"${svc}\".*=.*{/&/" "$TERRAFORM_DIR/terraform.tfvars"
    fi

    # Simpler approach: use terraform apply with targeted variable
    # We need to modify the tfvars file
    sed -i "0,/active_color.*=.*\"${current}\"/s/active_color.*=.*\"${current}\"/active_color           = \"${new_color}\"/" "$TERRAFORM_DIR/terraform.tfvars"

    echo -e "${YELLOW}Updated terraform.tfvars for ${svc}. Running terraform apply...${NC}"
    terraform apply -auto-approve

    echo ""
    echo -e "${GREEN}✓ ${svc} switched to ${new_color}!${NC}"
}

switch_all() {
    echo -e "${GREEN}Switching ALL services to new version...${NC}"
    echo -e "${YELLOW}This updates production traffic with ZERO downtime.${NC}"
    echo ""
    read -p "Are you sure? (y/N): " confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        echo "Aborted."
        exit 0
    fi

    # Flip all active_color values in tfvars
    for svc in nginx apache custom-app; do
        current=$(get_active_color "$svc")
        new_color=$(get_inactive_color "$current")
        # Update in tfvars - find the service block and change active_color
        sed -i "/\"${svc}\"/,/^  }/{s/active_color.*=.*\"${current}\"/active_color           = \"${new_color}\"/}" "$TERRAFORM_DIR/terraform.tfvars"
    done

    echo -e "${YELLOW}Running terraform apply...${NC}"
    terraform apply -auto-approve

    echo ""
    echo -e "${GREEN}✓ All services switched!${NC}"
    status
}

rollback_service() {
    local svc=$1
    echo -e "${RED}Rolling back ${svc}...${NC}"
    switch_service "$svc"
}

rollback_all() {
    echo -e "${RED}Rolling back ALL services to previous version...${NC}"
    echo ""
    read -p "Are you sure? (y/N): " confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        echo "Aborted."
        exit 0
    fi

    for svc in nginx apache custom-app; do
        current=$(get_active_color "$svc")
        new_color=$(get_inactive_color "$current")
        sed -i "/\"${svc}\"/,/^  }/{s/active_color.*=.*\"${current}\"/active_color           = \"${new_color}\"/}" "$TERRAFORM_DIR/terraform.tfvars"
    done

    echo -e "${YELLOW}Running terraform apply...${NC}"
    terraform apply -auto-approve

    echo ""
    echo -e "${BLUE}✓ All services rolled back!${NC}"
    status
}

health_check() {
    ALB_DNS=$(get_alb_dns)
    echo "─────────────────────────────────────────────"
    echo "  Health Check - All Services"
    echo "  ALB: $ALB_DNS"
    echo "─────────────────────────────────────────────"
    echo ""

    FAILED=0

    echo -e "${YELLOW}Production (Port 80):${NC}"
    for path in "/nginx" "/apache" "/app"; do
        echo -n "  http://${ALB_DNS}${path} → "
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "http://${ALB_DNS}${path}" 2>/dev/null || echo "000")
        if [ "$HTTP_CODE" == "200" ]; then
            echo -e "${GREEN}✓ OK${NC}"
        else
            echo -e "${RED}✗ FAILED (HTTP $HTTP_CODE)${NC}"
            FAILED=$((FAILED + 1))
        fi
    done

    echo ""
    echo -e "${YELLOW}Test Listener (Port 8080):${NC}"
    for path in "/nginx" "/apache" "/app"; do
        echo -n "  http://${ALB_DNS}:8080${path} → "
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "http://${ALB_DNS}:8080${path}" 2>/dev/null || echo "000")
        if [ "$HTTP_CODE" == "200" ]; then
            echo -e "${GREEN}✓ OK${NC}"
        elif [ "$HTTP_CODE" == "000" ]; then
            echo -e "${YELLOW}⚠ TIMEOUT (IP not whitelisted?)${NC}"
        else
            echo -e "${RED}✗ FAILED (HTTP $HTTP_CODE)${NC}"
            FAILED=$((FAILED + 1))
        fi
    done

    echo ""
    echo "─────────────────────────────────────────────"
    if [ $FAILED -eq 0 ]; then
        echo -e "${GREEN}  All production checks passed!${NC}"
    else
        echo -e "${RED}  $FAILED check(s) failed!${NC}"
    fi
    echo "─────────────────────────────────────────────"
    exit $FAILED
}

# Execute
case $ACTION in
    status)     status ;;
    test)       test_services ;;
    switch-all) switch_all ;;
    switch)
        if [ -z "$SERVICE" ]; then
            echo -e "${RED}Error: specify service name (nginx|apache|custom-app)${NC}"
            exit 1
        fi
        switch_service "$SERVICE"
        ;;
    rollback-all) rollback_all ;;
    rollback)
        if [ -z "$SERVICE" ]; then
            echo -e "${RED}Error: specify service name (nginx|apache|custom-app)${NC}"
            exit 1
        fi
        rollback_service "$SERVICE"
        ;;
    health) health_check ;;
    *)
        echo -e "${RED}Unknown action: $ACTION${NC}"
        exit 1
        ;;
esac
