#!/usr/bin/env bash
# Switch the direct Android feed only after both required assets are public.
set -euo pipefail

tag=$1
[[ "$tag" =~ ^v0\.1\.([1-9][0-9]{0,8})$ ]]
version=${BASH_REMATCH[1]}

gh release view "$tag" --json isDraft,isPrerelease,assets | jq -e '
  (.isDraft == false and .isPrerelease == false) and
  (.assets | any(.name == "android-update.json" and .size > 0)) and
  (.assets | any(.name == "rhythmo-android-direct.apk" and .size > 0))
' >/dev/null

latest="$(gh release list --limit 100 --json tagName,isLatest --jq 'map(select(.isLatest))[0].tagName // ""')"
if [[ -n "$latest" ]]; then
  [[ "$latest" =~ ^v0\.1\.([1-9][0-9]{0,8})$ ]]
  if (( BASH_REMATCH[1] > version )); then
    echo "$latest is newer than $tag. Keeping the current update feed."
    exit 0
  fi
fi

gh release edit "$tag" --latest
