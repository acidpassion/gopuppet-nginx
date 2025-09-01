# GoPuppet Nginx Module
# Deploys nginx 1.24 on RHEL8 with custom configuration
# Author: Generated for oliveuatapp deployment

class nginx (
  $nginx_user = 'oliveuatapp',
  $nginx_group = 'oliveuatapp',
  $nginx_home = '/etc/nginx',
  $nginx_version = '1.24',
  $enable_https = true,
) {

  # Ensure oliveuatapp user exists
  user { $nginx_user:
    ensure     => present,
    home       => '/home/oliveuatapp',
    managehome => true,
    shell      => '/bin/bash',
    system     => true,
  }

  # Create standard nginx log directory
  file { '/var/log/nginx':
    ensure  => directory,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0300',
    require => User[$nginx_user],
  }

  # Create nginx sites directories
  file { "${nginx_home}/sites-available":
    ensure  => directory,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0300',
    require => Package['nginx'],
  }

  file { "${nginx_home}/sites-enabled":
    ensure  => directory,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0300',
    require => Package['nginx'],
  }

  file { "${nginx_home}/certs":
    ensure  => directory,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0300',
    require => Package['nginx'],
  }

  # Install nginx from dnf module
  exec { 'enable_nginx_module':
    command => "/usr/bin/dnf module enable nginx:${nginx_version} -y",
    unless  => "/usr/bin/dnf module list nginx | grep -q '${nginx_version}.*\[e\]'",
    require => User[$nginx_user],
  }

  package { 'nginx':
    ensure  => installed,
    require => Exec['enable_nginx_module'],
  }

  # Configure main nginx.conf
  file { "${nginx_home}/nginx.conf":
    ensure  => file,
    content => template('nginx/nginx.conf.erb'),
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0644',
    require => Package['nginx'],
    notify  => Service['nginx'],
  }

  # Custom systemd service file
  file { '/etc/systemd/system/nginx.service':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => template('nginx/nginx.service.erb'),
    require => Package['nginx'],
    notify  => [Exec['systemd_reload'], Service['nginx']],
  }

  # Reload systemd
  exec { 'systemd_reload':
    command     => '/usr/bin/systemctl daemon-reload',
    refreshonly => true,
  }

  # Create ct-email-service site configuration
  file { "${nginx_home}/sites-available/ct-email-service":
    ensure  => file,
    content => template('nginx/ct-email-service.erb'),
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0644',
    require => File["${nginx_home}/sites-available"],
  }

  # Enable ct-email-service site
  file { "${nginx_home}/sites-enabled/ct-email-service":
    ensure  => link,
    target  => "${nginx_home}/sites-available/ct-email-service",
    require => File["${nginx_home}/sites-available/ct-email-service"],
    notify  => Service['nginx'],
  }

  # Ensure existing SSL certificates have correct ownership and permissions
  file { "${nginx_home}/certs/nginx.crt":
    ensure  => file,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0644',
    require => File["${nginx_home}/certs"],
  }

  file { "${nginx_home}/certs/nginx.pem":
    ensure  => file,
    owner   => $nginx_user,
    group   => $nginx_group,
    mode    => '0600',
    require => File["${nginx_home}/certs"],
  }

  # Create /var/run directory with proper permissions for PID file
  file { '/var/run':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  # Ensure oliveuatapp can write to /var/run for PID file
  exec { 'set_var_run_permissions':
    command => "/usr/bin/chmod 300 /var/run && /usr/bin/chgrp ${nginx_group} /var/run",
    unless  => "/usr/bin/test -w /var/run -a \$(stat -c '%G' /var/run) = '${nginx_group}'",
    require => [User[$nginx_user]],
  }

  # Start and enable nginx service
  service { 'nginx':
    ensure     => running,
    enable     => true,
    hasrestart => true,
    hasstatus  => true,
    require    => [
      File['/etc/systemd/system/nginx.service'],
      File["${nginx_home}/nginx.conf"],
      Exec['systemd_reload'],
      Exec['set_var_run_permissions'],
    ],
  }

  # Set proper permissions on nginx binary
  file { '/usr/sbin/nginx':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Package['nginx'],
  }

  # Allow oliveuatapp to read nginx configuration
  exec { 'set_nginx_permissions':
    command => "/usr/bin/find ${nginx_home} -type f -exec chmod 644 {} \; && /usr/bin/find ${nginx_home} -type d -exec chmod 300 {} \; && /usr/bin/chown -R ${nginx_user}:${nginx_group} ${nginx_home}",
    require => [Package['nginx'], Service['nginx']],
  }
}