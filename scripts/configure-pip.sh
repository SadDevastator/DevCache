#!/usr/bin/env bash
#
# Configure pip to use local devpi cache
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

DEVPI_URL="http://${DEVCACHE_HOST}:${DEVPI_PORT}/root/pypi/+simple/"
PIP_CONFIG_DIR="$HOME/.config/pip"
PIP_CONFIG_FILE="$PIP_CONFIG_DIR/pip.conf"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}Configuring pip to use local devpi cache...${NC}"
echo ""

# Check if devpi is running
if ! curl -s "http://${DEVCACHE_HOST}:${DEVPI_PORT}" > /dev/null 2>&1; then
    echo -e "${YELLOW}Warning: devpi doesn't appear to be running at http://${DEVCACHE_HOST}:${DEVPI_PORT}${NC}"
    echo "Start it with: sudo systemctl start devpi"
    echo ""
fi

# Create config directory
mkdir -p "$PIP_CONFIG_DIR"

# Backup existing config
if [[ -f "$PIP_CONFIG_FILE" ]]; then
    cp "$PIP_CONFIG_FILE" "${PIP_CONFIG_FILE}.bak.$(date +%Y%m%d%H%M%S)"
    echo -e "${YELLOW}Backed up existing pip.conf${NC}"
fi

# Write new config
cat > "$PIP_CONFIG_FILE" << EOF
[global]
index-url = ${DEVPI_URL}
trusted-host = ${DEVCACHE_HOST}
timeout = 60

[install]
trusted-host = ${DEVCACHE_HOST}
EOF

echo -e "${GREEN}✓ pip configured!${NC}"
echo ""
echo "Configuration written to: $PIP_CONFIG_FILE"
echo ""
echo "Contents:"
echo "─────────────────────────────"
cat "$PIP_CONFIG_FILE"
echo "─────────────────────────────"
echo ""
echo "Test with: pip install --dry-run requests"
echo ""
echo "To revert, delete or edit: $PIP_CONFIG_FILE"
