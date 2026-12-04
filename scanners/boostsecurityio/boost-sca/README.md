# boostsecurityio/boost-sca

SCA scanner built on [boost-sca](https://github.com/FranckBoostOrg/universal_sca).
That README describes the pre-scan analyzer, the lockfile generation and the engine selection.

## How the module runs

| Step | What runs |
|---|---|
| setup | copies `scan.sh` to `$SETUP_PATH/boost-sca` |
| scan (`run:`, `format: cyclonedx`) | `scan.sh`: `docker run` of the boost-sca image on the scan directory, with a persistent host cache mounted at `/cache`. It prints one CycloneDX SBOM (trivy and osv-scanner merged), post-processed inside the image by a Go port of `boost-scanner-trivy-sbom process` |
| enrichment | unchanged: `boost-scanner-trivy-sbom reachability`, which reads `trivy-report.json` (left in the scan root, targets mapped to the original files) |

The CLI uploads the SBOM to sbom-inventory as before: CVE, `oss-license`, end-of-life, low-maturity and typosquat findings (`rules.yaml` imports `sbom-sca` and `oss-license`).
The SBOM's metadata carries, besides today's notes:
- `boost:note:scan_status` (`complete` or `partial - incomplete`), `boost:note:engines`, `boost:note:prepare_*` and `boost:note:scan_incomplete_files`;
- `boost:note:ecosystem_<eco>_fetch_throttled_packages` when Maven Central throttled trivy.

## Configuration

Users configure the scan with `.boost/sca.yaml` in the repository, or with `BOOST_SCA_*` variables (scanner configuration).
Those variables are passed to the container:

| Variable | Purpose |
|---|---|
| `BOOST_SCA_MISSING_LOCKFILE` | `generate` (default) or `scan-as-is`, for all toolchains or per toolchain (`pip=scan-as-is,maven=generate`) |
| `BOOST_SCA_ENGINE` / `BOOST_SCA_ENGINES` | force `trivy` or `osv-scanner`, for all files or per ecosystem |
| `BOOST_SCA_IGNORE_UNFIXED`, `BOOST_SCA_ECOSYSTEMS`, `BOOST_SCA_EXCLUDE_PATHS`, `BOOST_SCA_TIMEOUT` | scan scope |
| `BOOST_SCA_MAVEN_SETTINGS`, `PIP_INDEX_URL`, `PIP_EXTRA_INDEX_URL` | private registries |
| `TRIVY_ADDITIONAL_ARGS` | deprecated: only `--ignore-unfixed` is honoured |

## Caches

The CLI mounts nothing that outlives a scan: the worktree and `SETUP_PATH` sit in a temporary directory removed when the CLI exits.
`scan.sh` therefore mounts `${BOOST_SCA_CACHE_HOST_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/boost-sca}` at `/cache`. It holds:
- the Maven repository and the Gradle home;
- the pip, npm, cargo, composer, bundler, uv and conan caches;
- the trivy DB.

A diff scan's head and base share it, and so do later jobs on a persistent runner. On ephemeral runners, keep it with the CI cache.

## Differences from the previous boost-sca

- **Same contract:** same id, `format: cyclonedx`, same rules and reachability enrichment.
- **Coverage:** manifests without lockfiles are resolved (pip, Maven, Gradle, npm, cargo, composer, bundler, uv, conan, conda), and osv-scanner covers what trivy does not.
- **Completeness:** `boost:note:scan_status` says when a file could not be fully scanned, and why.
- **Requirements:** the runner needs a local docker, because `scan.sh` bind-mounts the source and the cache.
