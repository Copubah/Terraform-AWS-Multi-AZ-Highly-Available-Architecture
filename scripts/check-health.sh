#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

if [ ! -f "terraform.tfstate" ]; then
    log_error "No Terraform state file found. Please deploy infrastructure first."
    exit 1
fi

ALB_DNS=$(terraform output -raw alb_dns_name 2>/dev/null)
ASG_NAME=$(terraform output -raw autoscaling_group_name 2>/dev/null)

if [ -z "$ALB_DNS" ] || [ -z "$ASG_NAME" ]; then
    log_error "Could not retrieve outputs from Terraform state"
    exit 1
fi

echo "=========================================="
echo "  Infrastructure Health Check"
echo "=========================================="
echo ""

log_info "Auto Scaling Group: $ASG_NAME"
echo ""

ASG_INFO=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0]' 2>/dev/null)

if [ -z "$ASG_INFO" ]; then
    log_error "Could not retrieve Auto Scaling Group information"
    exit 1
fi

DESIRED=$(echo "$ASG_INFO" | jq -r '.DesiredCapacity')
MIN=$(echo "$ASG_INFO" | jq -r '.MinSize')
MAX=$(echo "$ASG_INFO" | jq -r '.MaxSize')
INSTANCES=$(echo "$ASG_INFO" | jq -r '.Instances | length')
HEALTHY=$(echo "$ASG_INFO" | jq -r '[.Instances[] | select(.HealthStatus=="Healthy")] | length')

echo "Capacity:"
echo "  Desired: $DESIRED"
echo "  Min: $MIN"
echo "  Max: $MAX"
echo ""
echo "Instances:"
echo "  Total: $INSTANCES"
echo "  Healthy: $HEALTHY"
echo ""

if [ "$HEALTHY" -eq "$DESIRED" ]; then
    log_info "All instances are healthy"
else
    log_warn "Not all instances are healthy yet ($HEALTHY/$DESIRED)"
fi

echo ""
log_info "Instance Details:"
echo "$ASG_INFO" | jq -r '.Instances[] | "  Instance: \(.InstanceId) | AZ: \(.AvailabilityZone) | Health: \(.HealthStatus) | Lifecycle: \(.LifecycleState)"'

echo ""
log_info "Testing ALB endpoint: http://$ALB_DNS"
echo ""

HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://$ALB_DNS" --max-time 10 || echo "000")

if [ "$HTTP_CODE" = "200" ]; then
    log_info "ALB is responding successfully (HTTP $HTTP_CODE)"
    echo ""
    log_info "Application is accessible at: http://$ALB_DNS"
else
    log_error "ALB is not responding correctly (HTTP $HTTP_CODE)"
    log_warn "Instances may still be initializing. Wait a few minutes and try again."
fi
