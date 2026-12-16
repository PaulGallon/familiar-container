#!/usr/bin/env bash
set -euo pipefail
image="ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/familiar"
upstream=AidanZealley/familiar
latest=$(gh api "repos/$upstream/releases/latest" --jq .id)
# Include every release since this packaging repository was created.
since=$(gh api "repos/$GITHUB_REPOSITORY" --jq .created_at)
gh api --paginate "repos/$upstream/releases?per_page=100" |
  jq -r --arg since "$since" --argjson latest "$latest" '
    .[] | select(.draft == false and (.published_at >= $since or .id == $latest))
    | (.assets | map(select(.name == "familiar.tgz")) | first) as $asset
    | [.id, .tag_name, ($asset.browser_download_url // "-"),
      ($asset.digest // "-")] | @tsv' > "$RUNNER_TEMP/releases"
test -s "$RUNNER_TEMP/releases"

smoke_test() (
  platform=$1
  docker run --rm --platform "$platform" "$image:test" docker --version
  cid=$(docker run -d --platform "$platform" -p 127.0.0.1::4317 "$image:test")
  trap 'docker logs "$cid"; docker rm -f "$cid"' EXIT
  curl -fsS --retry 45 --retry-delay 1 --retry-all-errors \
    "http://$(docker port "$cid" 4317)" -o /dev/null
)

publish() (
  set -e
  [[ $tag =~ ^v[0-9][a-zA-Z0-9_.-]{0,126}$ ]] || exit 1
  marker="release-$id-multiarch"
  if [[ $id == "$latest" ]]; then
    marker="stable-$id-$GITHUB_SHA"
  fi
  if [[ $id != "$latest" || $GITHUB_EVENT_NAME == schedule ]]; then
    if docker manifest inspect "$image:$marker" >/dev/null 2>"$RUNNER_TEMP/inspect"; then
      exit 0
    fi
    grep -Eiq 'no such manifest|manifest unknown|not found|name unknown' "$RUNNER_TEMP/inspect" ||
      { cat "$RUNNER_TEMP/inspect"; exit 1; }
  fi
  [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || exit 1
  curl -fsSL --retry 3 "$url" -o familiar.tgz
  echo "${digest#sha256:}  familiar.tgz" | sha256sum -c -
  platforms=(linux/amd64 linux/arm64)
  labels=(
    --label "org.opencontainers.image.source=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY"
    --label "org.opencontainers.image.version=$tag"
    --label "org.opencontainers.image.revision=$GITHUB_SHA"
  )
  for platform in "${platforms[@]}"; do
    docker buildx build --platform "$platform" "${labels[@]}" --load -t "$image:test" .
    smoke_test "$platform"
  done

  # Reuse the builder's cached layers to publish one index for both platforms.
  tags=(-t "$image:$tag")
  if [[ $id == "$latest" ]]; then
    tags+=(-t "$image:latest")
  fi
  docker buildx build --platform "$(IFS=,; echo "${platforms[*]}")" \
    "${labels[@]}" "${tags[@]}" --push .
  docker buildx imagetools inspect "$image:$tag" --raw |
    jq -e '[.manifests[].platform | select(.os == "linux") | .architecture]
      | contains(["amd64", "arm64"])'
  # Write the completion marker last so interrupted publishes retry.
  docker buildx imagetools create -t "$image:$marker" "$image:$tag"
)

failed=0
while IFS=$'\t' read -r id tag url digest; do
  echo "Checking $tag"
  set +e
  publish </dev/null
  result=$?
  set -e
  if (( result )); then
    echo "::error::Publication failed for release $id"
    failed=1
  fi
done < "$RUNNER_TEMP/releases"
exit "$failed"
