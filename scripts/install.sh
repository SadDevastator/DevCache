#!/usr/bin/env bash
#
# DevCache Installation Script
# Installs and configures all caching services for Arch Linux
#
# Usage: sudo ./install.sh [options]
#
# Options:
#   --no-devpi         Skip devpi installation
#   --no-verdaccio     Skip Verdaccio installation
#   --no-squid         Skip Squid installation
#   --no-sccache       Skip sccache installation
#   --no-docker        Skip Docker registry installation
#   --services LIST    Install only specified services (comma-separated)
#   --cache-dir DIR    Use custom cache directory (default: /srv/cache)
#   --host HOST        Host address to bind services (default: 127.0.0.1)
#   --devpi-port PORT  Port for devpi (default: 3141)
#   --verdaccio-port PORT  Port for Verdaccio (default: 4873)
#   --squid-port PORT  Port for Squid (default: 3128)
#   --docker-port PORT Port for Docker registry (default: 5000)
#   --help             Show this help message
#

set -euo pipefail

# ===================
# Configuration
# ===================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Source project config for defaults
if [[ -f "$PROJECT_DIR/config/devcache.conf" ]]; then
    source "$PROJECT_DIR/config/devcache.conf"
fi

# Default settings (can be overridden by devcache.conf or command line)
CACHE_BASE_DIR="${CACHE_BASE_DIR:-/srv/cache}"
CONFIG_DIR="${DEVCACHE_CONFIG_DIR:-/etc/devcache}"
SYSTEMD_DIR="/etc/systemd/system"

# Port defaults (from devcache.conf or fallback)
DEVCACHE_HOST="${DEVCACHE_HOST:-127.0.0.1}"
DEVPI_PORT="${DEVPI_PORT:-3141}"
VERDACCIO_PORT="${VERDACCIO_PORT:-4873}"
SQUID_PORT="${SQUID_PORT:-3128}"
DOCKER_REGISTRY_PORT="${DOCKER_REGISTRY_PORT:-5000}"

# Service flags
INSTALL_DEVPI=true
INSTALL_VERDACCIO=true
INSTALL_SQUID=true
INSTALL_SCCACHE=true
INSTALL_DOCKER_REGISTRY=false  # Disabled by default

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ===================
# Helper Functions
# ===================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi
}

check_arch() {
    if [[ ! -f /etc/arch-release ]]; then
        log_warn "This script is designed for Arch Linux. Proceeding anyway..."
    fi
}

show_help() {
    head -25 "$0" | tail -22
    exit 0
}

# ===================
# Parse Arguments
# ===================

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --no-devpi)
                INSTALL_DEVPI=false
                shift
                ;;
            --no-verdaccio)
                INSTALL_VERDACCIO=false
                shift
                ;;
            --no-squid)
                INSTALL_SQUID=false
                shift
                ;;
            --no-sccache)
                INSTALL_SCCACHE=false
                shift
                ;;
            --no-docker)
                INSTALL_DOCKER_REGISTRY=false
                shift
                ;;
            --with-docker)
                INSTALL_DOCKER_REGISTRY=true
                shift
                ;;
            --services)
                INSTALL_DEVPI=false
                INSTALL_VERDACCIO=false
                INSTALL_SQUID=false
                INSTALL_SCCACHE=false
                INSTALL_DOCKER_REGISTRY=false
                IFS=',' read -ra SERVICES <<< "$2"
                for svc in "${SERVICES[@]}"; do
                    case "$svc" in
                        devpi) INSTALL_DEVPI=true ;;
                        verdaccio) INSTALL_VERDACCIO=true ;;
                        squid) INSTALL_SQUID=true ;;
                        sccache) INSTALL_SCCACHE=true ;;
                        docker|docker-registry) INSTALL_DOCKER_REGISTRY=true ;;
                        *) log_warn "Unknown service: $svc" ;;
                    esac
                done
                shift 2
                ;;
            --cache-dir)
                CACHE_BASE_DIR="$2"
                shift 2
                ;;
            --host)
                DEVCACHE_HOST="$2"
                shift 2
                ;;
            --devpi-port)
                DEVPI_PORT="$2"
                shift 2
                ;;
            --verdaccio-port)
                VERDACCIO_PORT="$2"
                shift 2
                ;;
            --squid-port)
                SQUID_PORT="$2"
                shift 2
                ;;
            --docker-port)
                DOCKER_REGISTRY_PORT="$2"
                shift 2
                ;;
            --help|-h)
                show_help
                ;;
            *)
                log_error "Unknown option: $1"
                show_help
                ;;
        esac
    done
}

