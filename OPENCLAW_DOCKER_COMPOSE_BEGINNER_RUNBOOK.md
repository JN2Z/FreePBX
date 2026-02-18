# OpenClaw Docker Compose Beginner Runbook (Ubuntu Server)

This runbook documents the full process from a fresh Ubuntu server to a working OpenClaw web UI, including the exact fixes for the common errors:

- `control ui requires HTTPS or localhost (secure context)`
- `device identity required`
- `gateway token mismatch`

It is written for beginners and for LAN usage where users access OpenClaw from other PCs.

---

## 1) Recommended baseline

### OS and hardware

- **OS (most tested/proven):** Ubuntu Server **24.04 LTS**
- **Minimum:** 2 vCPU, 2 GB RAM, 20 GB disk
- **Recommended:** 2-4 vCPU, 4 GB RAM, 30+ GB disk

### Why this OS

OpenClaw CI and Docker workflows are heavily Ubuntu-based, with Ubuntu 24.04 used in multiple CI jobs.

---

## 2) Fresh server setup (from zero)

Run these on your Ubuntu server.

```bash
sudo apt-get update && sudo apt-get -y upgrade
sudo apt-get install -y git curl ca-certificates
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker "$USER"
newgrp docker
docker --version
docker compose version
```

Clone OpenClaw and start setup:

```bash
git clone https://github.com/openclaw/openclaw.git
cd openclaw
./docker-setup.sh
```

### Onboarding choices (recommended for Docker)

When prompted in onboarding:

- Onboarding mode: **Manual**
- Gateway bind/network: **lan**
- Port: **18789**
- Auth mode: **token**
- Tailscale exposure: **Off**
- Install daemon/service: **No** (Docker already handles runtime)
- Configure channels now: optional (you can skip and add later)
- Configure skills now: optional (you can skip and install later)

---

## 3) Verify gateway is running

```bash
docker compose ps
docker compose logs --tail=100 openclaw-gateway
```

Expected in logs:

- `listening on ws://0.0.0.0:18789`

---

## 4) Understand LAN browser access problem

If users open:

- `http://<server-ip>:18789`

the browser is **not** in a secure context (not HTTPS, not localhost).  
By default OpenClaw blocks this and returns:

- `disconnected (1008): control ui requires HTTPS or localhost (secure context)`

For quick LAN onboarding without per-PC cert installs, enable token-only auth over HTTP.

---

## 5) Enable HTTP LAN mode (quickest beginner path)

> Security tradeoff: this is easier, but weaker than HTTPS + SSO/reverse proxy.

### 5.1 Backup config

```bash
cp ~/.openclaw/openclaw.json ~/.openclaw/openclaw.json.bak-$(date +%F-%H%M%S)
```

### 5.2 Enable `allowInsecureAuth`

```bash
python3 - <<'PY'
import json, pathlib
p = pathlib.Path.home() / ".openclaw" / "openclaw.json"
cfg = json.loads(p.read_text())
gw = cfg.setdefault("gateway", {})
gw.setdefault("auth", {}).setdefault("mode", "token")
gw.setdefault("controlUi", {})["allowInsecureAuth"] = True
p.write_text(json.dumps(cfg, indent=2) + "\n")
print("Updated:", p)
PY
```

### 5.3 Restart gateway

```bash
docker compose restart openclaw-gateway
docker compose logs --tail=60 openclaw-gateway
```

---

## 6) If error changes to `device identity required`

This is expected progress. It means secure-context blocking is bypassed and gateway now expects token auth.

Get token:

```bash
awk -F= '/^OPENCLAW_GATEWAY_TOKEN=/{print $2}' .env
```

Open UI with token once:

- `http://<server-ip>:18789/?token=YOUR_TOKEN`

If query param does not stick in browser, try hash format:

- `http://<server-ip>:18789/#token=YOUR_TOKEN`

After successful connect, token is stored in browser local storage.

---

## 7) If error becomes `gateway token mismatch`

This means browser token and gateway token do not match (old cached token is common).

### 7.1 Force one fresh token in both config and `.env`

```bash
cd ~/openclaw
NEW_TOKEN="$(openssl rand -hex 32)"
echo "NEW TOKEN: $NEW_TOKEN"

python3 - <<PY
import json, pathlib
token = "$NEW_TOKEN"
p = pathlib.Path.home() / ".openclaw" / "openclaw.json"
cfg = json.loads(p.read_text())
gw = cfg.setdefault("gateway", {})
auth = gw.setdefault("auth", {})
auth["mode"] = "token"
auth["token"] = token
gw.setdefault("controlUi", {})["allowInsecureAuth"] = True
p.write_text(json.dumps(cfg, indent=2) + "\n")
print("Updated", p)
PY

if grep -q '^OPENCLAW_GATEWAY_TOKEN=' .env; then
  sed -i "s/^OPENCLAW_GATEWAY_TOKEN=.*/OPENCLAW_GATEWAY_TOKEN=$NEW_TOKEN/" .env
else
  echo "OPENCLAW_GATEWAY_TOKEN=$NEW_TOKEN" >> .env
fi

docker compose up -d --force-recreate openclaw-gateway
```

### 7.2 Clear browser site data for the server URL

On client PC (Chrome):

1. Open `chrome://settings/content/all`
2. Search your OpenClaw host/IP (example `172.16.0.222`)
3. Delete site data for that entry
4. Re-open using token URL:
   - `http://<server-ip>:18789/?token=NEW_TOKEN`

---

## 8) Daily operations

### Start/stop/restart

```bash
docker compose up -d openclaw-gateway
docker compose stop openclaw-gateway
docker compose restart openclaw-gateway
```

### View logs

```bash
docker compose logs -f openclaw-gateway
```

### Update OpenClaw

```bash
git pull
docker compose build --pull
docker compose up -d openclaw-gateway
```

### Backup important state

```bash
tar -czf ~/openclaw-backup-$(date +%F).tar.gz ~/.openclaw
```

---

## 9) Multi-user network guidance (important)

For many users (e.g., 20 users), avoid sharing one HTTP token long-term.

### Better production pattern

- Use HTTPS reverse proxy (nginx/caddy/traefik)
- Use centralized identity (OIDC/SSO) at proxy
- Use OpenClaw `gateway.auth.mode = "trusted-proxy"`
- Restrict gateway port so only proxy can access it

This removes per-user manual token sharing and is much safer for team environments.

---

## 10) Troubleshooting quick map

- **`control ui requires HTTPS or localhost`**
  - Cause: non-secure browser context (`http://<LAN-IP>`)
  - Fix: enable `allowInsecureAuth` (quick) or use HTTPS (best)

- **`device identity required`**
  - Cause: HTTP mode requires explicit token when device identity is unavailable
  - Fix: connect with `?token=...` once

- **`gateway token mismatch`**
  - Cause: stale/wrong token in browser cache or mismatch between config and `.env`
  - Fix: rotate token in both places, recreate container, clear browser site data

---

## 11) Optional channel setup later

You can safely add channels after base setup.

```bash
# WhatsApp
docker compose run --rm openclaw-cli channels login

# Telegram
docker compose run --rm openclaw-cli channels add --channel telegram --token "<telegram_bot_token>"

# Discord
docker compose run --rm openclaw-cli channels add --channel discord --token "<discord_bot_token>"
```

