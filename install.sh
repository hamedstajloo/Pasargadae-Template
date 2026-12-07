#!/usr/bin/env bash
# PasarGuard subscription template installer
# Usage: bash <(curl -fsSL https://raw.githubusercontent.com/hamedstajloo/Pasargadae-Template/main/install.sh)
set -Eeuo pipefail

# ====== change these two to your GitHub account / repository ======
GH_USER="hamedstajloo"
GH_REPO="Pasargadae-Template"
GH_BRANCH="main"
# ==================================================================

URL="https://raw.githubusercontent.com/${GH_USER}/${GH_REPO}/${GH_BRANCH}/index.html"
DEST_DIR="/var/lib/pasarguard/templates/subscription"
DEST_FILE="${DEST_DIR}/index.html"
ENV_FILE="/opt/pasarguard/.env"

green(){ echo -e "\e[32m$*\e[0m"; }
red(){ echo -e "\e[31m$*\e[0m"; }

[[ $EUID -eq 0 ]] || { red "Run as root (sudo)."; exit 1; }
[[ -f "$ENV_FILE" ]] || { red "PasarGuard not found ($ENV_FILE missing)."; exit 1; }

echo ">> Creating folders ..."
mkdir -p "$DEST_DIR"

echo ">> Downloading template from GitHub ..."
TMP="$(mktemp)"
if command -v curl >/dev/null 2>&1; then
  curl -fsSL "$URL" -o "$TMP" || { red "Download failed: $URL"; rm -f "$TMP"; exit 1; }
else
  wget -qO "$TMP" "$URL" || { red "Download failed: $URL"; rm -f "$TMP"; exit 1; }
fi
grep -q "sanaeiTemplateData" "$TMP" || { red "Downloaded file is not the template (check repo name / file name)."; rm -f "$TMP"; exit 1; }

if [[ -f "$DEST_FILE" ]]; then
  cp "$DEST_FILE" "${DEST_FILE}.bak"
  echo "   old template saved as ${DEST_FILE}.bak"
fi
mv "$TMP" "$DEST_FILE"
chmod 644 "$DEST_FILE"

echo ">> Updating $ENV_FILE ..."
set_env(){
  local key="$1" val="$2"
  if grep -qE "^[#[:space:]]*${key}[[:space:]]*=" "$ENV_FILE"; then
    sed -i -E "s|^[#[:space:]]*${key}[[:space:]]*=.*|${key}=\"${val}\"|" "$ENV_FILE"
  else
    echo "${key}=\"${val}\"" >> "$ENV_FILE"
  fi
}
set_env CUSTOM_TEMPLATES_DIRECTORY "/var/lib/pasarguard/templates/"
set_env SUBSCRIPTION_PAGE_TEMPLATE "subscription/index.html"

echo ">> Restarting PasarGuard ..."
if command -v pasarguard >/dev/null 2>&1; then
  pasarguard restart -n >/dev/null 2>&1 || pasarguard restart
elif [[ -f /opt/pasarguard/docker-compose.yml ]]; then
  docker compose -f /opt/pasarguard/docker-compose.yml restart
else
  red "Restart PasarGuard manually."
fi

green "✅ Template installed. Open a user's subscription link in a browser to see it."
