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

ASG_NAME=$(terraform output -raw autoscaling_group_name 2>/dev/null)

echo "=========================================="
echo "  Update Auto Scaling Group Capacity"
echo "=========================================="
echo ""

ASG_INFO=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0]')

CURRENT_MIN=$(echo "$ASG_INFO" | jq -r '.MinSize')
CURRENT_MAX=$(echo "$ASG_INFO" | jq -r '.MaxSize')
CURRENT_DESIRED=$(echo "$ASG_INFO" | jq -r '.DesiredCapacity')

echo "Current capacity:"
echo "  Min: $CURRENT_MIN"
echo "  Max: $CURRENT_MAX"
echo "  Desired: $CURRENT_DESIRED"
echo ""

read -p "Enter new minimum size [$CURRENT_MIN]: " NEW_MIN
NEW_MIN=${NEW_MIN:-$CURRENT_MIN}

read -p "Enter new maximum size [$CURRENT_MAX]: " NEW_MAX
NEW_MAX=${NEW_MAX:-$CURRENT_MAX}

read -p "Enter new desired capacity [$CURRENT_DESIRED]: " NEW_DESIRED
NEW_DESIRED=${NEW_DESIRED:-$CURRENT_DESIRED}

if [ "$NEW_MIN" -gt "$NEW_MAX" ]; then
    log_error "Minimum size cannot be greater than maximum size"
    exit 1
fi

if [ "$NEW_DESIRED" -lt "$NEW_MIN" ] || [ "$NEW_DESIRED" -gt "$NEW_MAX" ]; then
    log_error "Desired capacity must be between minimum and maximum"
    exit 1
fi

echo ""
echo "New capacity:"
echo "  Min: $NEW_MIN"
echo "  Max: $NEW_MAX"
echo "  Desired: $NEW_DESIRED"
echo ""

read -p "Apply these changes? (yes/no): " confirm

if [ "$confirm" = "yes" ]; then
    log_info "Updating Auto Scaling Group..."
    
    aws autoscaling update-auto-scaling-group \
        --auto-scaling-group-name "$ASG_NAME" \
        --min-size "$NEW_MIN" \
        --max-size "$NEW_MAX" \
        --desired-capacity "$NEW_DESIRED"
    
    log_info "Auto Scaling Group updated successfully"
    log_info "Run ./scripts/check-health.sh to monitor the changes"
else
    log_warn "Update cancelled"
fi
