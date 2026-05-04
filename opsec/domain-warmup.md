# Domain Warm-Up Guide

Sending phishing emails from a fresh domain will trigger spam filters immediately.
Follow this warm-up process over 1-2 weeks before the engagement.

## Phase 1: DNS Configuration (Day 0)

Configure these DNS records **before sending any emails**:

### SPF Record (TXT)
v=spf1 mx ip4:[YOUR_VPS_IP]include:_spf.google.com -all

### DKIM Record (TXT)
Generate a 2048-bit DKIM key pair:
```bash
opendkim-genkey -D /etc/ssl/certs/ -d YOUR-DOMAIN.com -s default

# Add the resulting TXT record: ddefault._domainkey.Your-Domain.com

_dmarc.YOUR-DOMAIN.com  TXT  "v=DMARC1; p=none; rua=mailto:dmarc@YOUR-DOMAIN.com; pct=100"

## Start at p=none during warm-up — don't use p=reject or p=quarantine during a phishing campaign or your own emails will fail DMARC checks.


## Reverse DNS (PTR)
## Configure your VPS provider to set a PTR record matching your sending domain. Most providers (DigitalOcean, Vault, AWS) allow this in their control panel. 
