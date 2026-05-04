#!/bin/bash
# VPS Bootstrap Script for Phishing Infrastructure
# Tested on: Ubuntu 22.04 LTS / Debian 12
# Usage: sudo bash vps-setup.sh

set -euo pipefail

echo "[*] Starting VPS bootstrap for phishing infrastructure..."
echo "[!] Ensure you have SSH key access and sudo privileges."

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
err() { echo -e "${RED}[-]${NC} $1"; }

# Check root
if [ "$EUID" -ne 0 ]; then
    err "Please run as root (sudo)"
    exit 1
fi

# --- System Updates ---
log "Updating system packages..."
apt update && apt upgrade -y
apt autoremove -y

# --- Install Dependencies ---
log "Installing core dependencies..."
apt install -y \
    curl \
    wget \
    git \
    ufw \
    htop \
    tmux \
    net-tools \
    dnsutils \
    jq \
    unzip \
    make \
    gcc \
    ca-certificates \
    gnupg \
    lsb-release \
    certbot \
    python3-pip \
    openssl \
    sqlite3 \
    apache2-utils

# --- Install Go ---
log "Installing Go 1.22..."
GO_VERSION="1.22.2"
wget -q "https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz" -O /tmp/go.tar.gz
rm -rf /usr/local/go && tar -C /usr/local -xzf /tmp/go.tar.gz
echo 'export PATH=$PATH:/usr/local/go/bin' >> /etc/profile
export PATH=$PATH:/usr/local/go/bin
rm /tmp/go.tar.gz
go version || { err "Go installation failed"; exit 1; }
log "Go $(go version) installed."

# --- Install Docker ---
log "Installing Docker..."
curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
sh /tmp/get-docker.sh
systemctl enable docker
systemctl start docker
usermod -aG docker "$SUDO_USER" 2>/dev/null || true
docker --version || { err "Docker installation failed"; exit 1; }
log "Docker installed."

# --- Install Docker Compose ---
log "Installing Docker Compose..."
DOCKER_COMPOSE_VERSION="v2.27.0"
curl -SL "https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-linux-x86_64" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
docker-compose --version || { err "Docker Compose installation failed"; exit 1; }
log "Docker Compose installed."

# --- Clone Evilginx2 ---
log "Cloning Evilginx2..."
if [ ! -d "/opt/evilginx2" ]; then
    git clone https://github.com/kgretzky/evilginx2.git /opt/evilginx2
    cd /opt/evilginx2
    make
    log "Evilginx2 built successfully."
else
    warn "/opt/evilginx2 already exists, skipping clone."
fi

# --- Clone Evilgophish (optional wrapper) ---
log "Cloning Evilgophish..."
if [ ! -d "/opt/evilgophish" ]; then
    git clone https://github.com/fin3ss3g0d/evilgophish.git /opt/evilgophish
    log "Evilgophish cloned."
else
    warn "/opt/evilgophish already exists, skipping clone."
fi

# --- Build GoPhish from source (hardened) ---
log "Building hardened GoPhish..."
if [ ! -d "/opt/gophish" ]; then
    git clone https://github.com/gophish/gophish.git /opt/gophish
    cd /opt/gophish
    
    # Rename default ServerName to avoid signature detection
    warn "Modifying GoPhish ServerName from 'gophish' to 'nginx'..."
    sed -i 's/const ServerName = "gophish"/const ServerName = "nginx"/' config/config.go
    
    # Rename default tracking parameter from 'rid'
    warn "Modifying tracking parameter from 'rid' to 'user_id'..."
    sed -i 's/const RecipientParameter = "rid"/const RecipientParameter = "user_id"/' models/campaign.go
    
    # Build
    go build -o build/gophish .
    log "Hardened GoPhish built successfully."
else
    warn "/opt/gophish already exists, skipping clone."
fi

# --- Firewall Configuration ---
log "Configuring UFW firewall..."
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow ssh
ufw allow 80/tcp comment "HTTP - Let's Encrypt"
ufw allow 443/tcp comment "HTTPS - Evilginx2"
ufw allow 3333/tcp comment "GoPhish Admin Panel"
ufw allow 53/udp comment "DNS for Evilginx2"
ufw --force enable
log "Firewall configured and enabled."

# --- System Tuning ---
log "Applying system optimizations..."

# Increase file limits
cat >> /etc/security/limits.conf << 'EOF'
* soft nofile 65535
* hard nofile 65535
EOF

# Kernel tweaks for higher connections
cat >> /etc/sysctl.conf << 'EOF'
net.ipv4.tcp_tw_reuse = 1
net.ipv4.ip_local_port_range = 1024 65535
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535
net.ipv4.tcp_fin_timeout = 15
EOF

sysctl -p

# --- Directory Structure ---
log "Creating directory structure..."
mkdir -p /opt/phish-campaign/{phishlets,gophish-templates/email-templates,gophish-imports,opsec,reporting}
mkdir -p /root/.evilginx/crt

# --- Summary ---
echo ""
echo "============================================="
echo -e "${GREEN} VPS Bootstrap Complete!${NC}"
echo "============================================="
echo ""
echo "Installed:"
echo "  - Go $GO_VERSION"
echo "  - Docker + Docker Compose"
echo "  - Evilginx2 (built at /opt/evilginx2)"
echo "  - Evilgophish (cloned at /opt/evilgophish)"
echo "  - GoPhish (hardened at /opt/gophish)"
echo ""
echo "Firewall Rules:"
echo "  - SSH (22)"
echo "  - HTTP (80)"
echo "  - HTTPS (443)"
echo "  - GoPhish Admin (3333)"
echo "  - DNS (53/udp)"
echo ""
echo "Next Steps:"
echo "  1. Set up DNS A record for your domain → VPS IP"
echo "  2. Run: bash infrastructure/acme-ssl-setup.sh YOUR-DOMAIN.COM"
echo "  3. Configure Cloudflare as a CDN redirector (optional)"
echo "  4. Start Evilginx2 and load your phishlets"
echo "  5. Start GoPhish and create your campaign"