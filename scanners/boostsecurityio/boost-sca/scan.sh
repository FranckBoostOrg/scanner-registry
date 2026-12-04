#!/bin/sh
# boostsecurityio/boost-sca scan step: runs the boost-sca image on the scan
# directory and prints the post-processed CycloneDX SBOM (stdout); the engines'
# logs go to stderr. trivy-report.json is left in the scan directory, with its
# targets mapped to the original files, for the reachability enrichment.
#
# Caches. The scanner CLI mounts nothing that outlives a scan: each ref is a
# git worktree in a TemporaryDirectory("boost-cli") removed when the CLI
# exits. So this step mounts a host directory itself, outside that temp
# directory, as the image's single cache root (/cache):
#   /cache/m2/repository   Maven local repository (mvn and trivy)
#   /cache/gradle          GRADLE_USER_HOME
#   /cache/pip             pip HTTP/wheel cache
#   /cache/trivy           trivy vulnerability and Java DBs
# The head and base scans of a diff scan run one after the other in the same
# CLI invocation and share it; so do successive CI jobs on a persistent
# runner. On ephemeral runners, restore/save BOOST_SCA_CACHE_HOST_DIR with the
# CI's cache (e.g. actions/cache keyed on the lockfiles).
set -eu

IMAGE="${BOOST_SCA_IMAGE:?}"
CACHE="${BOOST_SCA_CACHE_HOST_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/boost-sca}"
mkdir -p "$CACHE"

# --user: the host uid, so the source mount and the cache stay owned by the
# runner (the CLI runs its own containers the same way).
exec docker run --rm \
  --user "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e BOOST_SCA_CACHE_DIR=/cache \
  -v "$PWD:/scan" \
  -v "$CACHE:/cache" \
  -e BOOST_SCA_CONFIG \
  -e BOOST_SCA_ENGINE \
  -e BOOST_SCA_ENGINES \
  -e BOOST_SCA_IGNORE_UNFIXED \
  -e BOOST_SCA_ECOSYSTEMS \
  -e BOOST_SCA_EXCLUDE_PATHS \
  -e BOOST_SCA_TIMEOUT \
  -e BOOST_SCA_MISSING_LOCKFILE \
  -e BOOST_SCA_MAVEN_SETTINGS \
  -e BOOST_SCA_PIP_ALLOW_SOURCE_BUILDS \
  -e BOOST_SCA_GRADLE_USE_WRAPPER \
  -e TRIVY_ADDITIONAL_ARGS \
  -e PIP_INDEX_URL \
  -e PIP_EXTRA_INDEX_URL \
  "$IMAGE" scan --format cyclonedx /scan
