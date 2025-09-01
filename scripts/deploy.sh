#!/bin/bash

# GoPuppet Nginx Deployment Script
# Deploys nginx 1.24 on RHEL8 with custom configuration for oliveuatapp

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
LOG_FILE="/tmp/nginx-deployment-$(date +%Y%m%d-%H%M%S).log"
NGINX_USER="oliveuatapp"
NGINX_HOME="/etc/nginx"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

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

# Check if running on RHEL8
check_os() {
    if [[ ! -f /etc/redhat-release ]]; then
        log_error "This script is designed for RHEL8"
        exit 1
    fi
    
    if ! grep -q "release 8" /etc/redhat-release; then
        log_warning "This script is designed for RHEL8, but detected different version"
        read -p "Continue anyway? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
}

# Install Puppet and required packages
install_puppet() {
    if command -v puppet &> /dev/null; then
        log_info "Puppet is already installed"
    else
        log_info "Installing Puppet..."
        
        # Install Puppet repository
        rpm -Uvh https://yum.puppet.com/puppet7-release-el-8.noarch.rpm
        
        # Install Puppet agent
        dnf install -y puppet-agent
        
        # Add Puppet to PATH
        export PATH="/opt/puppetlabs/bin:$PATH"
        echo 'export PATH="/opt/puppetlabs/bin:$PATH"' >> /etc/profile
        
        # Verify installation
        if command -v puppet &> /dev/null; then
            log_success "Puppet installed successfully"
        else
            log_error "Failed to install Puppet"
            return 1
        fi
    fi
    
    # Install ACL package for setfacl command (required for /var/run permissions)
    log_info "Installing ACL package..."
    if dnf install -y acl; then
        log_success "ACL package installed successfully"
    else
        log_error "Failed to install ACL package"
        return 1
    fi
}

# Create oliveuatapp user if not exists
create_user() {
    if ! id "$NGINX_USER" &>/dev/null; then
        log_info "Creating user $NGINX_USER..."
        useradd -r -s /bin/bash -d "/home/$NGINX_USER" -m "$NGINX_USER"
        log_success "User $NGINX_USER created successfully"
    else
        log_info "User $NGINX_USER already exists"
    fi
    
    # Ensure nginx directories exist and have proper permissions
    log_info "Setting up nginx directory permissions..."
    chown -R "$NGINX_USER:$NGINX_USER" "$NGINX_HOME"
    chmod 755 "$NGINX_HOME"
    
    # Create and set permissions for log directory
    mkdir -p /var/log/nginx
    chown "$NGINX_USER:$NGINX_USER" /var/log/nginx
    chmod 755 /var/log/nginx
    log_success "Set up nginx directory permissions"
}

# Create nginx home directory
create_nginx_home() {
    if [[ ! -d "$NGINX_HOME" ]]; then
        log_info "Creating nginx home directory $NGINX_HOME..."
        mkdir -p "$NGINX_HOME"
        chown "$NGINX_USER:$NGINX_USER" "$NGINX_HOME"
        log_success "Nginx home directory created successfully"
    else
        log_info "Nginx home directory already exists"
        chown "$NGINX_USER:$NGINX_USER" "$NGINX_HOME"
    fi
}

# Apply Puppet manifest
apply_puppet_manifest() {
    log_info "Applying Puppet manifest..."
    
    # Set module path
    export MODULEPATH="$PROJECT_DIR:$PROJECT_DIR/modules:/etc/puppetlabs/code/modules"
    
    # Apply the manifest
    if puppet apply --modulepath="$MODULEPATH" "$PROJECT_DIR/manifests/init.pp" --verbose; then
        log_success "Puppet manifest applied successfully"
    else
        log_error "Failed to apply Puppet manifest"
        return 1
    fi
}

# Verify nginx installation
verify_installation() {
    log_info "Verifying nginx installation..."
    
    # Check if nginx is installed
    if ! command -v nginx &> /dev/null; then
        log_error "Nginx is not installed"
        return 1
    fi
    
    # Check nginx version
    local nginx_version
    nginx_version=$(nginx -v 2>&1 | grep -o '[0-9]\+\.[0-9]\+' | head -1)
    if [[ "$nginx_version" == "1.24" ]]; then
        log_success "Nginx version 1.24 is installed"
    else
        log_warning "Nginx version $nginx_version is installed (expected 1.24)"
    fi
    
    # Check if service is running
    if systemctl is-active --quiet nginx; then
        log_success "Nginx service is running"
    else
        log_error "Nginx service is not running"
        return 1
    fi
    
    # Check if service is enabled
    if systemctl is-enabled --quiet nginx; then
        log_success "Nginx service is enabled"
    else
        log_warning "Nginx service is not enabled"
    fi
    
    # Test nginx configuration
    if nginx -t -c "$NGINX_HOME/nginx.conf"; then
        log_success "Nginx configuration is valid"
    else
        log_error "Nginx configuration is invalid"
        return 1
    fi
}

# Create default HTML files
create_default_files() {
    log_info "Creating default HTML files..."
    
    # Create html directory
    mkdir -p /var/www/html
    
    # Create index.html
    cat > "/var/www/html/index.html" << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>CT Email Service - Nginx</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        .container { max-width: 800px; margin: 0 auto; }
        .status { color: green; font-weight: bold; }
    </style>
</head>
<body>
    <div class="container">
        <h1>CT Email Service</h1>
        <p class="status">Nginx is running successfully!</p>
        <p>This is the default page for the CT Email Service nginx configuration.</p>
        <p>The FastAPI application should be accessible through this reverse proxy.</p>
        <hr>
        <p><small>Deployed with GoPuppet for oliveuatapp</small></p>
    </div>
</body>
</html>
EOF

    # Create 404.html
    cat > "/var/www/html/404.html" << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>404 - Page Not Found</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; text-align: center; }
        .error { color: red; font-size: 48px; }
    </style>
</head>
<body>
    <div class="error">404</div>
    <h1>Page Not Found</h1>
    <p>The requested page could not be found.</p>
</body>
</html>
EOF

    # Create 50x.html
    cat > "/var/www/html/50x.html" << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>Server Error</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; text-align: center; }
        .error { color: red; font-size: 48px; }
    </style>
</head>
<body>
    <div class="error">5xx</div>
    <h1>Server Error</h1>
    <p>An internal server error occurred.</p>
</body>
</html>
EOF

    # Set ownership
    chown -R "$NGINX_USER:$NGINX_USER" "/var/www/html/"
    
    log_success "Default HTML files created successfully"
}

# Main deployment function
main() {
    log_info "Starting nginx deployment for oliveuatapp..."
    log_info "Log file: $LOG_FILE"
    
    check_root
    check_os
    install_puppet
    create_user
    create_nginx_home
    
    if apply_puppet_manifest; then
        create_default_files
        verify_installation
        log_success "Nginx deployment completed successfully!"
        log_info "You can now:"
        log_info "  - Access the service at https://localhost (with self-signed cert)"
        log_info "  - Check logs at $NGINX_HOME/logs/"
        log_info "  - Manage the service with: systemctl {start|stop|restart|status} nginx"
        log_info "  - Configure your FastAPI app to run on port 8000"
    else
        log_error "Deployment failed. Check the log file: $LOG_FILE"
        exit 1
    fi
}

# Run main function
main "$@"