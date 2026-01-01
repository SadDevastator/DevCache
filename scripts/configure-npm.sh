#!/usr/bin/env bash
#
# Configure npm/yarn/pnpm to use local Verdaccio cache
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
VERDACCIO_PORT="${VERDACCIO_PORT:-4873}"

VERDACCIO_URL="http://${DEVCACHE_HOST}:${VERDACCIO_PORT}/"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}Configuring npm/yarn/pnpm to use local Verdaccio cache...${NC}"
echo ""

# Check if Verdaccio is running
if ! curl -s "http://${DEVCACHE_HOST}:${VERDACCIO_PORT}" > /dev/null 2>&1; then
    echo -e "${YELLOW}Warning: Verdaccio doesn't appear to be running at http://${DEVCACHE_HOST}:${VERDACCIO_PORT}${NC}"
    echo "Start it with: sudo systemctl start verdaccio"
    echo ""
fi

# Configure npm
if command -v npm &> /dev/null; then
    npm config set registry "$VERDACCIO_URL"
    echo -e "${GREEN}✓ npm configured${NC}"
else
    echo -e "${YELLOW}npm not found, skipping${NC}"
fi

# Configure yarn (classic)
if command -v yarn &> /dev/null; then
    yarn config set registry "$VERDACCIO_URL" 2>/dev/null || true
    echo -e "${GREEN}✓ yarn configured${NC}"
else
    echo -e "${YELLOW}yarn not found, skipping${NC}"
fi

# Configure pnpm
if command -v pnpm &> /dev/null; then
    pnpm config set registry "$VERDACCIO_URL"
    echo -e "${GREEN}✓ pnpm configured${NC}"
else
    echo -e "${YELLOW}pnpm not found, skipping${NC}"
fi

echo ""
echo "Current registry settings:"
echo "─────────────────────────────"
command -v npm &> /dev/null && echo "npm:  $(npm config get registry)"
command -v yarn &> /dev/null && echo "yarn: $(yarn config get registry 2>/dev/null || echo 'not set')"
command -v pnpm &> /dev/null && echo "pnpm: $(pnpm config get registry)"
echo "─────────────────────────────"
echo ""
echo "Test with: npm info lodash"
echo ""
echo "To revert:"
echo "  npm config delete registry"
echo "  yarn config delete registry"
echo "  pnpm config delete registry"
