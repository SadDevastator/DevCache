#!/usr/bin/env bash
#
# DevCache Uninstallation Script
# Removes all caching services and optionally cache data
#
# Usage: sudo ./uninstall.sh [options]
#
# Options:
#   --keep-cache    Keep cache data in /srv/cache
#   --keep-users    Keep service users
#   --keep-config   Keep configuration files
#   --help          Show this help message
#

set -euo pipefail

# ===================
# Configuration
# ===================

CACHE_BASE_DIR="/srv/cache"
CONFIG_DIR="/etc/devcache"
SYSTEMD_DIR="/etc/systemd/system"

# Flags
REMOVE_CACHE=true
REMOVE_USERS=true
REMOVE_CONFIG=true

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

show_help() {
    head -15 "$0" | tail -12
    exit 0
}

# ===================
# Parse Arguments
# ===================

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --keep-cache)
                REMOVE_CACHE=false
                shift
                ;;
            --keep-users)
                REMOVE_USERS=false
                shift
                ;;
            --keep-config)
                REMOVE_CONFIG=false
                shift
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
# Uninstallation Functions
# ===================

stop_services() {
    log_info "Stopping services..."
    
    systemctl stop cache.target 2>/dev/null || true
    systemctl stop devpi.service 2>/dev/null || true
    systemctl stop verdaccio.service 2>/dev/null || true
    systemctl stop squid-cache.service 2>/dev/null || true
    systemctl stop sccache.service 2>/dev/null || true
    systemctl stop docker-registry.service 2>/dev/null || true
    
    log_success "Services stopped"
}

disable_services() {
    log_info "Disabling services..."
    
    systemctl disable cache.target 2>/dev/null || true
    systemctl disable devpi.service 2>/dev/null || true
    systemctl disable verdaccio.service 2>/dev/null || true
    systemctl disable squid-cache.service 2>/dev/null || true
    systemctl disable sccache.service 2>/dev/null || true
    systemctl disable docker-registry.service 2>/dev/null || true
    
    log_success "Services disabled"
}

remove_systemd_units() {
    log_info "Removing systemd unit files..."
    
    rm -f "$SYSTEMD_DIR/cache.target"
    rm -f "$SYSTEMD_DIR/devpi.service"
    rm -f "$SYSTEMD_DIR/verdaccio.service"
    rm -f "$SYSTEMD_DIR/squid-cache.service"
    rm -f "$SYSTEMD_DIR/sccache.service"
    rm -f "$SYSTEMD_DIR/docker-registry.service"
    
    systemctl daemon-reload
    
    log_success "Systemd unit files removed"
}

remove_config_files() {
    if [[ "$REMOVE_CONFIG" != true ]]; then
        log_info "Keeping configuration files"
        return
    fi
    
    log_info "Removing configuration files..."
    
    rm -rf "$CONFIG_DIR"
    rm -f /etc/environment.d/sccache.conf
    
    log_success "Configuration files removed"
}

remove_cache_data() {
    if [[ "$REMOVE_CACHE" != true ]]; then
        log_info "Keeping cache data in $CACHE_BASE_DIR"
        return
    fi
    
    log_warn "This will delete all cached data!"
    read -p "Are you sure? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Keeping cache data"
        return
    fi
    
    log_info "Removing cache data..."
    
    rm -rf "$CACHE_BASE_DIR/devpi"
    rm -rf "$CACHE_BASE_DIR/verdaccio"
    rm -rf "$CACHE_BASE_DIR/squid"
    rm -rf "$CACHE_BASE_DIR/sccache"
    rm -rf "$CACHE_BASE_DIR/docker-registry"
    
    # Remove base dir if empty
    rmdir "$CACHE_BASE_DIR" 2>/dev/null || true
    
    log_success "Cache data removed"
}

remove_service_users() {
    if [[ "$REMOVE_USERS" != true ]]; then
        log_info "Keeping service users"
        return
    fi
    
    log_info "Removing service users..."
    
    for user in devpi verdaccio sccache docker-registry; do
        if id "$user" &>/dev/null; then
            userdel -r "$user" 2>/dev/null || userdel "$user" 2>/dev/null || true
            log_info "Removed user: $user"
        fi
    done
    
    log_success "Service users removed"
}

remove_docker_registry_binary() {
    log_info "Removing Docker Registry binary..."
    rm -f /usr/local/bin/registry
    log_success "Docker Registry binary removed"
}

# ===================
# Main
# ===================

main() {
    echo "========================================"
    echo "  DevCache Uninstallation Script"
    echo "========================================"
    echo ""
    
    parse_args "$@"
    check_root
    
    echo "Uninstallation plan:"
    echo "  - Remove cache data:  $([ "$REMOVE_CACHE" == true ] && echo 'Yes' || echo 'No')"
    echo "  - Remove users:       $([ "$REMOVE_USERS" == true ] && echo 'Yes' || echo 'No')"
    echo "  - Remove config:      $([ "$REMOVE_CONFIG" == true ] && echo 'Yes' || echo 'No')"
    echo ""
    
    read -p "Continue with uninstallation? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Uninstallation cancelled"
        exit 0
    fi
    
    stop_services
    disable_services
    remove_systemd_units
    remove_config_files
    remove_cache_data
    remove_service_users
    remove_docker_registry_binary
    
    echo ""
    echo "========================================"
    log_success "DevCache uninstallation complete!"
    echo "========================================"
    echo ""
    echo "Note: System packages (squid, sccache, etc.) were not removed."
    echo "Remove them manually if needed: pacman -Rs squid sccache"
    echo ""
}

main "$@"
