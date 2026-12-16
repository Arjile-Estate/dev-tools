#!/usr/bin/env bash
set -euo pipefail

tag="$GITHUB_REF_NAME"
repo="$GITHUB_REPOSITORY"
source_commit="$(git rev-parse --verify "${GITHUB_SHA}^{commit}")"

check_tag() {
  local refs remote_commit
  refs="$(git ls-remote --exit-code origin "refs/tags/$tag" "refs/tags/$tag^{}")" || return
  # For an annotated tag, prefer the dereferenced line over the tag object.
  remote_commit="$(awk '
    $2 ~ /\^\{\}$/ { peeled = $1; next }
    { direct = $1 }
    END { print (peeled ? peeled : direct) }
  ' <<< "$refs")"
  if [[ "$remote_commit" != "$source_commit" ]]; then
    echo "Tag $tag no longer points to the release commit $source_commit." >&2
    return 1
  fi
}

release_state() {
  # Listing also finds an existing draft and preserves API failures.
  gh api --paginate --slurp "repos/$repo/releases?per_page=100" |
    jq -r --arg tag "$tag" '
      [.[][] | select(.tag_name == $tag)]
      | if length == 0 then "absent"
        elif length > 1 then error("multiple releases for tag")
        elif .[0].draft then "draft"
        else "published"
        end
    '
}

case "$1" in
  prepare)
    test "$(git rev-parse HEAD)" = "$source_commit"
    check_tag
    state="$(release_state)"
    if [[ "$state" == published ]]; then
      echo "Release $tag is already published." >&2
      exit 1
    fi
    ;;
  publish)
    state="$(release_state)"
    if [[ "$state" != draft ]]; then
      echo "Expected a draft release for $tag." >&2
      exit 1
    fi

    download_dir="$(mktemp -d)"
    trap 'rm -rf -- "$download_dir"' EXIT
    gh release download "$tag" --repo "$repo" --dir "$download_dir" \
      --pattern '*.tar.gz' --pattern '*.zip'
    LC_ALL=C sort dist/checksums.txt > "$download_dir/expected-checksums"
    (
      cd "$download_dir"
      find . -maxdepth 1 -type f \( -name '*.tar.gz' -o -name '*.zip' \) -printf '%f\0' |
        xargs -0 -r sha256sum -- | LC_ALL=C sort > actual-checksums
      diff -u expected-checksums actual-checksums
    )
    for archive in "$download_dir"/*.tar.gz "$download_dir"/*.zip; do
      if [[ -f "$archive" ]]; then
        gh attestation verify "$archive" --repo "$repo" \
          --signer-workflow "$repo/.github/workflows/release.yml" \
          --source-digest "$source_commit"
      fi
    done
    check_tag
    gh release edit "$tag" --repo "$repo" --draft=false --verify-tag
    ;;
  *)
    echo "Usage: $0 prepare|publish" >&2
    exit 2
    ;;
esac
