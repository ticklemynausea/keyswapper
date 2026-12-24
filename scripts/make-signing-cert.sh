#!/bin/bash
# Creates a self-signed code-signing certificate in the login keychain, once.
#
# Builds signed with the same certificate keep one identity, so macOS keeps the
# Input Monitoring permission across rebuilds and updates (ad-hoc builds lose it).
# To build on another Mac with the same identity, export "KeySwapper Local Signing"
# from Keychain Access (My Certificates, as .p12) and import it there.

set -euo pipefail

NAME="${1:-KeySwapper Local Signing}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

# Searches every keychain in the search list, so an imported certificate (as in CI) counts too.
if security find-certificate -c "$NAME" >/dev/null 2>&1; then
  echo "Certificate \"$NAME\" already exists."
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

# The system LibreSSL writes a .p12 that `security import` accepts (Homebrew OpenSSL 3 may not).
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$tmp/key.pem" -out "$tmp/cert.pem" -config "$tmp/cert.cnf" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$NAME" -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
  -out "$tmp/identity.p12" -passout pass:keyswapper

security import "$tmp/identity.p12" -k "$KEYCHAIN" -P keyswapper -T /usr/bin/codesign >/dev/null

echo "Created certificate \"$NAME\" in the login keychain."
