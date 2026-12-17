#!/usr/bin/env bash
# Copy of lt-workflow-library v0.5.1 .github/actions/next-version/next-version.sh (PHA-397).
# Kept here because this public repo cannot use the private library.
# Work out the next vX.Y.Z from conventional commits since the latest vX.Y.Z tag.
# Run inside a git repo with full history and `cz` (commitizen) on PATH.
#
# Prints two lines, ready to append to $GITHUB_OUTPUT:
#   version=vX.Y.Z   the version to release, or the current one when released=false
#   released=true|false
# Only plain vX.Y.Z tags count; v1, vnext and module tags are ignored.
set -euo pipefail

command -v cz >/dev/null 2>&1 || {
  echo "::error::cz (commitizen) is not on PATH; install commitizen first" >&2
  echo "cz (commitizen) is not on PATH" >&2
  exit 1
}

semver_tags() { git tag --list 'v*' --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' || true; }

latest="$(semver_tags | head -n1)"
if [ -z "$latest" ]; then
  echo "version=v0.1.0"
  echo "released=true"
  exit 0
fi

# commitizen picks its config parser from the file extension, so it must end in .toml.
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
config="$tmpdir/cz.toml"
cat >"$config" <<'TOML'
[tool.commitizen]
name = "cz_conventional_commits"
version_provider = "scm"
tag_format = "v$version"
TOML

set +e
next="$(cz --config "$config" bump --get-next --yes 2>/dev/null)"
code=$?
set -e

# 21 = NO_COMMITS_TO_BUMP (only docs, chore and the like since the tag).
# 3 = NO_COMMITS_FOUND (HEAD is the tagged commit: a re-run).
if [ "$code" -eq 21 ] || [ "$code" -eq 3 ]; then
  echo "version=$latest"
  echo "released=false"
  exit 0
fi
if [ "$code" -ne 0 ]; then
  echo "cz bump --get-next failed with exit code $code" >&2
  exit "$code"
fi

version="v$next"
if ! printf '%s' "$version" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
  echo "cz printed an unexpected version: '$next'" >&2
  exit 1
fi
if git rev-parse -q --verify "refs/tags/$version" >/dev/null; then
  echo "version=$version"
  echo "released=false"
  exit 0
fi
echo "version=$version"
echo "released=true"
