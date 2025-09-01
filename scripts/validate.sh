#!/bin/bash

# GoPuppet Nginx Validation Script
# Validates nginx installation and configuration for oliveuatapp

set -euo pipefail

# Configuration
NGINX_USER="oliveuatapp"
NGINX_HOME="/etc/nginx"
EXPECTED_VERSION="1.24"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0
WARNINGS=0

# Test functions
test_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((PASSED++))
}

test_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((FAILED++))
}

test_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
    ((WARNINGS++))
}

test_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

# Test nginx installation
test_nginx_installation() {
    test_info "Testing nginx installation..."
    
    if command -v nginx &> /dev/null; then
        test_pass "Nginx command is available"
        
        # Check version
        local version
        version=$(nginx -v 2>&1 | grep -o '[0-9]\+\.[0-9]\+' | head -1)
        if [[ "$version" == "$EXPECTED_VERSION" ]]; then
            test_pass "Nginx version $EXPECTED_VERSION is installed"
        else
            test_warn "Nginx version $version is installed (expected $EXPECTED_VERSION)"
        fi
    else
        test_fail "Nginx command is not available"
    fi
}

# Test user and permissions
test_user_permissions() {
    test_info "Testing user and permissions..."
    
    # Check if user exists
    if id "$NGINX_USER" &>/dev/null; then
        test_pass "User $NGINX_USER exists"
        
        # Check user's home directory
        local user_home
        user_home=$(getent passwd "$NGINX_USER" | cut -d: -f6)
        if [[ "$user_home" == "$NGINX_HOME" ]]; then
            test_pass "User $NGINX_USER has correct home directory: $NGINX_HOME"
        else
            test_warn "User $NGINX_USER home directory is $user_home (expected $NGINX_HOME)"
        fi
    else
        test_fail "User $NGINX_USER does not exist"
    fi
}

# Test directory structure
test_directory_structure() {
    test_info "Testing directory structure..."
    
    local required_dirs=(
        "$NGINX_HOME"
        "$NGINX_HOME/sites-available"
        "$NGINX_HOME/sites-enabled"
        "$NGINX_HOME/certs"
        "/var/log/nginx"
        "/var/www/html"
    )
    
    for dir in "${required_dirs[@]}"; do
        if [[ -d "$dir" ]]; then
            test_pass "Directory exists: $dir"
            
            # Check ownership
            local owner
            owner=$(stat -c '%U' "$dir")
            if [[ "$owner" == "$NGINX_USER" ]]; then
                test_pass "Directory has correct owner: $dir"
            else
                test_fail "Directory has incorrect owner $owner (expected $NGINX_USER): $dir"
            fi
        else
            test_fail "Directory does not exist: $dir"
        fi
    done
}

# Test configuration files
test_configuration_files() {
    test_info "Testing configuration files..."
    
    local required_files=(
        "$NGINX_HOME/nginx.conf"
        "$NGINX_HOME/sites-available/ct-email-service"
    )
    
    for file in "${required_files[@]}"; do
        if [[ -f "$file" ]]; then
            test_pass "Configuration file exists: $file"
            
            # Check ownership
            local owner
            owner=$(stat -c '%U' "$file")
            if [[ "$owner" == "$NGINX_USER" ]]; then
                test_pass "Configuration file has correct owner: $file"
            else
                test_fail "Configuration file has incorrect owner $owner (expected $NGINX_USER): $file"
            fi
        else
            test_fail "Configuration file does not exist: $file"
        fi
    done
    
    # Test nginx configuration syntax
    if [[ -f "$NGINX_HOME/nginx.conf" ]]; then
        if nginx -t -c "$NGINX_HOME/nginx.conf" &>/dev/null; then
            test_pass "Nginx configuration syntax is valid"
        else
            test_fail "Nginx configuration syntax is invalid"
        fi
    fi
}

