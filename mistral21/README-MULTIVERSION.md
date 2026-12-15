# Mistral 21

This directory is a **self-contained build root** for Mistral 21, kept side by side
with the current major in the repository root.

The layout follows `Netcracker/qubership-redis`, which ships Redis 7 and Redis 8
from one branch: one chart, one Operator, one component per major version.

## Layout

| Path | Version | Role |
|------|---------|------|
| repository root | 22 (current) | current product; all new work lands here |
| `mistral21/` | 21 | previous major; supported, security fixes only |
| `operator/` | both | one Operator and one chart serve both majors |
| `tests/` | both | robot test image and unit tests for the current major |

Directory suffixes name **the version being retired**, so `mistral21/` keeps its name
until 21 is dropped. The repository root is always the current major and is never
renamed.

## Build

The 21 image is built with the **repository root** as its build context, so that the
`gitmeta` stage can read `.git` and stamp a real commit id:

```bash
docker build -f mistral21/Dockerfile -t qubership-mistral-21:local .
```

Every `COPY` in the final stage is scoped to `mistral21/`, so the 21 image contains
21 code only; the rest of the repository is visible to the discarded `gitmeta`
stage and to nothing else.

The component is declared in `.github/docker-build-config.json` as
`qubership-mistral-21` with `changeset: ["mistral21/"]`. Image builds run from
`.github/workflows/build.yml`, which reads that configuration; there is no
per-component matrix in the workflow.

### Version reporting

Both images write `/opt/mistral/version.json`, served by the `/info` endpoint when
`api.enable_info_endpoint` is true:

```json
{"git": {"branch": "...", "id": "...", "time": "..."}, "mistral": {"version": "21.0.0"}}
```

The `git` block is shared with the 22 image (same branch, same commit); the
`mistral.version` key is what distinguishes the two. New keys must be additive —
clients may parse the `git` block.

## Test

```bash
cd mistral21
tox -e py3            # unit tests, .stestr.conf -> ./mistral/tests/unit
```

All `tox.ini` and `.stestr.conf` paths are `{toxinidir}`-relative, so no edits are
needed when running from inside this directory.

## Version-specific files

Only these differ from the repository root; everything else is a copy.

| File | Here (21) | Repository root (22) |
|------|-----------|----------------------|
| `Dockerfile` | `PBR_VERSION="21.0.0"`, installs `nc_requirements-21.txt`, `COPY mistral21/` | current version, `nc_requirements.txt`, `COPY .` |
| `nc_requirements-21.txt` | 21 pins | `nc_requirements.txt` = current pins |
| `opensource_version.py` | `MISTRAL_VERSION = '21.0.0'` | `MISTRAL_VERSION = '22.0.0'` |
| `tox.ini` | upstream install (OpenStack upper-constraints) | Qubership fork (installs `nc_requirements.txt`) |

`requirements.txt`, `test-requirements.txt`, `setup.cfg`, `setup.py`, `.stestr.conf`,
`.coveragerc`, `bindep.txt`, `config/` and `tools/` are copies of the root versions.

Both trees declare `name = mistral` in `setup.cfg` and export the same console
scripts (`mistral-server`, `mistral-db-manage`, ...). They are never installed into
the same environment: each Docker image installs exactly one tree.

## Dependency updates

`renovate.json` caps `setuptools` below 82 for files in **both** trees, and
`oslo.context` below 6.5 for the 21 tree only (6.5.0+ needs Python >=3.11, and the 21
image still builds on Python 3.10; the 22 tree is on Python 3.13). 21 still receives normal and
security updates: Renovate updates each file independently, so a bump for 22 does
not reach 21 and vice versa. The two trees may therefore drift, which is intended —
21 is a supported previous major, not a frozen copy.

## Database migrations

Each tree carries its **own** two migration chains:

- `mistral/db/sqlalchemy/migration/alembic_migrations/versions/` (upstream, 45 files in 21)
- `mistral/db/sqlalchemy/nc_migration/nc_alembic_migrations/versions/` (NetCracker, 5 files in 21)

A database is migrated by the `mistral-db-manage` that ships in the image being
deployed, so a 21 deployment runs 21's chains and a 22 deployment runs 22's.
Do not merge the two trees' chains.

At the 22.0.0 upgrade both trees carry the same chains, so the schema is identical.
That is a property of this upgrade, not a guarantee: future 22 releases may add
migrations that 21 does not know about.

## Choosing a version at deploy time

Version is chosen by the deployment descriptor in
`PROD.Platform.HA/mistral-operator`:

| Descriptor | `mistralImage` |
|------------|----------------|
| `delivery/mistral/21.0.0/` | `qubership-mistral-21` |
| `delivery/mistral/22.0.0/` | `qubership-mistral` |

The Operator, blue-green agent, disaster-recovery daemon and test images are shared
by both descriptors; 22 requires no change to any of them.

### Release pinning of the 21 image

The chart's `mistral.dockerImage` carries the 22 image. The 21 image is pinned through
`mistral21.dockerImage` in `values.yaml`. The chart templates do not read it. It exists
so that `.github/helm-charts-release-config.yaml` can rewrite its tag at release, and
so that the delivery pipeline (`PROD.Platform.HA/mistral-operator`) can replace the
`qubership-mistral-21:main` tag in `delivery/mistral/21.0.0/description.yaml` with the
release tag. Keep the image name in `values.yaml`, the release config and the
descriptor identical.

## Upgrades

**21 → 22 is supported. 22 → 21 is not.** A 22 deployment may run database
migrations that 21 cannot reverse, and the 21 image only knows its own migration
chains. Roll back by restoring the database, not by pointing the deployment at the
21 image.

## Retirement

Support window is **current + previous**. When the next major (23) lands:

1. snapshot the then-current tree to `mistral22/`
2. upgrade the repository root to 23
3. delete this directory, plus:
   - the `qubership-mistral-21` component in `.github/docker-build-config.json`
     and `.github/workflows/clean.yml`
   - `delivery/mistral/21.0.0/`, its `.mistral-manifest-21` job, promote snippet
     and CCI entry in `PROD.Platform.HA/mistral-operator`
   - the `mistral21` entry in that repository's `.gitlab-ci/cci/cci_config.yml`
   - the 21 rows in `AGENTS.md` and `.github/instructions/`
