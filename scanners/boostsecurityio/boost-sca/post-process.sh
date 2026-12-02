#!/bin/sh
# boostsecurityio/boost-sca post-processor. stdin: the scan step's envelope.
# stdout: one SARIF log for boostsecurityio/boost-sca.
#
# Each engine's output goes through the converter that processes that engine
# for the existing modules, unchanged:
#   trivy        -> boost-scanner-trivy  (boostsec-scanner-trivy), as trivy-fs
#   osv-scanner  -> boost-converter-sca --scanner osv, as osv-scanner
# then boost-sca merges the two logs and adds the scan's completeness
# (boost:note:scan_status, "partial - incomplete" notifications).
# Only stdin/stdout cross the containers, so a remote docker host works too.
set -eu

IMAGE="${BOOST_SCA_IMAGE:?}"
TRIVY_CONVERTER="${BOOST_SCA_TRIVY_CONVERTER:?}"
OSV_CONVERTER="${BOOST_SCA_OSV_CONVERTER:?}"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat >"$work/envelope.json"
: >"$work/trivy.sarif"
: >"$work/osv.sarif"

docker run --rm -i "$IMAGE" postprocess extract trivy <"$work/envelope.json" >"$work/trivy.in"
if [ -s "$work/trivy.in" ]; then
  docker run --rm -i -e PYTHONIOENCODING=utf-8 \
    "$TRIVY_CONVERTER" process <"$work/trivy.in" >"$work/trivy.sarif"
fi

docker run --rm -i "$IMAGE" postprocess extract osv <"$work/envelope.json" >"$work/osv.json"
if [ -s "$work/osv.json" ]; then
  # boost-sca writes osv paths under /scan; locations become relative to it.
  docker run --rm -i -e BOOST_SCAN_CMD_EXEC_PATH=/scan -e PYTHONIOENCODING=utf-8 \
    "$OSV_CONVERTER" process --scanner osv <"$work/osv.json" >"$work/osv.sarif"
fi

cat "$work/envelope.json" "$work/trivy.sarif" "$work/osv.sarif" \
  | docker run --rm -i "$IMAGE" postprocess merge