# Test SSL certificates
test_ssl_certificates() {
    test_info "Testing SSL certificates..."
    
    local ssl_files=(
        "$NGINX_HOME/certs/nginx.crt"
        "$NGINX_HOME/certs/nginx.pem"
    )
    
    for file in "${ssl_files[@]}"; do
        if [[ -f "$file" ]]; then
            test_pass "SSL file exists: $file"
            
            # Check ownership
            local owner
            owner=$(stat -c '%U' "$file")
            if [[ "$owner" == "$NGINX_USER" ]]; then
                test_pass "SSL file has correct owner: $file"
            else
                test_fail "SSL file has incorrect owner $owner (expected $NGINX_USER): $file"
            fi
            
            # Check permissions for private key
            if [[ "$file" == *".key" ]]; then
                local perms
                perms=$(stat -c '%a' "$file")
                if [[ "$perms" == "600" ]]; then
                    test_pass "SSL private key has correct permissions (600): $file"
                else
                    test_fail "SSL private key has incorrect permissions $perms (expected 600): $file"
                fi
            fi
        else
            test_fail "SSL file does not exist: $file"
        fi
    done
    
    # Test certificate validity
    if [[ -f "$NGINX_HOME/certs/nginx.crt" ]]; then
        if openssl x509 -in "$NGINX_HOME/certs/nginx.crt" -noout -checkend 86400 &>/dev/null; then
            test_pass "SSL certificate is valid and not expiring within 24 hours"
        else
            test_warn "SSL certificate is expiring within 24 hours or is invalid"
        fi
    fi
}

# Test systemd service
test_systemd_service() {
    test_info "Testing systemd service..."
    
    # Check if custom service file exists
    if [[ -f /etc/systemd/system/nginx.service ]]; then
        test_pass "Custom systemd service file exists"
    else
        test_fail "Custom systemd service file does not exist"
    fi
    
    # Check if service is enabled
    if systemctl is-enabled --quiet nginx; then
        test_pass "Nginx service is enabled"
    else
        test_fail "Nginx service is not enabled"
    fi
    
    # Check if service is active
    if systemctl is-active --quiet nginx; then
        test_pass "Nginx service is running"
        
        # Check process owner
        local nginx_processes
        nginx_processes=$(pgrep -u "$NGINX_USER" nginx | wc -l)
        if [[ $nginx_processes -gt 0 ]]; then
            test_pass "Nginx processes are running as user $NGINX_USER"
        else
            test_fail "No nginx processes found running as user $NGINX_USER"
        fi
    else
        test_fail "Nginx service is not running"
    fi
}

# Test permissions for PID and log access
test_permissions() {
    test_info "Testing permissions for oliveuatapp user..."
    
    # Check /var/log/nginx ownership
    if [[ -d "/var/log/nginx" ]]; then
        local owner
        owner=$(stat -c '%U' "/var/log/nginx")
        if [[ "$owner" == "$NGINX_USER" ]]; then
            test_pass "/var/log/nginx has correct owner ($NGINX_USER)"
        else
            test_fail "/var/log/nginx has incorrect owner $owner (expected $NGINX_USER)"
        fi
    else
        test_fail "/var/log/nginx directory does not exist"
    fi
    
    # Check ACL permissions on /var/run
    if command -v getfacl &> /dev/null; then
        if getfacl /var/run 2>/dev/null | grep -q "user:$NGINX_USER:rwx"; then
            test_pass "$NGINX_USER has ACL permissions on /var/run"
        else
            test_fail "$NGINX_USER does not have ACL permissions on /var/run"
        fi
    else
        test_warn "getfacl not available, cannot check ACL permissions"
    fi
    
    # Check if PID file exists and has correct ownership
    if [[ -f "/var/run/nginx.pid" ]]; then
        local pid_owner
        pid_owner=$(stat -c '%U' "/var/run/nginx.pid")
        if [[ "$pid_owner" == "$NGINX_USER" ]]; then
            test_pass "PID file has correct owner ($NGINX_USER)"
        else
            test_fail "PID file has incorrect owner $pid_owner (expected $NGINX_USER)"
        fi
    else
        test_warn "PID file /var/run/nginx.pid does not exist (service may not be running)"
    fi
}

# Test site configuration
test_site_configuration() {
    test_info "Testing site configuration..."
    
    # Check if ct-email-service is enabled
    if [[ -L "$NGINX_HOME/sites-enabled/ct-email-service" ]]; then
        test_pass "ct-email-service site is enabled (symlink exists)"
        
        # Check if symlink target exists
        if [[ -f "$NGINX_HOME/sites-available/ct-email-service" ]]; then
            test_pass "ct-email-service site configuration exists"
        else
            test_fail "ct-email-service site configuration target does not exist"
        fi
    else
        test_fail "ct-email-service site is not enabled (no symlink)"
    fi
}

