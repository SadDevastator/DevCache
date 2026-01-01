# DevCache

**Local Developer Caching Service for Arch Linux**

DevCache is a fully local, systemd-managed caching platform for software development ecosystems. It reduces build times, repeated downloads, and network dependency by providing unified caching for multiple developer tools and languages.

## Features

- **Python**: devpi (pip cache) - Port 3141
- **Node.js**: Verdaccio (npm/yarn/pnpm cache) - Port 4873
- **Rust**: sccache + Squid HTTP proxy
- **HTTP**: Squid caching proxy - Port 3128
- **Docker**: Registry mirror (pull-through cache) - Port 5000

## Quick Start

```bash
# Install DevCache
sudo ./scripts/install.sh

# Start all cache services
sudo systemctl start cache.target

# Enable at boot
sudo systemctl enable cache.target

# Check status
./scripts/status.sh
```

## Directory Structure

```
/srv/cache/                    # Cache storage (created on install)
 ├── devpi/                    # Python packages
 ├── verdaccio/                # Node.js packages
 ├── sccache/                  # Rust compilation cache
 ├── squid/                    # HTTP proxy cache
 └── docker-registry/          # Docker images

devcache/                      # This repository
 ├── systemd/                  # Systemd unit files
 ├── scripts/                  # Install/bootstrap scripts
 ├── config/                   # Default configs per service
 └── README.md
```

## Installation

### Prerequisites

- Arch Linux
- Root access (for initial setup)
- `paru` or `yay` AUR helper (optional, for AUR packages)

### Full Installation

```bash
git clone <repository-url> /path/to/devcache
cd devcache
sudo ./scripts/install.sh
```

### Selective Installation

```bash
# Install only specific services
sudo ./scripts/install.sh --services devpi,verdaccio

# Skip Docker registry
sudo ./scripts/install.sh --no-docker
```

### Custom Ports

```bash
# Use custom ports
sudo ./scripts/install.sh --devpi-port 3142 --verdaccio-port 4874

# Change host binding (allow external access)
sudo ./scripts/install.sh --host 0.0.0.0

# Full customization
sudo ./scripts/install.sh \
  --host 0.0.0.0 \
  --devpi-port 3141 \
  --verdaccio-port 4873 \
  --squid-port 3128 \
  --docker-port 5000 \
  --cache-dir /srv/cache
```

### Configuration File

After installation, all settings are stored in `/etc/devcache/devcache.conf`. Edit this file to change ports or other settings, then restart services:

```bash
sudo systemctl restart cache.target
```

## Client Configuration

After installation, configure your development tools to use the local caches:

#### Python (pip)

```bash
# Temporary
pip install --index-url http://127.0.0.1:3141/root/pypi/+simple/ --trusted-host 127.0.0.1 <package>

# Permanent (~/.config/pip/pip.conf)
[global]
index-url = http://127.0.0.1:3141/root/pypi/+simple/
trusted-host = 127.0.0.1
```

Or run:
```bash
./scripts/configure-pip.sh
```

#### Node.js (npm/yarn/pnpm)

```bash
# npm
npm set registry http://127.0.0.1:4873/

# yarn
yarn config set registry http://127.0.0.1:4873/

# pnpm
pnpm set registry http://127.0.0.1:4873/
```

Or run:
```bash
./scripts/configure-npm.sh
```

#### Rust (Cargo via Squid)

```bash
# ~/.bashrc or ~/.zshrc
export HTTP_PROXY=http://127.0.0.1:3128
export HTTPS_PROXY=http://127.0.0.1:3128

# For sccache
export RUSTC_WRAPPER=sccache
export SCCACHE_DIR=/srv/cache/sccache
```

Or run:
```bash
./scripts/configure-cargo.sh
```

#### Docker

```bash
# /etc/docker/daemon.json
{
  "registry-mirrors": ["http://127.0.0.1:5000"]
}

# Then restart Docker
sudo systemctl restart docker
```

Or run:
```bash
sudo ./scripts/configure-docker.sh
```

## Service Management

### Umbrella Target

```bash
# Start all cache services
sudo systemctl start cache.target

# Stop all cache services
sudo systemctl stop cache.target

# Enable at boot
sudo systemctl enable cache.target

# Disable at boot
sudo systemctl disable cache.target
```

### Individual Services

```bash
# devpi
sudo systemctl start devpi
sudo systemctl status devpi

# Verdaccio
sudo systemctl start verdaccio
sudo systemctl status verdaccio

# Squid
sudo systemctl start squid-cache
sudo systemctl status squid-cache

# Docker Registry
sudo systemctl start docker-registry
sudo systemctl status docker-registry
```

### View Logs

```bash
# All cache services
journalctl -u 'devpi' -u 'verdaccio' -u 'squid-cache' -u 'docker-registry' -f

# Individual service
journalctl -u devpi -f
```

## Ports

| Service         | Port | Protocol |
|-----------------|------|----------|
| devpi           | 3141 | HTTP     |
| Verdaccio       | 4873 | HTTP     |
| Squid           | 3128 | HTTP     |
| Docker Registry | 5000 | HTTP     |

## Security

- All services bind to `127.0.0.1` by default (localhost only)
- Each service runs under a dedicated system user
- Cache directories have restricted permissions
- No system-wide pip installations (Arch Linux compliant)

## Backup & Restore

### Backup

```bash
# Stop services first (optional but recommended)
sudo systemctl stop cache.target

# Backup entire cache
sudo tar -czf devcache-backup-$(date +%Y%m%d).tar.gz /srv/cache

# Restart services
sudo systemctl start cache.target
```

### Restore

```bash
sudo systemctl stop cache.target
sudo tar -xzf devcache-backup-YYYYMMDD.tar.gz -C /
sudo systemctl start cache.target
```

## Troubleshooting

### Service won't start

```bash
# Check logs
journalctl -u <service-name> -n 50

# Check permissions
ls -la /srv/cache/<service>/

# Verify user exists
id <service-user>
```

### Cache not being used

1. Verify service is running: `systemctl status <service>`
2. Check port is open: `ss -tlnp | grep <port>`
3. Verify client configuration points to correct URL

### Disk space issues

```bash
# Check cache sizes
du -sh /srv/cache/*

# Prune Docker registry (if using)
docker exec registry bin/registry garbage-collect /etc/docker/registry/config.yml

# Clear Squid cache
sudo systemctl stop squid-cache
sudo rm -rf /srv/cache/squid/*
sudo systemctl start squid-cache
```

## Uninstallation

```bash
sudo ./scripts/uninstall.sh
```

This will:
1. Stop and disable all services
2. Remove systemd unit files
3. Optionally remove cache directories
4. Optionally remove service users

## License

MIT License - See LICENSE file for details.

## Contributing

Contributions are welcome! Please read CONTRIBUTING.md for guidelines.

## Roadmap

- **v1** (Current): Core caching (devpi, Verdaccio, sccache, Squid, Docker)
- **v2**: Go module proxy, Maven/Gradle cache, ccache
- **v3**: DNS-based service discovery (.local hostnames), metrics dashboard
- **v4**: Rootless deployment, distributed caching
