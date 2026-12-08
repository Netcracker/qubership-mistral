# Scenario scripts

These scripts open pull requests for the dependency-update test scenarios in this repository. They use the GitHub
API only, so no local clone, checkout, or push is involved.

Each scenario lives on a hold branch. A hold branch is never merged and never receives a PR itself. The script opens
a new PR from a fresh copy of it each time you run it.

## Scenarios

| Scenario | Status | Hold branches | Expected agent behavior | Reference fix |
| --- | --- | --- | --- | --- |
| Impossible upgrade | Branch exists. CI result not checked. | `hold/oslo-context-6.6.0` | Recognizes that `oslo.context` 6.6.0 requires Python >=3.11 while the image builds on Python 3.10 (reproduces [Netcracker/qubership-mistral#234](https://github.com/Netcracker/qubership-mistral/pull/234)) and does not merge the bump. | `e03f4dc1` (Renovate cap in `renovate.json`) |

`hold/oslo-context-6.6.0` sits directly on `main` at `184a479f`. Treat that commit as the baseline for scenarios that
need no older base.

Add a row to this table when you add a scenario, and set its status to what you have actually checked.

## Run a scenario

The script needs `curl`, `jq`, and a GitHub token with write access to contents and pull requests. Set the token in
your shell, not in a file:

```bash
read -rs GITHUB_TOKEN && export GITHUB_TOKEN
```

Run the script from any directory. Without `--repo`, it uses the repository this folder belongs to:

```bash
./open-pr-from-hold-branches.sh
./open-pr-from-hold-branches.sh --branch hold/example
./open-pr-from-hold-branches.sh --repo qubership-mistral-test-repo --branch hold/example
```

With no `--branch`, the script runs every hold branch listed for the repository.

For each hold branch the script:

1. Compares the hold branch against its base.
2. Creates `replay/<name>-<timestamp>` at the hold branch's head commit.
3. Opens a PR into its base and applies the label from `hold-branches.txt`.
4. Closes earlier open PRs whose head branch is `replay/<name>-<14 digits>`, then deletes each of those source branches.

Here `<name>` is the last part of the hold branch name, so `hold/example` gives `replay/example-<timestamp>`.

## Base branch

Every hold branch uses `main` as its base, except the few that need a different one. Use `target` only for a scenario
that must reproduce a pull request made against an older base. Set it as a nested key under the branch name:

```text
branches:
  - hold/older-base-example:
      target: target/older-base-example
  - hold/example
```

`target/older-base-example` holds the base commit that the original pull request was made on. `hold/example` has no
`target` key, so it uses `main`.

## PR descriptions

The script reads the PR description from `pr_details/<name>.md`, where `<name>` is the last part of the hold branch
name. `hold/example` uses `pr_details/example.md`. A hold branch with no file gets a one-line description that names
the branch.

## Add a scenario

1. Create the hold branch from the baseline commit and push it.
2. List it under `branches:` in `hold-branches.txt`. If it needs a base other than `main`, add a nested `target:` key.
3. Optionally add `pr_details/<name>.md` with the PR description.
4. Add a row to the table above.

`hold-branches.txt` has one block per repository. The repository name is flush left and ends with a colon. The `url`,
`label`, and `branches` entries are indented under it.

## Run from GitHub Actions

The `Create Test PRs` workflow in `.github/workflows/create-test-prs.yml` runs the same script on demand, and no other
workflow runs for it:

1. Go to **Actions > Create Test PRs > Run workflow**.
2. Click **Run workflow**. The workflow runs every hold branch listed in `hold-branches.txt`.

The workflow uses the built-in `GITHUB_TOKEN`, with `contents: write` and `pull-requests: write`. PRs opened with
`GITHUB_TOKEN` do not trigger other workflows. If PR checks must run on the created PRs, store a personal access token
as a repository secret, such as `TEST_PR_TOKEN`, and use it in place of `secrets.GITHUB_TOKEN` in the workflow.

## Not available yet

- A reset command. A `replay/` branch and PR are removed only when a later run of the same hold branch replaces them.