# Test network connectivity
test_network_connectivity() {
    test_info "Testing network connectivity..."
    
    # Check if nginx is listening on expected ports
    if netstat -tlnp 2>/dev/null | grep -q ':80.*nginx' || ss -tlnp 2>/dev/null | grep -q ':80.*nginx'; then
        test_pass "Nginx is listening on port 80 (HTTP)"
    else
        test_fail "Nginx is not listening on port 80 (HTTP)"
    fi
    
    if netstat -tlnp 2>/dev/null | grep -q ':443.*nginx' || ss -tlnp 2>/dev/null | grep -q ':443.*nginx'; then
        test_pass "Nginx is listening on port 443 (HTTPS)"
    else
        test_fail "Nginx is not listening on port 443 (HTTPS)"
    fi
    
    # Test HTTP response (if curl is available)
    if command -v curl &> /dev/null; then
        if curl -s -o /dev/null -w "%{http_code}" http://localhost | grep -q "200\|301\|302"; then
            test_pass "HTTP endpoint responds successfully"
        else
            test_warn "HTTP endpoint does not respond as expected"
        fi
        
        if curl -s -k -o /dev/null -w "%{http_code}" https://localhost | grep -q "200\|301\|302"; then
            test_pass "HTTPS endpoint responds successfully"
        else
            test_warn "HTTPS endpoint does not respond as expected"
        fi
    else
        test_warn "curl not available, skipping HTTP/HTTPS response tests"
    fi
}

# Test log files
test_log_files() {
    test_info "Testing log files..."
    
    local log_files=(
        "/var/log/nginx/access.log"
        "/var/log/nginx/error.log"
    )
    
    for log_file in "${log_files[@]}"; do
        if [[ -f "$log_file" ]]; then
            test_pass "Log file exists: $log_file"
            
            # Check if writable by nginx user
            if [[ -w "$log_file" ]]; then
                test_pass "Log file is writable: $log_file"
            else
                test_fail "Log file is not writable: $log_file"
            fi
        else
            test_warn "Log file does not exist yet: $log_file"
        fi
    done
    
    # Check PID file
    if [[ -f "/var/run/nginx.pid" ]]; then
        test_pass "PID file exists: /var/run/nginx.pid"
        
        # Verify PID is valid
        local pid
        pid=$(cat "/var/run/nginx.pid")
        if kill -0 "$pid" 2>/dev/null; then
            test_pass "PID file contains valid process ID: $pid"
        else
            test_fail "PID file contains invalid process ID: $pid"
        fi
    else
        test_fail "PID file does not exist: /var/run/nginx.pid"
    fi
}

# Print summary
print_summary() {
    echo
    echo "=== VALIDATION SUMMARY ==="
    echo -e "${GREEN}Passed: $PASSED${NC}"
    echo -e "${RED}Failed: $FAILED${NC}"
    echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
    echo
    
    if [[ $FAILED -eq 0 ]]; then
        echo -e "${GREEN}✓ Nginx deployment validation PASSED!${NC}"
        if [[ $WARNINGS -gt 0 ]]; then
            echo -e "${YELLOW}⚠ There are $WARNINGS warnings that should be reviewed.${NC}"
        fi
        return 0
    else
        echo -e "${RED}✗ Nginx deployment validation FAILED!${NC}"
        echo -e "${RED}Please review the failed tests and fix the issues.${NC}"
        return 1
    fi
}

# Main validation function
main() {
    echo "=== NGINX DEPLOYMENT VALIDATION ==="
    echo "Validating nginx installation for user: $NGINX_USER"
    echo "Nginx home directory: $NGINX_HOME"
    echo "Expected nginx version: $EXPECTED_VERSION"
    echo
    
    test_nginx_installation
    test_user_permissions
    test_directory_structure
    test_configuration_files
    test_ssl_certificates
    test_systemd_service
    test_permissions
    test_site_configuration
    test_network_connectivity
    test_log_files
    
    print_summary
}

# Run main function
main "$@"