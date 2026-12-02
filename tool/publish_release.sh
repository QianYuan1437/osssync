#!/usr/bin/env bash
set -euo pipefail
tag="v$VERSION"
base="OSS-Sync-$tag"
files=(
  "$base-Windows-x64-Setup.exe" "$base-Windows-x64.msix"
  "$base-Android.apk" "osssync_${VERSION}_amd64.deb"
  "$base-Windows-x64-Portable.zip" "OSS-Sync-Windows-Signing.cer"
)
cd dist
for file in "${files[@]}"; do test -s "$file"; done
# A failed upload may leave a draft. Only replace assets in our own draft.
if json=$(gh release view "$tag" --json isDraft,targetCommitish,assets 2>/dev/null); then
  if [[ $(jq -r .isDraft <<< "$json") == false ]]; then
    [[ $(git rev-parse "$tag^{commit}") == "$GITHUB_SHA" ]]
    for file in "${files[@]}"; do
      jq -e --arg name "$file" '.assets | any(.name == $name and .state == "uploaded")' <<< "$json" >/dev/null
    done
    exit 0
  fi
  [[ $(jq -r .targetCommitish <<< "$json") == "$GITHUB_SHA" ]]
else
  gh release create "$tag" --draft --target "$GITHUB_SHA" --title "OSS Sync $tag" --notes-file ../tool/release_notes.md
fi
gh release upload "$tag" "${files[@]}" --clobber
assets=$(gh release view "$tag" --json assets)
for file in "${files[@]}"; do
  digest="sha256:$(sha256sum "$file" | cut -d' ' -f1)"
  jq -e --arg name "$file" --arg digest "$digest" '.assets | any(.name == $name and .digest == $digest)' <<< "$assets" >/dev/null
done
gh release edit "$tag" --draft=false --latest
