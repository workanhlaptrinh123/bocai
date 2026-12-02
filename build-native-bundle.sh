#!/usr/bin/env bash
set -Eeuo pipefail
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
python3 "$BASE/native/build_skills.py" \
  --source /root/.agents/skills \
  --source /root/.codex/skills \
  --destination "$BASE/native/skills"
cp -a "$BASE/modules/image-generation/skills/." "$BASE/native/skills/"
for skill in core-openclaw-zalo openclaw-zalo-qr-login openclaw-telegram-zalo-qr-delivery openclaw-zalo-text-delivery-guard openclaw-zalo-reply-mention; do
  mkdir -p "$BASE/native/skills/$skill"
  cp -a "$BASE/modules/zalo-personal/skills/$skill/." "$BASE/native/skills/$skill/"
done
# Telegram full-access workflow is shipped with the module and the native bundle.
mkdir -p "$BASE/native/skills/cap-full-quyen-telegram-openclaw"
cp -a "$BASE/modules/telegram-basic/skills/cap-full-quyen-telegram-openclaw/." "$BASE/native/skills/cap-full-quyen-telegram-openclaw/"
for skill in \
  openclaw-video-factory-repair \
  video-factory-auto-production \
  video-factory-render-checklist \
  video-factory-3s-visual-check \
  tao-video-hyperframes \
  avata-docx-extraction \
  messenger-ancl-fanpage \
  messenger-anvi-fanpage \
  messenger-oplw-fanpage; do
  find "$BASE/native/skills/$skill" -depth -delete 2>/dev/null || true
done
count=$(find "$BASE/native/skills" -mindepth 2 -name SKILL.md | wc -l)
if [[ "$count" -lt 100 ]]; then echo "Unexpected skill count: $count" >&2; exit 1; fi
find "$BASE/native/skills" -type f \( -name '*.env' -o -name '*credential*' -o -name '*cookie*' -o -name 'auth.json' \) -print -quit | grep -q . && { echo 'Possible sensitive file in bundle' >&2; exit 1; } || true
printf 'native_skills=%s\n' "$count" > "$BASE/native/MANIFEST.txt"
echo "Native bundle ready: $count skills"
rm -f "$BASE/native-full-bundle.tar.gz" "$BASE/native-full-bundle.sha256"
(cd "$BASE" && tar --exclude='*.bak-*' -czf native-full-bundle.tar.gz install-native-windows.ps1 install-native-unix.sh bootstrap-native.ps1 bootstrap-native.sh configure.py modules profiles native zalo README.md)
(cd "$BASE" && sha256sum native-full-bundle.tar.gz > native-full-bundle.sha256)
echo "Native bundle archive=$BASE/native-full-bundle.tar.gz"