# ===================
# Installation Functions
# ===================

install_system_packages() {
    log_info "Installing system packages..."
    
    local packages=()
    
    if [[ "$INSTALL_SQUID" == true ]]; then
        packages+=(squid)
    fi
    
    if [[ "$INSTALL_SCCACHE" == true ]]; then
        packages+=(sccache)
    fi
    
    if [[ "$INSTALL_DEVPI" == true ]] || [[ "$INSTALL_VERDACCIO" == true ]]; then
        packages+=(python python-pipx nodejs npm)
    fi
    
    if [[ ${#packages[@]} -gt 0 ]]; then
        pacman -S --needed --noconfirm "${packages[@]}"
    fi
    
    log_success "System packages installed"
}

create_service_user() {
    local username=$1
    local home_dir=$2
    
    if id "$username" &>/dev/null; then
        log_info "User $username already exists"
    else
        log_info "Creating service user: $username"
        useradd --system --create-home --home-dir "$home_dir" --shell /usr/bin/nologin "$username"
    fi
}

create_cache_directories() {
    log_info "Creating cache directories..."
    
    mkdir -p "$CACHE_BASE_DIR"
    
    if [[ "$INSTALL_DEVPI" == true ]]; then
        mkdir -p "$CACHE_BASE_DIR/devpi"
        chown devpi:devpi "$CACHE_BASE_DIR/devpi"
        chmod 750 "$CACHE_BASE_DIR/devpi"
    fi
    
    if [[ "$INSTALL_VERDACCIO" == true ]]; then
        mkdir -p "$CACHE_BASE_DIR/verdaccio/storage"
        mkdir -p "$CACHE_BASE_DIR/verdaccio/plugins"
        chown -R verdaccio:verdaccio "$CACHE_BASE_DIR/verdaccio"
        chmod 750 "$CACHE_BASE_DIR/verdaccio"
    fi
    
    if [[ "$INSTALL_SQUID" == true ]]; then
        mkdir -p "$CACHE_BASE_DIR/squid"
        mkdir -p /var/log/squid
        mkdir -p /run/squid-cache
        chown -R squid:squid "$CACHE_BASE_DIR/squid"
        chown -R squid:squid /var/log/squid
        chown -R squid:squid /run/squid-cache
        chmod 750 "$CACHE_BASE_DIR/squid"
    fi
    
    if [[ "$INSTALL_SCCACHE" == true ]]; then
        mkdir -p "$CACHE_BASE_DIR/sccache"
        chown sccache:sccache "$CACHE_BASE_DIR/sccache"
        chmod 750 "$CACHE_BASE_DIR/sccache"
    fi
    
    if [[ "$INSTALL_DOCKER_REGISTRY" == true ]]; then
        mkdir -p "$CACHE_BASE_DIR/docker-registry"
        chown docker-registry:docker-registry "$CACHE_BASE_DIR/docker-registry"
        chmod 750 "$CACHE_BASE_DIR/docker-registry"
    fi
    
    log_success "Cache directories created"
}

install_devpi() {
    if [[ "$INSTALL_DEVPI" != true ]]; then
        return
    fi
    
    log_info "Installing devpi..."
    
    # Create service user
    create_service_user "devpi" "/home/devpi"
    
    # Install devpi via pipx as the service user
    sudo -u devpi bash -c 'export PATH="$HOME/.local/bin:$PATH" && pipx install devpi-server devpi-client'
    
    # Initialize devpi if not already initialized
    if [[ ! -f "$CACHE_BASE_DIR/devpi/.serverversion" ]]; then
        log_info "Initializing devpi server..."
        sudo -u devpi /home/devpi/.local/bin/devpi-server --serverdir="$CACHE_BASE_DIR/devpi" --init
    fi
    
    log_success "devpi installed"
}

install_verdaccio() {
    if [[ "$INSTALL_VERDACCIO" != true ]]; then
        return
    fi
    
    log_info "Installing Verdaccio..."
    
    # Create service user
    create_service_user "verdaccio" "/home/verdaccio"
    
    # Set up npm directory for service user
    sudo -u verdaccio mkdir -p /home/verdaccio/.local/share/npm
    
    # Install Verdaccio globally for the service user
    sudo -u verdaccio bash -c 'export NPM_CONFIG_PREFIX="$HOME/.local/share/npm" && npm install -g verdaccio'
    
    # Create htpasswd file
    touch "$CACHE_BASE_DIR/verdaccio/htpasswd"
    chown verdaccio:verdaccio "$CACHE_BASE_DIR/verdaccio/htpasswd"
    
    log_success "Verdaccio installed"
}

install_squid() {
    if [[ "$INSTALL_SQUID" != true ]]; then
        return
    fi
    
    log_info "Configuring Squid..."
    
    # Squid user is created by the package
    
    # Initialize cache directory
    if [[ ! -d "$CACHE_BASE_DIR/squid/00" ]]; then
        log_info "Initializing Squid cache directory..."
        squid -N -z -f "$CONFIG_DIR/squid/squid.conf" 2>/dev/null || true
    fi
    
    log_success "Squid configured"
}

install_sccache() {
    if [[ "$INSTALL_SCCACHE" != true ]]; then
        return
    fi
    
    log_info "Configuring sccache..."
    
    # Create service user
    create_service_user "sccache" "/home/sccache"
    
    # Create environment file
    mkdir -p /etc/environment.d
    cat > /etc/environment.d/sccache.conf << 'EOF'
SCCACHE_DIR=/srv/cache/sccache
SCCACHE_CACHE_SIZE=50G
RUSTC_WRAPPER=/usr/bin/sccache
EOF
    
    log_success "sccache configured"
}

install_docker_registry() {
    if [[ "$INSTALL_DOCKER_REGISTRY" != true ]]; then
        return
    fi
    
    log_info "Installing Docker Registry..."
    
    # Create service user
    create_service_user "docker-registry" "/home/docker-registry"
    
    # Download registry binary if not present
    if [[ ! -f /usr/local/bin/registry ]]; then
        log_info "Downloading Docker Registry binary..."
        local REGISTRY_VERSION="2.8.3"
        local REGISTRY_URL="https://github.com/distribution/distribution/releases/download/v${REGISTRY_VERSION}/registry_${REGISTRY_VERSION}_linux_amd64.tar.gz"
        
        curl -L "$REGISTRY_URL" -o /tmp/registry.tar.gz
        tar -xzf /tmp/registry.tar.gz -C /tmp
        mv /tmp/registry /usr/local/bin/registry
        chmod 755 /usr/local/bin/registry
        rm -f /tmp/registry.tar.gz
    fi
    
    # Generate signing key for schema1 compatibility
    if [[ ! -f "$CONFIG_DIR/docker-registry/signing-key.pem" ]]; then
        openssl genrsa -out "$CONFIG_DIR/docker-registry/signing-key.pem" 4096
        chown docker-registry:docker-registry "$CONFIG_DIR/docker-registry/signing-key.pem"
        chmod 600 "$CONFIG_DIR/docker-registry/signing-key.pem"
    fi
    
    log_success "Docker Registry installed"
}

install_config_files() {
    log_info "Installing configuration files..."
    
    mkdir -p "$CONFIG_DIR"
    
    # Install and update main configuration file with current settings
    log_info "Creating main configuration file..."
    cat > "$CONFIG_DIR/devcache.conf" << EOF
# DevCache Global Configuration
# Generated by install.sh on $(date)
# Edit this file to change service ports and settings

# ===================
# Network Configuration
# ===================

# Host address for all services (use 0.0.0.0 to allow external access)
DEVCACHE_HOST="${DEVCACHE_HOST}"

# ===================
# Service Ports
# ===================

# devpi - Python PyPI cache
DEVPI_PORT=${DEVPI_PORT}

# Verdaccio - npm/yarn/pnpm registry cache
VERDACCIO_PORT=${VERDACCIO_PORT}

# Squid - HTTP caching proxy
SQUID_PORT=${SQUID_PORT}

# Docker Registry - pull-through cache
DOCKER_REGISTRY_PORT=${DOCKER_REGISTRY_PORT}

# ===================
# Cache Storage
# ===================

# Base directory for all cache storage
CACHE_BASE_DIR="${CACHE_BASE_DIR}"

# Individual service cache directories
DEVPI_CACHE_DIR="\${CACHE_BASE_DIR}/devpi"
VERDACCIO_CACHE_DIR="\${CACHE_BASE_DIR}/verdaccio"
SQUID_CACHE_DIR="\${CACHE_BASE_DIR}/squid"
SCCACHE_CACHE_DIR="\${CACHE_BASE_DIR}/sccache"
DOCKER_REGISTRY_CACHE_DIR="\${CACHE_BASE_DIR}/docker-registry"

# ===================
# sccache Configuration
# ===================

# Maximum cache size for sccache
SCCACHE_CACHE_SIZE="${SCCACHE_CACHE_SIZE:-50G}"

# ===================
# Squid Configuration
# ===================

# Squid cache size in MB
SQUID_CACHE_SIZE_MB=${SQUID_CACHE_SIZE_MB:-51200}

# Squid memory cache size
SQUID_MEM_CACHE_SIZE="${SQUID_MEM_CACHE_SIZE:-512 MB}"

# ===================
# Configuration Directory
# ===================

# Where configuration files are installed
DEVCACHE_CONFIG_DIR="${CONFIG_DIR}"
EOF
    
    if [[ "$INSTALL_DEVPI" == true ]]; then
        mkdir -p "$CONFIG_DIR/devpi"
        cp "$PROJECT_DIR/config/devpi/README.conf" "$CONFIG_DIR/devpi/"
    fi
    
    if [[ "$INSTALL_VERDACCIO" == true ]]; then
        mkdir -p "$CONFIG_DIR/verdaccio"
        cp "$PROJECT_DIR/config/verdaccio/config.yaml" "$CONFIG_DIR/verdaccio/"
    fi
    
    if [[ "$INSTALL_SQUID" == true ]]; then
        mkdir -p "$CONFIG_DIR/squid"
        cp "$PROJECT_DIR/config/squid/squid.conf" "$CONFIG_DIR/squid/"
        # Update squid config with configured port
        sed -i "s/http_port 127.0.0.1:3128/http_port ${DEVCACHE_HOST}:${SQUID_PORT}/" "$CONFIG_DIR/squid/squid.conf"
    fi
    
    if [[ "$INSTALL_SCCACHE" == true ]]; then
        mkdir -p "$CONFIG_DIR/sccache"
        cp "$PROJECT_DIR/config/sccache/sccache.conf" "$CONFIG_DIR/sccache/"
    fi
    
    if [[ "$INSTALL_DOCKER_REGISTRY" == true ]]; then
        mkdir -p "$CONFIG_DIR/docker-registry"
        cp "$PROJECT_DIR/config/docker-registry/config.yml" "$CONFIG_DIR/docker-registry/"
        # Update docker registry config with configured port
        sed -i "s/addr: 127.0.0.1:5000/addr: ${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}/" "$CONFIG_DIR/docker-registry/config.yml"
        sed -i "s|host: http://127.0.0.1:5000|host: http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}|" "$CONFIG_DIR/docker-registry/config.yml"
    fi
    
    log_success "Configuration files installed"
}

install_systemd_units() {
    log_info "Installing systemd unit files..."
    
    if [[ "$INSTALL_DEVPI" == true ]]; then
        cp "$PROJECT_DIR/systemd/devpi.service" "$SYSTEMD_DIR/"
    fi
    
    if [[ "$INSTALL_VERDACCIO" == true ]]; then
        cp "$PROJECT_DIR/systemd/verdaccio.service" "$SYSTEMD_DIR/"
    fi
    
    if [[ "$INSTALL_SQUID" == true ]]; then
        cp "$PROJECT_DIR/systemd/squid-cache.service" "$SYSTEMD_DIR/"
    fi
    
    if [[ "$INSTALL_SCCACHE" == true ]]; then
        cp "$PROJECT_DIR/systemd/sccache.service" "$SYSTEMD_DIR/"
    fi
    
    if [[ "$INSTALL_DOCKER_REGISTRY" == true ]]; then
        cp "$PROJECT_DIR/systemd/docker-registry.service" "$SYSTEMD_DIR/"
    fi
    
    # Always install the umbrella target
    cp "$PROJECT_DIR/systemd/cache.target" "$SYSTEMD_DIR/"
    
    # Reload systemd
    systemctl daemon-reload
    
    log_success "Systemd unit files installed"
}

enable_services() {
    log_info "Enabling services..."
    
    # Enable the umbrella target
    systemctl enable cache.target
    
    log_success "Services enabled"
}

# ===================
# Main
# ===================

main() {
    echo "========================================"
    echo "  DevCache Installation Script"
    echo "========================================"
    echo ""
    
    parse_args "$@"
    check_root
    check_arch
    
    echo "Installation plan:"
    echo "  - Cache directory: $CACHE_BASE_DIR"
    echo "  - devpi:           $([ "$INSTALL_DEVPI" == true ] && echo 'Yes' || echo 'No')"
    echo "  - Verdaccio:       $([ "$INSTALL_VERDACCIO" == true ] && echo 'Yes' || echo 'No')"
    echo "  - Squid:           $([ "$INSTALL_SQUID" == true ] && echo 'Yes' || echo 'No')"
    echo "  - sccache:         $([ "$INSTALL_SCCACHE" == true ] && echo 'Yes' || echo 'No')"
    echo "  - Docker Registry: $([ "$INSTALL_DOCKER_REGISTRY" == true ] && echo 'Yes' || echo 'No')"
    echo ""
    
    read -p "Continue with installation? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Installation cancelled"
        exit 0
    fi
    
    install_system_packages
    install_config_files
    
    install_devpi
    install_verdaccio
    install_squid
    install_sccache
    install_docker_registry
    
    create_cache_directories
    install_systemd_units
    enable_services
    
    echo ""
    echo "========================================"
    log_success "DevCache installation complete!"
    echo "========================================"
    echo ""
    echo "Next steps:"
    echo "  1. Start services:    sudo systemctl start cache.target"
    echo "  2. Check status:      ./scripts/status.sh"
    echo "  3. Configure clients: ./scripts/configure-pip.sh"
    echo "                        ./scripts/configure-npm.sh"
    echo "                        ./scripts/configure-cargo.sh"
    echo ""
    echo "Service URLs:"
    [[ "$INSTALL_DEVPI" == true ]] && echo "  - devpi:     http://${DEVCACHE_HOST}:${DEVPI_PORT}"
    [[ "$INSTALL_VERDACCIO" == true ]] && echo "  - Verdaccio: http://${DEVCACHE_HOST}:${VERDACCIO_PORT}"
    [[ "$INSTALL_SQUID" == true ]] && echo "  - Squid:     http://${DEVCACHE_HOST}:${SQUID_PORT}"
    [[ "$INSTALL_DOCKER_REGISTRY" == true ]] && echo "  - Docker:    http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}"
    echo ""
}

main "$@"
