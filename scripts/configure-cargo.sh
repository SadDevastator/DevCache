#!/usr/bin/env bash
#
# Configure Cargo/Rust to use local caching (Squid proxy + sccache)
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
SQUID_PORT="${SQUID_PORT:-3128}"
SCCACHE_CACHE_DIR="${SCCACHE_CACHE_DIR:-/srv/cache/sccache}"
SCCACHE_CACHE_SIZE="${SCCACHE_CACHE_SIZE:-50G}"

SQUID_PROXY="http://${DEVCACHE_HOST}:${SQUID_PORT}"
SCCACHE_DIR="${SCCACHE_CACHE_DIR}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}Configuring Cargo/Rust to use local caching...${NC}"
echo ""

# Detect shell config file
SHELL_CONFIG=""
if [[ -f "$HOME/.zshrc" ]]; then
    SHELL_CONFIG="$HOME/.zshrc"
elif [[ -f "$HOME/.bashrc" ]]; then
    SHELL_CONFIG="$HOME/.bashrc"
elif [[ -f "$HOME/.profile" ]]; then
    SHELL_CONFIG="$HOME/.profile"
fi

if [[ -z "$SHELL_CONFIG" ]]; then
    echo -e "${YELLOW}Could not detect shell config file${NC}"
    echo "Please add the following to your shell configuration manually:"
    echo ""
    echo "# DevCache - Cargo/Rust caching"
    echo "export HTTP_PROXY=$SQUID_PROXY"
    echo "export HTTPS_PROXY=$SQUID_PROXY"
    echo "export RUSTC_WRAPPER=sccache"
    echo "export SCCACHE_DIR=$SCCACHE_DIR"
    echo "export SCCACHE_CACHE_SIZE=50G"
    exit 0
fi

# Check if already configured
if grep -q "DevCache - Cargo/Rust caching" "$SHELL_CONFIG" 2>/dev/null; then
    echo -e "${YELLOW}Cargo configuration already exists in $SHELL_CONFIG${NC}"
    echo "Remove the existing block first if you want to reconfigure."
    exit 0
fi

# Backup shell config
cp "$SHELL_CONFIG" "${SHELL_CONFIG}.bak.$(date +%Y%m%d%H%M%S)"
echo -e "${YELLOW}Backed up $SHELL_CONFIG${NC}"

# Add configuration
cat >> "$SHELL_CONFIG" << EOF

# DevCache - Cargo/Rust caching
# Proxy for crates.io downloads
export HTTP_PROXY=$SQUID_PROXY
export HTTPS_PROXY=$SQUID_PROXY

# sccache for compilation caching
export RUSTC_WRAPPER=sccache
export SCCACHE_DIR=$SCCACHE_DIR
export SCCACHE_CACHE_SIZE=$SCCACHE_CACHE_SIZE

# No proxy for localhost
export NO_PROXY=localhost,${DEVCACHE_HOST}
EOF

echo -e "${GREEN}✓ Cargo/Rust caching configured!${NC}"
echo ""
echo "Configuration added to: $SHELL_CONFIG"
echo ""
echo "Settings applied:"
echo "─────────────────────────────"
echo "HTTP_PROXY=$SQUID_PROXY"
echo "HTTPS_PROXY=$SQUID_PROXY"
echo "RUSTC_WRAPPER=sccache"
echo "SCCACHE_DIR=$SCCACHE_DIR"
echo "SCCACHE_CACHE_SIZE=$SCCACHE_CACHE_SIZE"
echo "─────────────────────────────"
echo ""
echo -e "${YELLOW}Run 'source $SHELL_CONFIG' or open a new terminal to apply changes${NC}"
echo ""
echo "Test with:"
echo "  cargo build  # Uses sccache for compilation"
echo "  sccache -s   # Show sccache statistics"
echo ""
echo "To revert, remove the 'DevCache - Cargo/Rust caching' block from $SHELL_CONFIG"
