# Nginx Deployment Checklist for RHEL8

Use this checklist to ensure a successful deployment of nginx with GoPuppet.

## Pre-Deployment Checklist

### Server Requirements
- [ ] RHEL8 server with root access
- [ ] Internet connectivity for package downloads
- [ ] Minimum 2GB RAM and 10GB disk space
- [ ] Ports 80 and 443 available (not in use by other services)

### Network Requirements
- [ ] Firewall configured to allow HTTP (port 80) and HTTPS (port 443)
- [ ] DNS resolution working (for package downloads)
- [ ] No conflicting web servers running (Apache, other nginx instances)

### Access Requirements
- [ ] Root SSH access to target server
- [ ] Ability to transfer files to the server
- [ ] sudo privileges for service management

## Deployment Steps

### 1. File Transfer
- [ ] Copy `gopuppet-nginx/` directory to target server
- [ ] Verify all files are present:
  - [ ] `manifests/init.pp`
  - [ ] `templates/nginx.conf.erb`
  - [ ] `templates/nginx.service.erb`
  - [ ] `templates/ct-email-service.erb`
  - [ ] `scripts/deploy.sh`
  - [ ] `scripts/validate.sh`
  - [ ] `scripts/uninstall.sh`
  - [ ] `README.md`

### 2. Pre-Deployment Verification
- [ ] Verify current user is root: `whoami`
- [ ] Check OS version: `cat /etc/redhat-release`
- [ ] Check available disk space: `df -h /apps`
- [ ] Verify no nginx is currently installed: `which nginx`
- [ ] Check if oliveuatapp user exists: `id oliveuatapp`

### 3. Execute Deployment
- [ ] Navigate to deployment directory: `cd /path/to/gopuppet-nginx`
- [ ] Make scripts executable: `chmod +x scripts/*.sh`
- [ ] Run deployment script: `./scripts/deploy.sh`
- [ ] Monitor deployment output for errors
- [ ] Note the log file location for troubleshooting

### 4. Post-Deployment Validation
- [ ] Run validation script: `./scripts/validate.sh`
- [ ] Verify all validation tests pass
- [ ] Check service status: `systemctl status nginx`
- [ ] Test HTTP endpoint: `curl -I http://localhost`
- [ ] Test HTTPS endpoint: `curl -I -k https://localhost`

## Service Verification

### System Service Checks
- [ ] Nginx service is running: `systemctl is-active nginx`
- [ ] Nginx service is enabled: `systemctl is-enabled nginx`
- [ ] Custom systemd service file exists: `ls -la /etc/systemd/system/nginx.service`
- [ ] Service restarts automatically: `systemctl restart nginx && sleep 5 && systemctl is-active nginx`

### File System Checks
- [ ] Nginx home directory exists: `ls -la /apps/nginx`
- [ ] All subdirectories created:
  - [ ] `/apps/nginx/conf`
  - [ ] `/apps/nginx/logs`
  - [ ] `/apps/nginx/run`
  - [ ] `/apps/nginx/sites-available`
  - [ ] `/apps/nginx/sites-enabled`
  - [ ] `/apps/nginx/ssl`
  - [ ] `/apps/nginx/html`

### Configuration Checks
- [ ] Main config file exists: `ls -la /etc/nginx/nginx.conf`
- [ ] Site config exists: `ls -la /etc/nginx/sites-available/ct-email-service`
- [ ] Site is enabled: `ls -la /etc/nginx/sites-enabled/ct-email-service`
- [ ] Configuration syntax is valid: `nginx -t -c /etc/nginx/nginx.conf`

### SSL Certificate Checks
- [ ] SSL certificates exist at required paths:
  - [ ] `/etc/nginx/certs/nginx.crt` (certificate)
  - [ ] `/etc/nginx/certs/nginx.pem` (private key)
- [ ] Certificate files have correct ownership (oliveuatapp:oliveuatapp)
- [ ] Certificate permissions: nginx.crt (644), nginx.pem (600)
- [ ] Certificate is valid: `openssl x509 -in /etc/nginx/certs/nginx.crt -noout -dates`

### Network Checks
- [ ] Nginx listening on port 80: `netstat -tlnp | grep :80`
- [ ] Nginx listening on port 443: `netstat -tlnp | grep :443`
- [ ] HTTP response test: `curl -s -o /dev/null -w "%{http_code}" http://localhost`
- [ ] HTTPS response test: `curl -s -k -o /dev/null -w "%{http_code}" https://localhost`

