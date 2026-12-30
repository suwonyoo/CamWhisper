#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for doc in README.md LICENSE PRIVACY.md SECURITY.md THIRD_PARTY_NOTICES.md CONTRIBUTING.md CHANGELOG.md; do
  test -s "$doc"
done
if git ls-files | grep -Ei '(^|/)(\.env($|\.)|PrivateInputs/|build/)|\.(p8|p12|key|pem|dmg|gguf|safetensors|mobileprovision)$'; then
  echo 'Review unexpected tracked files.' >&2
  exit 1
fi
command -v gitleaks >/dev/null || { echo 'Install gitleaks to check the release history.' >&2; exit 1; }
gitleaks git --log-opts="--all --full-history -m" --redact --no-banner .
gitleaks dir --redact --no-banner --max-target-megabytes 2 Textream/Textream
git diff --check HEAD
make release-check
make check
make dmg
python3 -B scripts/release.py local
echo "Local checks complete. See docs/release.md for the manual release gates."
