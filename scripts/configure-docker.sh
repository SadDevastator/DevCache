#!/usr/bin/env bash
#
# Configure Docker to use local registry mirror
# Must be run as root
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
DOCKER_REGISTRY_PORT="${DOCKER_REGISTRY_PORT:-5000}"

REGISTRY_URL="http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}"
DOCKER_CONFIG_DIR="/etc/docker"
DOCKER_CONFIG_FILE="$DOCKER_CONFIG_DIR/daemon.json"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Check root
if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}This script must be run as root${NC}"
    echo "Usage: sudo $0"
    exit 1
fi

echo -e "${BLUE}Configuring Docker to use local registry mirror...${NC}"
echo ""

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
    echo -e "${RED}Docker is not installed${NC}"
    exit 1
fi

# Check if registry is running
if ! curl -s "http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}/v2/" > /dev/null 2>&1; then
    echo -e "${YELLOW}Warning: Docker registry doesn't appear to be running at http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}${NC}"
    echo "Start it with: sudo systemctl start docker-registry"
    echo ""
fi

# Create config directory
mkdir -p "$DOCKER_CONFIG_DIR"

# Handle existing config
if [[ -f "$DOCKER_CONFIG_FILE" ]]; then
    # Backup existing config
    cp "$DOCKER_CONFIG_FILE" "${DOCKER_CONFIG_FILE}.bak.$(date +%Y%m%d%H%M%S)"
    echo -e "${YELLOW}Backed up existing daemon.json${NC}"
    
    # Check if jq is available for proper JSON merging
    if command -v jq &> /dev/null; then
        # Merge with existing config
        EXISTING=$(cat "$DOCKER_CONFIG_FILE")
        echo "$EXISTING" | jq --arg url "$REGISTRY_URL" '. + {"registry-mirrors": [$url]}' > "$DOCKER_CONFIG_FILE"
        echo -e "${GREEN}Merged with existing configuration${NC}"
    else
        echo -e "${YELLOW}jq not found - checking if registry-mirrors already configured${NC}"
        if grep -q "registry-mirrors" "$DOCKER_CONFIG_FILE"; then
            echo -e "${YELLOW}registry-mirrors already exists in config. Please edit manually.${NC}"
            echo "Add to registry-mirrors array: $REGISTRY_URL"
            exit 1
        else
            echo -e "${RED}Cannot safely merge JSON without jq. Install jq or edit manually.${NC}"
            echo ""
            echo "Add this to $DOCKER_CONFIG_FILE:"
            echo '  "registry-mirrors": ["http://127.0.0.1:5000"]'
            exit 1
        fi
    fi
else
    # Create new config
    cat > "$DOCKER_CONFIG_FILE" << EOF
{
    "registry-mirrors": ["$REGISTRY_URL"],
    "insecure-registries": ["${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}"]
}
EOF
fi

echo -e "${GREEN}✓ Docker configured!${NC}"
echo ""
echo "Configuration written to: $DOCKER_CONFIG_FILE"
echo ""
echo "Contents:"
echo "─────────────────────────────"
cat "$DOCKER_CONFIG_FILE"
echo ""
echo "─────────────────────────────"
echo ""

# Restart Docker
echo "Restarting Docker daemon..."
systemctl restart docker

echo -e "${GREEN}✓ Docker restarted!${NC}"
echo ""
echo "Test with: docker pull alpine"
echo "Then check cache: curl http://${DEVCACHE_HOST}:${DOCKER_REGISTRY_PORT}/v2/_catalog"
echo ""
echo "To revert:"
echo "  1. Edit $DOCKER_CONFIG_FILE and remove registry-mirrors"
echo "  2. Restart Docker: sudo systemctl restart docker"
