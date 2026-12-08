#!/usr/bin/env bash
# Opens a new GitHub pull request from each hold branch, then closes the
# earlier replay pull requests for that same hold branch and deletes their
# source branches.
#
# The hold branches keep the changes. This script does not move them.
# It uses the GitHub API only: no local clone, checkout, or push.
# For each hold branch it creates a new branch at the hold branch's head commit
# and opens a pull request into the base branch.
#
# GITHUB_TOKEN must be set in the environment. The script stops without it,
# because pull requests are created and old ones closed through the GitHub API.
# The token is never written to disk or printed.
#
# An old pull request is closed only when its head branch matches
# replay/<name>-<14-digit timestamp>, where <name> is the last segment of the
# hold branch name. After closing it, the script deletes that source branch.
#
# Each run uses a new branch name, because GitHub opens one pull request per
# head branch.
#
# The pull request description comes from pr_details/<name>.md, next to this script,
# where <name> is the last segment of the hold branch name (hold/foo uses foo.md).
# Without that file, the description is a single line naming the hold branch.
#
# Requires: curl and jq. No local git clone is used.
#
# Usage, from any directory. --repo defaults to the repository this script lives in:
#   .../open-pr-from-hold-branches.sh
#   .../open-pr-from-hold-branches.sh --branch hold/example
#   .../open-pr-from-hold-branches.sh --repo qubership-mistral-test-repo --branch hold/example
#
# hold-branches.txt, next to this script, lists each project by name.
# --repo selects that block: its url, label, and branches.
# With no --branch, every branch under the named project is used.
# A --branch value must be one of that project's branches.
#
# Most branches use main as their base. Only a branch that names one with
# target uses that base instead. Set it as a nested key under the branch, for example:
#   - hold/example:
#       target: target/example
# The pull request then targets that base.

set -euo pipefail
# Tracing would print expanded arguments, including the token. Keep it off.
set +x

TARGET="main"
SOURCES=()
HOLD_SOURCES=()
declare -A HOLD_TARGET=()
REPO_ARG=""
REPO_NAME=""
REPO_URL=""
LABEL=""
HOLD_LIST=""
TOKEN=""

die() {
  echo "error: $*" >&2
  exit 1
}

warn() {
  echo "  warning: $*" >&2
}

usage() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
}

