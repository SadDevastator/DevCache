# Changelog

All notable changes to DevCache will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-01-01

### Added
- Initial release of DevCache
- **devpi** - Local PyPI cache for Python packages
  - Runs via pipx under dedicated service user
  - Port 3141
- **Verdaccio** - Local npm/yarn/pnpm registry cache
  - Runs via npm global under dedicated service user
  - Port 4873
- **Squid** - HTTP caching proxy
  - Optimized for Cargo registry, git, and general HTTP resources
  - Port 3128
- **sccache** - Rust compilation cache
  - Configurable cache size (default 50GB)
  - Environment-based configuration
- **Docker Registry** - Pull-through cache for Docker Hub
  - Port 5000
  - Registry v2 binary
- **Systemd Integration**
  - Individual service units for each cache
  - `cache.target` umbrella target for unified management
  - Automatic restart policies
  - Security hardening (NoNewPrivileges, ProtectSystem, etc.)
- **Installation Scripts**
  - `install.sh` - Full installation with options
  - `uninstall.sh` - Clean removal with options to keep data
  - `status.sh` - Dashboard showing all service status
- **Client Configuration Helpers**
  - `configure-pip.sh` - Set up pip to use devpi
  - `configure-npm.sh` - Set up npm/yarn/pnpm to use Verdaccio
  - `configure-cargo.sh` - Set up Cargo with Squid proxy and sccache
  - `configure-docker.sh` - Set up Docker registry mirror

### Security
- All services run under dedicated system users
- Services bind to localhost (127.0.0.1) by default
- Systemd security hardening enabled

### Documentation
- Comprehensive README with quick start guide
- Configuration documentation for all services
- Troubleshooting guide
- Contributing guidelines
