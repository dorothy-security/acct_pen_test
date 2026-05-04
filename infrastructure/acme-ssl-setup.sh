#!/bin/bash
# SSL Certificate Setup via Let's Encrypt (ACME)
# Usage: sudo bash acme-ssl-setup.sh YOUR-DOMAIN.COM
# Requires: Domain DNS A record pointing to this VPS

set -euo pipefail

if [ $# -eq 0 ]; then
    echo "Usage: $0 YOUR-DOMAIN.COM"
    exit 1
fi

DOMAIN="$1"
EMAIL="admin@${DOMAIN}"  # Change if desired

echo "[*] Obtaining SSL certificate for ${DOMAIN} and *.${DOMAIN}..."

# Stop nginx temporarily if running (certbot standalone mode)
systemctl stop nginx 2>/dev/null || true
docker stop nginx-proxy 2>/dev/null || true

# Obtain certificate
certbot certonly --standalone \
    --preferred-challenges http \
    --agree-tos \
    --email "${EMAIL}" \
    -d "${DOMAIN}" \
    -d "*.${DOMAIN}" \
    --non-interactive

# Restart services
systemctl start nginx 2>/dev/null || true
docker start nginx-proxy 2>/dev/null || true

# Symlink for Docker
mkdir -p /etc/letsencrypt
# Certificates are already in /etc/letsencrypt by default

# Auto-renewal cron
cat > /etc/cron.d/certbot-renew << 'EOF'
0 3 * * * /usr/bin/certbot renew --quiet --post-hook "systemctl reload nginx"
EOF

echo "[+] SSL certificate obtained for ${DOMAIN}"
echo "[+] Auto-renewal cron installed at /etc/cron.d/certbot-renew"

# Show expiry
openssl x509 -in /etc/letsencrypt/live/${DOMAIN}/fullchain.pem -noout -enddate