# Prints the GitHub API base for REPO_URL, for example
# https://api.github.com/repos/owner/repo.
api_base_from_repo_url() {
  local url rest host path
  url="${REPO_URL%/}"
  url="${url%.git}"
  [[ "$url" == https://* ]] || die "repo url must start with https:// : $REPO_URL"
  rest="${url#https://}"
  host="${rest%%/*}"
  path="${rest#*/}"
  [[ -n "$host" && -n "$path" && "$path" != "$rest" ]] || die "cannot parse $REPO_URL"
  if [[ "$host" == "github.com" ]]; then
    printf 'https://api.github.com/repos/%s' "$path"
  else
    printf 'https://%s/api/v3/repos/%s' "$host" "$path"
  fi
}

# Calls the GitHub API and prints the response body.
# A non-2xx status prints the body on stderr and returns 1.
api_request() {
  local method="$1" url="$2"
  shift 2
  local raw code payload
  raw="$(curl -sS -X "$method" \
    -K <(printf 'header = "Authorization: Bearer %s"\n' "$TOKEN") \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -w $'\n%{http_code}' \
    "$@" \
    "$url")" || return 1
  code="${raw##*$'\n'}"
  payload="${raw%$'\n'*}"
  if [[ "$code" -lt 200 || "$code" -ge 300 ]]; then
    echo "$payload" >&2
    return 1
  fi
  printf '%s' "$payload"
}

# GET request to the GitHub API. The token is passed through a file descriptor
# so it never appears in the process list.
api_get() {
  curl -sS -f --get \
    -K <(printf 'header = "Authorization: Bearer %s"\n' "$TOKEN") \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "$1"
}

# PATCH request that closes a pull request.
api_close() {
  printf '{"state":"closed"}' | api_request PATCH "$1" \
    -H "Content-Type: application/json" --data-binary @- >/dev/null
}

# Prints "<number><TAB><head_branch>" for each open pull request into $3
# whose head branch is exactly replay/<leaf>-<14-digit timestamp>.
# The match is done on the string, not as a regex, so the leaf name is literal.
find_old_replay_prs() {
  local api="$1" leaf="$2" base="$3" page=1 body count
  local prefix="replay/${leaf}-" base_enc
  base_enc="$(jq -rn --arg v "$base" '$v | @uri')"
  while :; do
    body="$(api_get "$api/pulls?state=open&base=$base_enc&per_page=100&page=$page")" || return 1
    printf '%s' "$body" | jq -r --arg p "$prefix" '
      .[]
      | select(.head.ref | startswith($p))
      | select(.head.ref[($p | length):] | test("^[0-9]{14}$"))
      | "\(.number)\t\(.head.ref)"'
    count="$(printf '%s' "$body" | jq 'length')"
    [[ "$count" -lt 100 ]] && break
    page=$((page + 1))
  done
}

# Reads one project block from the hold list. The block name is flush left and
# ends with a colon. url, label, and branches are indented under it.
# Only the block named $2 is kept.
read_repo() {
  local list="$1" wanted="$2"
  local line trimmed key value in_repo=0 in_branches=0
  local current_branch="" branch_indent=0
  [[ -f "$list" ]] || die "$list does not exist"
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    trimmed="${line#"${line%%[![:space:]]*}"}"
    [[ -z "$trimmed" || "$trimmed" == \#* ]] && continue

    if [[ "$line" != [[:space:]]* ]]; then
      in_branches=0
      local header="${trimmed%:}"
      if [[ "$header" == "$wanted" ]]; then
        in_repo=1
        REPO_NAME="$header"
      else
        in_repo=0
      fi
      continue
    fi

    [[ "$in_repo" -eq 1 ]] || continue

    if [[ "$trimmed" == "branches:" ]]; then
      in_branches=1
      continue
    fi

    if [[ "$in_branches" -eq 1 ]]; then
      local indent="${line%%[![:space:]]*}"
      if [[ "$trimmed" == "- "* ]]; then
        # A branch line. A trailing colon means settings follow on indented lines.
        local name="${trimmed#- }"
        name="${name%:}"
        [[ -n "$name" ]] || die "empty branch name under $wanted"
        [[ "$name" != *[[:space:]]* ]] || die "branch name cannot contain spaces: $name"
        current_branch="$name"
        branch_indent=${#indent}
        HOLD_SOURCES+=("$name")
        continue
      fi
      [[ -n "$current_branch" && ${#indent} -gt $branch_indent ]] \
        || die "unexpected line under branches of $wanted: $trimmed"
      key="${trimmed%%:*}"
      value="${trimmed#*:}"
      value="${value#"${value%%[![:space:]]*}"}"
      case "$key" in
        target) HOLD_TARGET["$current_branch"]="$value" ;;
        *) die "unknown setting for $current_branch under $wanted: $key" ;;
      esac
      continue
    fi

    key="${trimmed%%:*}"
    key="${key%"${key##*[![:space:]]}"}"
    value="${trimmed#*:}"
    value="${value#"${value%%[![:space:]]*}"}"
    case "$key" in
      url) REPO_URL="$value" ;;
      label) LABEL="$value" ;;
      *) die "unknown setting under $wanted: $key" ;;
    esac
  done < "$list"

  [[ -n "$REPO_NAME" ]] || die "repo $wanted is not listed in $list"
  [[ -n "$REPO_URL" ]] || die "repo $wanted has no url"
  [[ ${#HOLD_SOURCES[@]} -gt 0 ]] || die "repo $wanted has no branches"
}

main() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --repo|-r)
        [[ $# -ge 2 ]] || die "$1 needs a value"
        REPO_ARG="$2"
        shift 2
        ;;
      --branch|--source|-b|-s)
        [[ $# -ge 2 ]] || die "$1 needs a value"
        IFS=',' read -r -a parts <<< "$2"
        for p in "${parts[@]}"; do
          p="${p//[[:space:]]/}"
          [[ -n "$p" ]] && SOURCES+=("$p")
        done
        shift 2
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "unknown argument: $1 (see --help)"
        ;;
    esac
  done

  # The hold list sits next to this script. --repo selects one project block.
  # With no --repo, use the name of the repository directory that contains this script.
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -z "$REPO_ARG" ]]; then
    REPO_ARG="$(basename "$(cd "$script_dir/.." && pwd)")"
    echo "No --repo given, using $REPO_ARG"
  fi
  HOLD_LIST="$script_dir/hold-branches.txt"
  read_repo "$HOLD_LIST" "$REPO_ARG"

  local project_url="${REPO_URL%/}"
  project_url="${project_url%.git}"
  echo "Repository: $REPO_NAME ($project_url)"

  if [[ ${#SOURCES[@]} -eq 0 ]]; then
    SOURCES=("${HOLD_SOURCES[@]}")
  else
    local asked listed known
    for asked in "${SOURCES[@]}"; do
      known=0
      for listed in "${HOLD_SOURCES[@]}"; do
        [[ "$asked" == "$listed" ]] && known=1
      done
      [[ "$known" -eq 1 ]] || die "$asked is not a branch of $REPO_NAME. Listed: ${HOLD_SOURCES[*]}"
    done
  fi
  echo "Branches: ${SOURCES[*]}"

  # A token is mandatory: branches and pull requests all go through the API.
  TOKEN="${GITHUB_TOKEN:-}"
  if [[ -z "$TOKEN" ]]; then
    die "GITHUB_TOKEN is not set. Set it first (for example: read -rs GITHUB_TOKEN && export GITHUB_TOKEN), then run again."
  fi
  local api
  api="$(api_base_from_repo_url)"

  local stamp
  stamp="$(date +%Y%m%d%H%M%S)"

  local name leaf branch base
  for name in "${SOURCES[@]}"; do
    leaf="${name##*/}"
    branch="replay/$leaf-$stamp"
    base="${HOLD_TARGET[$name]:-$TARGET}"

    echo
    echo "Hold branch $name"
    echo "  new branch $branch from $base"

    local from_enc to_enc compare ahead_by head_sha subject
    from_enc="$(jq -rn --arg v "$base" '$v | @uri')"
    to_enc="$(jq -rn --arg v "$name" '$v | @uri')"
    compare="$(api_request GET "$api/compare/${from_enc}...${to_enc}")" \
      || die "cannot compare $base with $name"
    ahead_by="$(printf '%s' "$compare" | jq -r '.ahead_by')"

    if [[ "$ahead_by" -eq 0 ]]; then
      echo "  already contained in $base, skipping"
      continue
    fi

    head_sha="$(printf '%s' "$compare" | jq -r '.commits[-1].sha')"
    subject="$(printf '%s' "$compare" | jq -r '.commits[0].commit.message | split("\n")[0]')"
    if [[ "$ahead_by" -gt 1 ]]; then
      subject="Replay $name"
    fi

    # Read the old replay pull requests before creating the branch, so the new one is not in the list.
    local old_prs=""
    if old_prs="$(find_old_replay_prs "$api" "$leaf" "$base")"; then
      local old_count=0
      [[ -n "$old_prs" ]] && old_count="$(printf '%s\n' "$old_prs" | wc -l)"
      echo "  found $old_count open replay pull request(s) for $leaf"
    else
      warn "could not list old pull requests, they will be left open"
      old_prs=""
    fi

    echo "  creating $branch at ${head_sha:0:7}"
    local ref_body
    ref_body="$(jq -n --arg r "refs/heads/$branch" --arg s "$head_sha" '{ref: $r, sha: $s}')"
    printf '%s' "$ref_body" | api_request POST "$api/git/refs" \
      -H "Content-Type: application/json" --data-binary @- >/dev/null \
      || die "could not create branch $branch"

    # A file named pr_details/<leaf>.md supplies the description. Without one, use a one-line default.
    local description="Replays hold branch $name." desc_file="$script_dir/pr_details/$leaf.md"
    if [[ -f "$desc_file" ]]; then
      description="$(tr -d '\r' < "$desc_file")"
      echo "  description from pr_details/$leaf.md"
    fi

    local pr_body created new_num
    pr_body="$(jq -n \
      --arg h "$branch" --arg b "$base" --arg title "$subject" --arg d "$description" \
      '{head: $h, base: $b, title: $title, body: $d}')"
    if ! created="$(printf '%s' "$pr_body" | api_request POST "$api/pulls" \
      -H "Content-Type: application/json" --data-binary @-)"; then
      api_request DELETE "$api/git/refs/heads/$branch" >/dev/null || true
      die "could not create the pull request for $branch. Deleted $branch."
    fi
    new_num="$(printf '%s' "$created" | jq -r '.number')"
    echo "  opened #$new_num: $(printf '%s' "$created" | jq -r '.html_url')"

    if [[ -n "$LABEL" ]]; then
      local label_body
      label_body="$(jq -n --arg l "$LABEL" '{labels: ($l | split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0)))}')"
      if ! printf '%s' "$label_body" | api_request POST "$api/issues/$new_num/labels" \
        -H "Content-Type: application/json" --data-binary @- >/dev/null; then
        warn "opened #$new_num but could not apply label $LABEL"
      fi
    fi

    if [[ -n "$old_prs" ]]; then
      local num source
      while IFS=$'\t' read -r num source; do
        [[ -n "$num" ]] || continue
        if api_close "$api/pulls/$num"; then
          echo "  closed #$num ($source)"
          if api_request DELETE "$api/git/refs/heads/$source" >/dev/null; then
            echo "  deleted branch $source"
          else
            warn "closed #$num but could not delete branch $source"
          fi
        else
          warn "could not close #$num ($source)"
        fi
      done <<< "$old_prs"
    fi
  done

  echo
  echo "Done."
}

# Run main only when executed directly, so the helper functions can be sourced for tests.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
