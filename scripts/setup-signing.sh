#!/usr/bin/env bash
# One-time setup: creates a free, self-signed code-signing certificate on this
# Mac so that every rebuild of Dictado.app has the same signing identity.
#
# Why: with ad-hoc signing macOS identifies the app by the hash of its binary,
# so each rebuild looks like a different app and the Accessibility permission
# stops working. With a stable certificate macOS identifies it by
# "bundle id + certificate", which survives rebuilds. See ADR 0006.
#
# Everything stays local: the certificate lives in its own keychain
# (~/Library/Keychains/dictado-dev.keychain-db) and that keychain's random
# password is stored in your login keychain, never in the repo.
#
# Undo: scripts/setup-signing.sh --remove
set -euo pipefail

NAME="Dictado Local Signing"
KEYCHAIN="$HOME/Library/Keychains/dictado-dev.keychain-db"
PASS_SERVICE="dictado-dev-keychain"
OPENSSL=/usr/bin/openssl   # macOS LibreSSL: its .p12 format is what `security import` expects

search_list() { security list-keychains -d user | tr -d '"' | sed 's/^ *//'; }

if [[ "${1:-}" == "--remove" ]]; then
  security delete-keychain "$KEYCHAIN" 2>/dev/null || true
  security delete-generic-password -s "$PASS_SERVICE" >/dev/null 2>&1 || true
  echo "Removed $NAME."
  exit 0
fi

if [[ -f "$KEYCHAIN" ]] && security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
  echo "$NAME already exists."
  exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
chmod 700 "$WORK"

PASS="$($OPENSSL rand -hex 24)"

cat > "$WORK/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

$OPENSSL req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$WORK/key.pem" -out "$WORK/cert.pem" -config "$WORK/cert.cnf" 2>/dev/null
$OPENSSL pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
  -name "$NAME" -out "$WORK/cert.p12" -passout pass:"$PASS"

security create-keychain -p "$PASS" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"            # no auto-lock timeout
security unlock-keychain -p "$PASS" "$KEYCHAIN"
security import "$WORK/cert.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$PASS" "$KEYCHAIN" >/dev/null

# Keep the password in the login keychain so build-app.sh can unlock it later.
security add-generic-password -U -a "$USER" -s "$PASS_SERVICE" -w "$PASS"

# Add the keychain to the search list (keeping the existing ones).
existing=()
while IFS= read -r k; do [[ -n "$k" ]] && existing+=("$k"); done < <(search_list)
security list-keychains -d user -s "${existing[@]}" "$KEYCHAIN"

echo "Created $NAME in $KEYCHAIN"
