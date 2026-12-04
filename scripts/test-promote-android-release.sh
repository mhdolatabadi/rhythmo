#!/usr/bin/env bash
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$(dirname "$0")/.."
export PATH="$tmp:$PATH" EDIT_LOG="$tmp/edit"
export LATEST=v0.1.143 MISSING_ASSET=false

cat > "$tmp/gh" <<'STUB'
#!/usr/bin/env bash
set -eu
case "$2" in
  view)
    jq -n --argjson missing "$MISSING_ASSET" '
      {isDraft: false, isPrerelease: false, assets: [
        {name:"android-update.json", size:100},
        {name:"rhythmo-android-direct.apk", size:(if $missing then 0 else 200 end)}
      ]}'
    ;;
  list) printf '%s\n' "$LATEST" ;;
  edit) printf '%s %s\n' "$3" "$4" >> "$EDIT_LOG" ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$tmp/gh"

promote() { bash scripts/promote-android-release.sh "$1"; }
promote v0.1.144
[[ "$(cat "$EDIT_LOG")" == 'v0.1.144 --latest' ]]
LATEST=v0.1.144 promote v0.1.143
[[ "$(wc -l < "$EDIT_LOG")" == 1 ]]
if MISSING_ASSET=true promote v0.1.145; then
  echo 'Missing direct APK was accepted.' >&2
  exit 1
fi
[[ "$(wc -l < "$EDIT_LOG")" == 1 ]]
echo 'Direct Android release promotion checks passed'
