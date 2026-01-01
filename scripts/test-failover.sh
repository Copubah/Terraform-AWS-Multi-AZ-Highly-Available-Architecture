#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_test() {
    echo -e "${BLUE}[TEST]${NC} $1"
}

if [ ! -f "terraform.tfstate" ]; then
    log_error "No Terraform state file found. Please deploy infrastructure first."
    exit 1
fi

ALB_DNS=$(terraform output -raw alb_dns_name 2>/dev/null)
ASG_NAME=$(terraform output -raw autoscaling_group_name 2>/dev/null)

echo "=========================================="
echo "  High Availability Failover Test"
echo "=========================================="
echo ""

log_warn "This script will terminate one instance to test failover"
log_warn "The Auto Scaling Group will automatically launch a replacement"
echo ""

read -p "Do you want to proceed? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    log_warn "Test cancelled"
    exit 0
fi

echo ""
log_test "Step 1: Getting current instance list"

INSTANCES=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0].Instances[?HealthStatus==`Healthy`].InstanceId' \
    --output text)

INSTANCE_ARRAY=($INSTANCES)
INSTANCE_COUNT=${#INSTANCE_ARRAY[@]}

if [ "$INSTANCE_COUNT" -eq 0 ]; then
    log_error "No healthy instances found"
    exit 1
fi

log_info "Found $INSTANCE_COUNT healthy instances"

TARGET_INSTANCE=${INSTANCE_ARRAY[0]}
log_info "Target instance for termination: $TARGET_INSTANCE"

echo ""
log_test "Step 2: Testing application before termination"

for i in {1..5}; do
    RESPONSE=$(curl -s "http://$ALB_DNS" | grep -o "Instance ID: [a-z0-9-]*" || echo "Failed")
    echo "  Request $i: $RESPONSE"
    sleep 1
done

echo ""
log_test "Step 3: Terminating instance $TARGET_INSTANCE"

aws ec2 terminate-instances --instance-ids "$TARGET_INSTANCE" > /dev/null
log_info "Instance termination initiated"

echo ""
log_test "Step 4: Monitoring application availability during failover"
log_info "Making requests every 2 seconds for 60 seconds..."

SUCCESS_COUNT=0
FAIL_COUNT=0

for i in {1..30}; do
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://$ALB_DNS" --max-time 5 || echo "000")
    
    if [ "$HTTP_CODE" = "200" ]; then
        echo -e "  Request $i: ${GREEN}SUCCESS${NC} (HTTP $HTTP_CODE)"
        ((SUCCESS_COUNT++))
    else
        echo -e "  Request $i: ${RED}FAILED${NC} (HTTP $HTTP_CODE)"
        ((FAIL_COUNT++))
    fi
    
    sleep 2
done

echo ""
log_test "Step 5: Checking Auto Scaling Group status"

ASG_INFO=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0]')

CURRENT_INSTANCES=$(echo "$ASG_INFO" | jq -r '.Instances | length')
HEALTHY_INSTANCES=$(echo "$ASG_INFO" | jq -r '[.Instances[] | select(.HealthStatus=="Healthy")] | length')

echo "Current state:"
echo "  Total instances: $CURRENT_INSTANCES"
echo "  Healthy instances: $HEALTHY_INSTANCES"

echo ""
echo "=========================================="
echo "  Test Results"
echo "=========================================="
echo ""
echo "Availability during failover:"
echo "  Successful requests: $SUCCESS_COUNT/30"
echo "  Failed requests: $FAIL_COUNT/30"
echo "  Success rate: $(awk "BEGIN {printf \"%.1f\", ($SUCCESS_COUNT/30)*100}")%"
echo ""

if [ "$SUCCESS_COUNT" -ge 25 ]; then
    log_info "High availability test PASSED"
    log_info "Application remained available during instance failure"
else
    log_warn "High availability test showed degraded performance"
    log_warn "This may be normal during initial failover"
fi

echo ""
log_info "The Auto Scaling Group will launch a replacement instance"
log_info "Run ./scripts/check-health.sh to monitor recovery"
