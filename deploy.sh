#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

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

check_prerequisites() {
    log_info "Checking prerequisites..."
    
    if ! command -v terraform &> /dev/null; then
        log_error "Terraform is not installed. Please install Terraform >= 1.0"
        exit 1
    fi
    
    if ! command -v aws &> /dev/null; then
        log_error "AWS CLI is not installed. Please install AWS CLI"
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        log_error "AWS credentials are not configured. Please configure AWS CLI"
        exit 1
    fi
    
    log_info "Prerequisites check passed"
}

init_terraform() {
    log_info "Initializing Terraform..."
    terraform init
}

validate_terraform() {
    log_info "Validating Terraform configuration..."
    terraform validate
}

plan_terraform() {
    log_info "Planning Terraform deployment..."
    terraform plan -out=tfplan
}

apply_terraform() {
    log_info "Applying Terraform configuration..."
    terraform apply tfplan
    rm -f tfplan
}

show_outputs() {
    log_info "Deployment completed successfully!"
    echo ""
    log_info "Application URL:"
    terraform output -raw application_url
    echo ""
    echo ""
    log_info "ALB DNS Name:"
    terraform output -raw alb_dns_name
    echo ""
    echo ""
    log_warn "Note: It may take a few minutes for instances to become healthy"
    log_info "You can check the status with: ./scripts/check-health.sh"
}

main() {
    echo "=========================================="
    echo "  AWS HA Infrastructure Deployment"
    echo "=========================================="
    echo ""
    
    check_prerequisites
    init_terraform
    validate_terraform
    plan_terraform
    
    echo ""
    read -p "Do you want to apply this plan? (yes/no): " confirm
    
    if [ "$confirm" = "yes" ]; then
        apply_terraform
        show_outputs
    else
        log_warn "Deployment cancelled"
        rm -f tfplan
        exit 0
    fi
}

main
