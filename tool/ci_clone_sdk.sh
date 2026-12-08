#!/bin/sh
set -eu

# Use the same endpoint as the Runner checkout, including its clone_url override.
origin=$(git -C "$CI_PROJECT_DIR" remote get-url origin)
case "$origin" in
  http://*/"$CI_PROJECT_PATH".git|https://*/"$CI_PROJECT_PATH".git) ;;
  *)
    echo 'Cannot derive the SDK clone URL from the Runner checkout.' >&2
    exit 1
    ;;
esac
base=${origin%/"$CI_PROJECT_PATH".git}
scheme=${base%%://*}
location=${base#*://}
authority=${location%%/*}
# Keep the URL stored in the SDK checkout free of credentials.
sdk_url="$scheme://${authority##*@}${location#"$authority"}/${CI_PROJECT_PATH%/*}/rasq-sdk-sample.git"
sdk_dir="$CI_PROJECT_DIR/../rasq-sdk-sample"
source_branch=${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME:-$CI_COMMIT_REF_NAME}
fallback_branch=$SDK_SAMPLE_BRANCH

sdk_git() {
  GIT_TERMINAL_PROMPT=0 git -c http.followRedirects=false \
    -c credential.helper= \
    -c 'credential.helper=!f() { if [ "$1" = get ]; then printf "username=gitlab-ci-token\npassword=%s\n" "$CI_JOB_TOKEN"; fi; }; f' \
    "$@"
}

# A missing branch can fall back. Connection and authentication errors stop here.
refs=$(sdk_git ls-remote --heads "$sdk_url" "refs/heads/$source_branch" "refs/heads/$fallback_branch")
branch=$(printf '%s\n' "$refs" | awk -v source="refs/heads/$source_branch" -v fallback="refs/heads/$fallback_branch" '
  $2 == source { found = source }
  $2 == fallback { default_branch = fallback }
  END { print found ? found : default_branch }
')
rm -rf "$sdk_dir"
if [ -n "$branch" ]; then
  echo "rasq-sdk-sample: branch ${branch#refs/heads/}"
  sdk_git clone --depth 1 --branch "${branch#refs/heads/}" "$sdk_url" "$sdk_dir"
else
  sdk_git clone --depth 1 "$sdk_url" "$sdk_dir"
fi
