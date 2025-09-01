# GoPuppet Nginx Deployment for RHEL8

This GoPuppet module deploys nginx 1.24 on RHEL8 servers with custom configuration for the `oliveuatapp` user. The deployment includes HTTPS support, custom directory structure, and a pre-configured site for FastAPI applications.

## Features

- ✅ Nginx 1.24 installation from DNF module
- ✅ Custom user (`oliveuatapp`) with access to standard nginx directory (`/etc/nginx`)
- ✅ Systemd service with auto-restart capability
- ✅ HTTPS enabled with existing SSL certificates
- ✅ Sites-available/sites-enabled structure
- ✅ Pre-configured `ct-email-service` site for FastAPI
- ✅ Proper file permissions and ownership
- ✅ ACL permissions for oliveuatapp access to `/var/run` and `/var/log/nginx`

## Directory Structure

```
/etc/nginx/
├── nginx.conf                  # Main nginx configuration
├── conf.d/                     # Additional configuration files
├── sites-available/
│   └── ct-email-service       # Available site configurations
├── sites-enabled/
│   └── ct-email-service       # Enabled site configurations (symlinks)
└── certs/
    ├── nginx.crt              # SSL certificate
    └── nginx.pem              # SSL private key

/var/log/nginx/
├── access.log                 # Access logs
├── error.log                  # Error logs
├── ct-email-service.access.log
└── ct-email-service.error.log

/var/run/
└── nginx.pid                  # Process ID file (with ACL permissions for oliveuatapp)

/var/www/html/
├── index.html                 # Default page
├── 404.html                   # 404 error page
└── 50x.html                   # 5xx error page
```

## Prerequisites

- RHEL8 server with root access
- Internet connectivity for package installation
- ACL package will be installed for proper `/var/run` permissions

## Installation

### 1. Clone or Copy the Module

```bash
# Copy the gopuppet-nginx directory to your target server
scp -r gopuppet-nginx/ root@your-server:/tmp/
```

### 2. Deploy Nginx

```bash
# SSH to your RHEL8 server as root
ssh root@your-server

# Navigate to the deployment directory
cd /tmp/gopuppet-nginx

# Make scripts executable
chmod +x scripts/*.sh

# Run the deployment script
./scripts/deploy.sh
```

### 3. Validate Installation

```bash
# Run the validation script to verify the deployment
./scripts/validate.sh
```

## Configuration

### FastAPI Application Setup

The nginx configuration is set up to proxy requests to a FastAPI application running on `127.0.0.1:8000`. To deploy your FastAPI application:

1. **Install your FastAPI application** on the server
2. **Configure it to run on port 8000**
3. **Start your FastAPI application**:
   ```bash
   # Example using uvicorn
   uvicorn main:app --host 127.0.0.1 --port 8000
   ```

### Site Configuration

The `ct-email-service` site is pre-configured with:
- HTTP to HTTPS redirect
- Reverse proxy to FastAPI backend (port 8000)
- SSL/TLS termination
- Security headers
- Health check endpoint (`/health`)
- API documentation endpoints (`/docs`, `/redoc`)

### SSL Certificates

The deployment expects existing SSL certificates to be present at:
- Certificate: `/etc/nginx/certs/nginx.crt`
- Private Key: `/etc/nginx/certs/nginx.pem`

To install or update SSL certificates:

1. **Place your certificates in the correct location**:
   ```bash
    # Install your certificate
    sudo cp your-certificate.crt /etc/nginx/certs/nginx.crt
    sudo cp your-private-key.pem /etc/nginx/certs/nginx.pem
    
    # Set correct permissions
    sudo chown oliveuatapp:oliveuatapp /etc/nginx/certs/nginx.*
    sudo chmod 644 /etc/nginx/certs/nginx.crt
    sudo chmod 600 /etc/nginx/certs/nginx.pem
   
   # Restart nginx
   systemctl restart nginx
   ```

## Service Management

```bash
# Start nginx
systemctl start nginx

# Stop nginx
systemctl stop nginx

# Restart nginx
systemctl restart nginx

# Check status
systemctl status nginx

# View logs
tail -f /var/log/nginx/error.log
tail -f /var/log/nginx/access.log

# Test configuration
nginx -t -c /etc/nginx/nginx.conf
```

## Adding New Sites

1. **Create site configuration**:
   ```bash
   # Create new site config
   sudo -u oliveuatapp vi /etc/nginx/sites-available/new-site
   ```

2. **Enable the site**:
   ```bash
   # Create symlink to enable
   ln -s /etc/nginx/sites-available/new-site /etc/nginx/sites-enabled/new-site
   
   # Test configuration
   nginx -t -c /etc/nginx/nginx.conf
   
   # Reload nginx
   systemctl reload nginx
   ```

## Troubleshooting

### Common Issues

1. **Permission Denied Errors**:
   ```bash
   # Fix ownership
   chown -R oliveuatapp:oliveuatapp /etc/nginx
   chown oliveuatapp:oliveuatapp /var/log/nginx
   
   # Fix permissions
   find /etc/nginx -type d -exec chmod 755 {} \;
   find /etc/nginx -type f -exec chmod 644 {} \;
   chmod 600 /etc/nginx/certs/nginx.pem
   
   # Fix ACL permissions for /var/run
   setfacl -m u:oliveuatapp:rwx /var/run
   ```

2. **Service Won't Start**:
   ```bash
   # Check configuration
   nginx -t -c /etc/nginx/nginx.conf
   
   # Check logs
   journalctl -u nginx -f
   tail -f /var/log/nginx/error.log
   ```

3. **Port Binding Issues**:
   ```bash
   # Check if ports are in use
   netstat -tlnp | grep ':80\|:443'
   
   # Check SELinux (if enabled)
   setsebool -P httpd_can_network_connect 1
   ```

### Log Files

- **Main error log**: `/apps/nginx/logs/error.log`
- **Main access log**: `/apps/nginx/logs/access.log`
- **Site-specific logs**: `/apps/nginx/logs/ct-email-service.*.log`
- **System logs**: `journalctl -u nginx`

## Uninstallation

To completely remove the nginx installation:

```bash
# Run the uninstall script
./scripts/uninstall.sh
```

**Warning**: This will remove all nginx files, configurations, and optionally the `oliveuatapp` user.

## Security Considerations

1. **Replace self-signed certificates** with proper SSL certificates for production
2. **Configure firewall** to allow only necessary ports (80, 443)
3. **Regular updates** of nginx and system packages
4. **Monitor logs** for suspicious activity
5. **Backup configurations** regularly

## Files Included

- `manifests/init.pp` - Main Puppet manifest
- `templates/nginx.conf.erb` - Main nginx configuration template
- `templates/nginx.service.erb` - Systemd service template
- `templates/ct-email-service.erb` - Site configuration template
- `scripts/deploy.sh` - Deployment script
- `scripts/validate.sh` - Validation script
- `scripts/uninstall.sh` - Uninstallation script

## Support

For issues or questions:
1. Check the validation script output: `./scripts/validate.sh`
2. Review log files in `/apps/nginx/logs/`
3. Verify configuration syntax: `nginx -t -c /apps/nginx/conf/nginx.conf`

## License

This deployment solution is provided as-is for internal use.