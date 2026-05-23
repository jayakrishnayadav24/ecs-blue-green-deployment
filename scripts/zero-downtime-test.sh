#!/bin/bash
# ============================================================
# Zero Downtime Test Script
# Continuously curls the endpoint and logs any failures
# Run this WHILE doing terraform apply to prove zero downtime
# ============================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

if [ $# -lt 1 ]; then
    echo -e "${YELLOW}Usage:${NC}"
    echo "  $0 <url> [interval_seconds] [duration_seconds]"
    echo ""
    echo -e "${YELLOW}Examples:${NC}"
    echo "  $0 https://nginx.jayakrishnayadav.cloud"
    echo "  $0 https://nginx.jayakrishnayadav.cloud 0.5 120"
    echo "  $0 http://ALB_DNS_NAME:8080 1 60"
    echo ""
    echo -e "${YELLOW}Steps:${NC}"
    echo "  1. Run this script in one terminal"
    echo "  2. In another terminal, run: terraform apply -var-file=env/terraform.tfvars -lock=false"
    echo "  3. Watch this terminal - any failures will be highlighted in RED"
    exit 1
fi

URL=$1
INTERVAL=${2:-0.5}
DURATION=${3:-300}

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Zero Downtime Test${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "  URL:      ${URL}"
echo -e "  Interval: ${INTERVAL}s"
echo -e "  Duration: ${DURATION}s"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Run 'terraform apply' in another terminal now...${NC}"
echo -e "${YELLOW}Press Ctrl+C to stop${NC}"
echo ""

TOTAL=0
SUCCESS=0
FAIL=0
START_TIME=$(date +%s)
LAST_STATUS=""
LAST_BODY=""

while true; do
    CURRENT_TIME=$(date +%s)
    ELAPSED=$((CURRENT_TIME - START_TIME))

    if [ $ELAPSED -ge $DURATION ]; then
        break
    fi

    TIMESTAMP=$(date '+%H:%M:%S')
    
    # Curl with timeout, capture HTTP code and body
    RESPONSE=$(curl -s -o /tmp/bg_test_body.txt -w "%{http_code}" --connect-timeout 3 --max-time 5 "$URL" 2>/dev/null)
    BODY=$(cat /tmp/bg_test_body.txt 2>/dev/null)

    TOTAL=$((TOTAL + 1))

    if [ "$RESPONSE" == "200" ]; then
        SUCCESS=$((SUCCESS + 1))
        
        # Detect which version is being served
        if echo "$BODY" | grep -qi "GREEN"; then
            VERSION="GREEN"
            COLOR=$GREEN
        elif echo "$BODY" | grep -qi "BLUE"; then
            VERSION="BLUE"
            COLOR=$BLUE
        else
            VERSION="OK"
            COLOR=$GREEN
        fi

        echo -e "  [${TIMESTAMP}] ${COLOR}✓ HTTP ${RESPONSE} - Serving: ${VERSION}${NC} (request #${TOTAL})"
    else
        FAIL=$((FAIL + 1))
        echo -e "  [${TIMESTAMP}] ${RED}✗ HTTP ${RESPONSE} - FAILED!${NC} (request #${TOTAL}) ← DOWNTIME DETECTED"
        LAST_STATUS="FAIL"
    fi

    sleep "$INTERVAL"
done

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Results${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "  Total Requests: ${TOTAL}"
echo -e "  Successful:     ${GREEN}${SUCCESS}${NC}"
echo -e "  Failed:         ${RED}${FAIL}${NC}"
echo -e "  Duration:       ${DURATION}s"

if [ $FAIL -eq 0 ]; then
    echo ""
    echo -e "  ${GREEN}★ ZERO DOWNTIME CONFIRMED! ★${NC}"
    echo -e "  ${GREEN}  All ${TOTAL} requests succeeded during deployment.${NC}"
else
    echo ""
    DOWNTIME_PCT=$(echo "scale=2; $FAIL * 100 / $TOTAL" | bc 2>/dev/null || echo "?")
    echo -e "  ${RED}✗ DOWNTIME DETECTED: ${FAIL} failed requests (${DOWNTIME_PCT}%)${NC}"
fi
echo -e "${BLUE}========================================${NC}"

rm -f /tmp/bg_test_body.txt
exit $FAIL
