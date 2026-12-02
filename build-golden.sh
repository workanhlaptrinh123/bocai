#!/usr/bin/env bash
set -Eeuo pipefail
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${1:-20261202-giang-with-office}"
IMAGE="member-vps-golden:$VERSION"
docker build --pull=false -t "$IMAGE" "$BASE"
docker save "$IMAGE" | gzip -n > "$BASE/golden-image.tar.gz"
{
  sha256sum "$BASE/golden-image.tar.gz"
  for archive in "$BASE/v2-derived-root-template.tar.gz" "$BASE/v2-derived-home-template.tar.gz"; do
    [[ -f "$archive" ]] && sha256sum "$archive"
  done
} > "$BASE/SHA256SUMS"
{
  echo "release=member-vps-golden-$VERSION"
  echo "image=$IMAGE"
  echo "base_image=vps-user-env:latest"
  printf 'core_profile=basic-assistant-full\n'
  printf 'modules='
  find "$BASE/modules" -mindepth 1 -maxdepth 1 -type d -printf '%f,' | sed 's/,$//'
  printf '\n'
  echo "secrets=customer-injected-at-install-time"
  echo "customer_state=excluded"
} > "$BASE/MANIFEST.txt"
echo "Built $IMAGE and $BASE/golden-image.tar.gz"
