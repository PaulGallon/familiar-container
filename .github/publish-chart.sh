#!/usr/bin/env bash
set -euo pipefail
registry="oci://ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/charts"
version=$(awk '/^version:/ {print $2}' charts/familiar/Chart.yaml)
tag="chart-$version"
archive="familiar-$version.tgz"
work=$(mktemp -d)
mkdir "$work/pulled" "$work/expected"
cp -R charts/familiar "$work/"
cp LICENSE "$work/familiar/"
helm package "$work/familiar" --destination "$work"
echo "$GH_TOKEN" | helm registry login ghcr.io -u "$GITHUB_ACTOR" --password-stdin

pull_chart() {
  helm pull "$registry/familiar" --version "$version" --destination "$work/pulled"
}

# Never replace a published version, including on a partial retry.
if ! pull_chart 2>"$work/pull.log"; then
  cat "$work/pull.log" >&2
  grep -Eiq 'not found|404|manifest unknown|name unknown' "$work/pull.log" || exit 1
  helm push "$work/$archive" "$registry"
  pull_chart
fi
tar -xzf "$work/pulled/$archive" -C "$work/pulled"
tar -xzf "$work/$archive" -C "$work/expected"
diff -ru "$work/expected/familiar" "$work/pulled/familiar" || {
  echo "::error::Chart $version already exists with different contents. Bump Chart.yaml version."
  exit 1
}
helm template familiar "$work/pulled/$archive" >/dev/null

if ! gh release view "$tag" >/dev/null 2>&1; then
  gh release create "$tag" "$work/pulled/$archive" --target "$GITHUB_SHA" \
    --title "Familiar Helm chart $version" --latest=false \
    --notes "Install with helm upgrade --install familiar $registry/familiar --version $version"
fi
gh release download "$tag" --pattern "$archive" --dir "$work/public"
cmp "$work/pulled/$archive" "$work/public/$archive"
