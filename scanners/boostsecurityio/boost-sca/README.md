# boostsecurityio/boost-sca

SCA scanner built on [boost-sca](https://github.com/FranckBoostOrg/universal_sca).
That README describes the pre-scan analyzer, the lockfile generation and the engine selection.

## How the module runs

| Step | What runs |
|---|---|
| setup | copies `scan.sh` and `post-process.sh` to `$SETUP_PATH/boost-sca` |
| scan (`run:`) | `scan.sh`: `docker run` of the boost-sca image on the scan directory, with a persistent host cache mounted at `/cache`. It prints an envelope of trivy's and osv-scanner's native outputs |
| post-processor (`run:`) | `post-process.sh`: trivy output → `boost-scanner-trivy process` (as `trivy-fs`), osv-scanner output → `boost-converter-sca process --scanner osv` (as `osv-scanner`), then `boost-sca postprocess merge` → one SARIF log |

The SARIF log carries:
- `boost:note:scan_status` (`complete` or `partial - incomplete`), `boost:note:engines`, `boost:note:prepare_*` and `boost:note:scan_incomplete_files`;
- one `partial - incomplete` notification per incomplete file, in an invocation with `executionSuccessful: true`.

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

- **Format:** SARIF CVE findings (`rules.yaml` imports `boostsecurityio/sca-cve`, as `trivy-fs` and `osv-scanner` do), instead of a CycloneDX SBOM.
- **What is lost:** the sbom-inventory findings: `oss-license`, end-of-life, low-maturity and typosquat.
- **Reachability:** the ThreatRank enrichment step is gone, because it rewrote CycloneDX.
- **Requirements:** the runner needs a local docker, because `scan.sh` bind-mounts the source and the cache.