### Permission Checks
- [ ] All files owned by oliveuatapp: `find /apps/nginx -not -user oliveuatapp`
- [ ] Nginx processes running as oliveuatapp: `ps aux | grep nginx`
- [ ] Log files writable: `sudo -u oliveuatapp touch /apps/nginx/logs/test.log && rm /apps/nginx/logs/test.log`

## FastAPI Integration

### Backend Application Setup
- [ ] FastAPI application installed on server
- [ ] Application configured to run on 127.0.0.1:8000
- [ ] Application service created (systemd/supervisor)
- [ ] Application starts automatically
- [ ] Health check endpoint available: `curl http://127.0.0.1:8000/health`

### Proxy Testing
- [ ] Nginx forwards requests to FastAPI: `curl -H "Host: ct-email-service.local" http://localhost/`
- [ ] HTTPS proxy works: `curl -k -H "Host: ct-email-service.local" https://localhost/`
- [ ] API docs accessible: `curl -k https://localhost/docs`
- [ ] Health check through proxy: `curl -k https://localhost/health`

## Security Hardening (Production)

### SSL/TLS Configuration
- [ ] Replace self-signed certificates with proper CA-signed certificates
- [ ] Update certificate paths in nginx configuration
- [ ] Test certificate chain: `openssl s_client -connect localhost:443 -servername your-domain.com`
- [ ] Verify SSL rating: Use SSL Labs or similar tool

### Firewall Configuration
- [ ] Configure firewalld/iptables to allow only necessary ports
- [ ] Block direct access to FastAPI port (8000) from external networks
- [ ] Enable fail2ban for nginx (optional)

### System Security
- [ ] Update all system packages: `dnf update -y`
- [ ] Configure SELinux policies if enabled
- [ ] Set up log rotation for nginx logs
- [ ] Configure monitoring and alerting

## Troubleshooting

### If Deployment Fails
- [ ] Check deployment log file (location shown in script output)
- [ ] Verify internet connectivity: `ping google.com`
- [ ] Check disk space: `df -h`
- [ ] Verify dnf repositories: `dnf repolist`
- [ ] Check for conflicting packages: `rpm -qa | grep nginx`

### If Validation Fails
- [ ] Run validation script with verbose output
- [ ] Check nginx error logs: `tail -f /var/log/nginx/error.log`
- [ ] Check system logs: `journalctl -u nginx -f`
- [ ] Verify file permissions: `ls -la /etc/nginx/`
- [ ] Test configuration manually: `nginx -t -c /etc/nginx/nginx.conf`

### Common Issues and Solutions

#### Permission Denied
```bash
# Fix permissions if needed
chown -R oliveuatapp:oliveuatapp /etc/nginx
find /etc/nginx -type d -exec chmod 755 {} \;
find /etc/nginx -type f -exec chmod 644 {} \;
chmod 600 /etc/nginx/certs/nginx.pem
chown -R oliveuatapp:oliveuatapp /var/log/nginx
```

#### Port Already in Use
```bash
# Find what's using the port
netstat -tlnp | grep :80
# Stop conflicting service
systemctl stop httpd  # or other web server
```

#### SELinux Issues
```bash
# Check SELinux status
getenforce
# Allow nginx to bind to ports
setsebool -P httpd_can_network_connect 1
# Check for denials
ausearch -m avc -ts recent
```

## Rollback Plan

### If Deployment Needs to be Rolled Back
- [ ] Stop nginx service: `systemctl stop nginx`
- [ ] Run uninstall script: `./scripts/uninstall.sh`
- [ ] Verify cleanup: `./scripts/validate.sh` (should show failures)
- [ ] Remove deployment files: `rm -rf /path/to/gopuppet-nginx`

## Post-Deployment Tasks

### Documentation
- [ ] Document server-specific configurations
- [ ] Update inventory with new service details
- [ ] Create backup procedures for configurations
- [ ] Document SSL certificate renewal process

### Monitoring Setup
- [ ] Configure log monitoring
- [ ] Set up health checks
- [ ] Configure alerting for service failures
- [ ] Set up performance monitoring

### Maintenance
- [ ] Schedule regular certificate renewals
- [ ] Plan for nginx updates
- [ ] Set up configuration backups
- [ ] Document change management procedures

---

**Deployment Date**: _______________
**Deployed By**: _______________
**Server**: _______________
**Notes**: _______________