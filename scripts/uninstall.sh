#!/bin/bash

# GoPuppet Nginx Uninstall Script
# Removes nginx installation and cleans up oliveuatapp configuration

set -euo pipefail

# Configuration
NGINX_USER="oliveuatapp"
NGINX_HOME="/etc/nginx"
LOG_FILE="/tmp/nginx-uninstall-$(date +%Y%m%d-%H%M%S).log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi
}

# Confirm uninstall
confirm_uninstall() {
    echo -e "${RED}WARNING: This will completely remove nginx and all related configurations!${NC}"
    echo "The following will be removed:"
    echo "  - Nginx package and service"
    echo "  - Custom systemd service file"
    echo "  - All files in $NGINX_HOME"
    echo "  - User $NGINX_USER (optional)"
    echo
    read -p "Are you sure you want to continue? (type 'yes' to confirm): " -r
    if [[ $REPLY != "yes" ]]; then
        log_info "Uninstall cancelled"
        exit 0
    fi
}

# Stop and disable nginx service
stop_nginx() {
    log_info "Stopping nginx service..."
    
    if systemctl is-active --quiet nginx; then
        systemctl stop nginx
        log_success "Nginx service stopped"
    else
        log_info "Nginx service is not running"
    fi
    
    if systemctl is-enabled --quiet nginx; then
        systemctl disable nginx
        log_success "Nginx service disabled"
    else
        log_info "Nginx service is not enabled"
    fi
}

# Remove custom systemd service file
remove_systemd_service() {
    log_info "Removing custom systemd service file..."
    
    if [[ -f /etc/systemd/system/nginx.service ]]; then
        rm -f /etc/systemd/system/nginx.service
        systemctl daemon-reload
        log_success "Custom systemd service file removed"
    else
        log_info "Custom systemd service file not found"
    fi
}

# Remove nginx package
remove_nginx_package() {
    log_info "Removing nginx package..."
    
    if rpm -q nginx &>/dev/null; then
        dnf remove -y nginx
        log_success "Nginx package removed"
    else
        log_info "Nginx package is not installed"
    fi
    
    # Disable nginx module
    if dnf module list nginx | grep -q '\[e\]'; then
        dnf module disable nginx -y
        log_success "Nginx module disabled"
    fi
}

# Remove nginx home directory
remove_nginx_home() {
    log_info "Cleaning up nginx directories and files"
    
    # Remove custom nginx configurations (sites-available, sites-enabled, certs)
    local custom_dirs=(
        "$NGINX_HOME/sites-available"
        "$NGINX_HOME/sites-enabled"
        "$NGINX_HOME/certs"
    )
    
    for dir in "${custom_dirs[@]}"; do
        if [ -d "$dir" ]; then
            rm -rf "$dir"
            log_success "Removed directory: $dir"
        fi
    done
    
    # Remove custom nginx.conf if it exists
    if [ -f "$NGINX_HOME/nginx.conf.bak" ]; then
        mv "$NGINX_HOME/nginx.conf.bak" "$NGINX_HOME/nginx.conf"
        log_success "Restored original nginx.conf"
    fi
}

# Remove user (optional)
remove_user() {
    read -p "Do you want to remove the user $NGINX_USER? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        if id "$NGINX_USER" &>/dev/null; then
            userdel "$NGINX_USER"
            log_success "User $NGINX_USER removed"
        else
            log_info "User $NGINX_USER does not exist"
        fi
    else
        log_info "User $NGINX_USER kept"
    fi
}

# Clean up remaining files
cleanup_remaining() {
    log_info "Cleaning up remaining files..."
    
    # Clean up nginx log files
    log_info "Cleaning up nginx log files..."
    if [ -d "/var/log/nginx" ]; then
        rm -rf "/var/log/nginx"
        log_success "Removed nginx log directory"
    fi
    
    # Clean up other nginx-related directories
    log_info "Cleaning up other nginx directories..."
    
    local cleanup_dirs=(
        "/var/cache/nginx"
        "/var/lib/nginx"
        "/var/www/html"
    )
    
    for dir in "${cleanup_dirs[@]}"; do
        if [ -d "$dir" ]; then
            log_info "Removing directory: $dir"
            rm -rf "$dir"
            log_success "Removed: $dir"
        else
            log_info "Directory not found (skipping): $dir"
        fi
    done
    
    # Remove PID file if exists
    if [ -f "/var/run/nginx.pid" ]; then
        rm -f "/var/run/nginx.pid"
        log_success "Removed nginx PID file"
    fi
    
    # Remove SSL certificates
    echo "Removing SSL certificates..."
    rm -f "$NGINX_HOME/conf/certs/nginx.crt" "$NGINX_HOME/conf/certs/nginx.pem"
    rmdir "$NGINX_HOME/conf/certs" 2>/dev/null || true
}

# Verify uninstall
verify_uninstall() {
    log_info "Verifying uninstall..."
    
    local issues=0
    
    # Check if nginx command still exists
    if command -v nginx &> /dev/null; then
        log_warning "Nginx command still exists"
        ((issues++))
    fi
    
    # Check if nginx package is still installed
    if rpm -q nginx &>/dev/null; then
        log_warning "Nginx package is still installed"
        ((issues++))
    fi
    
    # Check if nginx home directory still exists
    if [[ -d "$NGINX_HOME" ]]; then
        log_warning "Nginx home directory still exists: $NGINX_HOME"
        ((issues++))
    fi
    
    # Check if systemd service file still exists
    if [[ -f /etc/systemd/system/nginx.service ]]; then
        log_warning "Custom systemd service file still exists"
        ((issues++))
    fi
    
    if [[ $issues -eq 0 ]]; then
        log_success "Nginx uninstall completed successfully!"
    else
        log_warning "Uninstall completed with $issues issues. Manual cleanup may be required."
    fi
}

# Main uninstall function
main() {
    log_info "Starting nginx uninstall..."
    log_info "Log file: $LOG_FILE"
    
    check_root
    confirm_uninstall
    
    stop_nginx
    remove_systemd_service
    remove_nginx_package
    remove_nginx_home
    cleanup_remaining
    remove_user
    
    verify_uninstall
    
    log_info "Uninstall process completed. Log file: $LOG_FILE"
}

# Run main function
main "$@"