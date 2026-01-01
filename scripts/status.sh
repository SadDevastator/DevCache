#!/usr/bin/env bash
#
# DevCache Status Script
# Shows status of all cache services and storage usage
#

set -euo pipefail

# Load configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Source global config if available
if [[ -f /etc/devcache/devcache.conf ]]; then
    source /etc/devcache/devcache.conf
elif [[ -f "$PROJECT_DIR/config/devcache.conf" ]]; then
    source "$PROJECT_DIR/config/devcache.conf"
fi

# Default values (can be overridden by devcache.conf)
DEVCACHE_HOST="${DEVCACHE_HOST:-127.0.0.1}"
DEVPI_PORT="${DEVPI_PORT:-3141}"
VERDACCIO_PORT="${VERDACCIO_PORT:-4873}"
SQUID_PORT="${SQUID_PORT:-3128}"
DOCKER_REGISTRY_PORT="${DOCKER_REGISTRY_PORT:-5000}"
CACHE_BASE_DIR="${CACHE_BASE_DIR:-/srv/cache}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

# ===================
# Helper Functions
# ===================

print_header() {
    echo ""
    echo -e "${BOLD}${CYAN}$1${NC}"
    echo "────────────────────────────────────────"
}

check_service() {
    local service=$1
    local port=$2
    local name=$3
    
    local status
    local status_color
    local active_state
    
    if systemctl is-active --quiet "$service" 2>/dev/null; then
        active_state="running"
        status_color="${GREEN}"
    elif systemctl is-enabled --quiet "$service" 2>/dev/null; then
        active_state="stopped (enabled)"
        status_color="${YELLOW}"
    elif systemctl list-unit-files | grep -q "^${service}"; then
        active_state="stopped (disabled)"
        status_color="${YELLOW}"
    else
        active_state="not installed"
        status_color="${RED}"
    fi
    
    # Check port if service is running
    local port_status=""
    if [[ "$active_state" == "running" ]] && [[ -n "$port" ]]; then
        if ss -tlnp 2>/dev/null | grep -q ":${port} "; then
            port_status="${GREEN}(port ${port} open)${NC}"
        else
            port_status="${YELLOW}(port ${port} not listening)${NC}"
        fi
    fi
    
    printf "  %-20s ${status_color}%-20s${NC} %s\n" "$name" "$active_state" "$port_status"
}

check_cache_size() {
    local path=$1
    local name=$2
    
    if [[ -d "$path" ]]; then
        local size
        size=$(du -sh "$path" 2>/dev/null | cut -f1)
        printf "  %-20s %s\n" "$name" "$size"
    else
        printf "  %-20s ${YELLOW}not created${NC}\n" "$name"
    fi
}

# ===================
# Main
# ===================

echo ""
echo -e "${BOLD}╔══════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║        DevCache Status Dashboard         ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════╝${NC}"

# Service Status
print_header "📦 Service Status"
check_service "devpi.service" "$DEVPI_PORT" "devpi (Python)"
check_service "verdaccio.service" "$VERDACCIO_PORT" "Verdaccio (npm)"
check_service "squid-cache.service" "$SQUID_PORT" "Squid (HTTP)"
check_service "sccache.service" "" "sccache (Rust)"
check_service "docker-registry.service" "$DOCKER_REGISTRY_PORT" "Docker Registry"

# Cache Target Status
print_header "🎯 Umbrella Target"
if systemctl is-active --quiet cache.target 2>/dev/null; then
    echo -e "  cache.target         ${GREEN}active${NC}"
elif systemctl is-enabled --quiet cache.target 2>/dev/null; then
    echo -e "  cache.target         ${YELLOW}enabled (inactive)${NC}"
else
    echo -e "  cache.target         ${RED}not configured${NC}"
fi

# Storage Usage
print_header "💾 Cache Storage Usage"
if [[ -d "$CACHE_BASE_DIR" ]]; then
    check_cache_size "$CACHE_BASE_DIR/devpi" "devpi"
    check_cache_size "$CACHE_BASE_DIR/verdaccio" "Verdaccio"
    check_cache_size "$CACHE_BASE_DIR/squid" "Squid"
    check_cache_size "$CACHE_BASE_DIR/sccache" "sccache"
    check_cache_size "$CACHE_BASE_DIR/docker-registry" "Docker Registry"
    echo ""
    echo -e "  ${BOLD}Total:${NC}               $(du -sh "$CACHE_BASE_DIR" 2>/dev/null | cut -f1)"
else
    echo -e "  ${RED}Cache directory not created: $CACHE_BASE_DIR${NC}"
fi

# Disk Space
print_header "📊 Disk Space"
df -h "$CACHE_BASE_DIR" 2>/dev/null | tail -1 | awk '{print "  Filesystem: " $1 "\n  Size: " $2 "\n  Used: " $3 " (" $5 ")\n  Available: " $4}'

# Quick Commands
print_header "⚡ Quick Commands"
echo "  Start all:    sudo systemctl start cache.target"
echo "  Stop all:     sudo systemctl stop cache.target"
echo "  Restart all:  sudo systemctl restart cache.target"
echo "  View logs:    journalctl -u 'devpi' -u 'verdaccio' -u 'squid-cache' -f"

# Service URLs
print_header "🌐 Service URLs"
echo "  devpi:        http://${DEVCACHE_HOST}:${DEVPI_PORT}"
echo "  Verdaccio:    http://${DEVCACHE_HOST}:${VERDACCIO_PORT}"
echo "  Squid Proxy:  http://${DEVCACHE_HOST}:${SQUID_PORT}"
echo "  Docker:       http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}"

echo ""
