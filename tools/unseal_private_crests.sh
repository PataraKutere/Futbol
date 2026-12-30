#!/usr/bin/env bash
# Decrypt only on the authorized existing test-signing runner. No signing
# private key is uploaded or printed; temporary conversion stays on runner.
set -euo pipefail
umask 077
key="${1:?existing signing keystore required}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
keytool -exportcert -rfc -keystore "$key" -storepass android -alias androiddebugkey -file "$tmp/signer.crt" >/dev/null 2>&1
actual="$(openssl x509 -in "$tmp/signer.crt" -outform DER | sha256sum | cut -d' ' -f1)"
expected="$(python3 -c 'import json; print(json.load(open("tools/edo_private_crest_pack_manifest.json"))["signer_sha256"])')"
test "$actual" = "$expected" || { echo 'Refusing private pack extraction with changed signing identity' >&2; exit 1; }
keytool -importkeystore -srckeystore "$key" -srcstorepass android -srcalias androiddebugkey -srckeypass android -destkeystore "$tmp/signer.p12" -deststoretype PKCS12 -deststorepass android -destkeypass android -noprompt >/dev/null 2>&1
openssl pkcs12 -in "$tmp/signer.p12" -passin pass:android -nocerts -nodes -out "$tmp/signer.pem" >/dev/null 2>&1
mkdir -p assets/edo_private
openssl cms -decrypt -binary -inform DER -in tools/edo_private_crest_pack.cms -recip "$tmp/signer.crt" -inkey "$tmp/signer.pem" -out "$tmp/crests.json"
mv "$tmp/crests.json" assets/edo_private/crests.json
python3 tools/verify_private_crests.py
