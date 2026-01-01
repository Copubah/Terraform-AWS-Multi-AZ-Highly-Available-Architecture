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

main() {
    echo "=========================================="
    echo "  AWS HA Infrastructure Destruction"
    echo "=========================================="
    echo ""
    
    if [ ! -f "terraform.tfstate" ]; then
        log_error "No Terraform state file found. Nothing to destroy."
        exit 1
    fi
    
    log_warn "This will destroy all infrastructure resources!"
    log_warn "This action cannot be undone."
    echo ""
    
    read -p "Are you sure you want to destroy all resources? (yes/no): " confirm
    
    if [ "$confirm" = "yes" ]; then
        log_info "Destroying infrastructure..."
        terraform destroy -auto-approve
        log_info "Infrastructure destroyed successfully"
    else
        log_warn "Destruction cancelled"
        exit 0
    fi
}

main
