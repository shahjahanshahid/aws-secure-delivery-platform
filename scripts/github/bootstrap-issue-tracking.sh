#!/usr/bin/env bash
# Make the repository's labels and milestones match the definitions below.
#
# Safe to re-run: it compares what exists on GitHub with what is defined here
# and only creates or updates the differences. It never deletes anything and
# never changes a milestone's open/closed state.
#
# Usage:
#   scripts/github/bootstrap-issue-tracking.sh --dry-run   # show changes only
#   scripts/github/bootstrap-issue-tracking.sh             # apply changes
#
# Requires: bash 4+, an authenticated gh CLI, run from inside the repository.
set -euo pipefail

EXPECTED_REPO="${EXPECTED_REPO:-shahjahanshahid/aws-secure-delivery-platform}"

# name|color|description (description max 100 characters)
LABELS=$(cat <<'EOF'
area:linux|1D76DB|Linux hosts and administration
area:network|1D76DB|Networking, DNS and firewalls
area:aws|1D76DB|AWS accounts and resources
area:terraform|1D76DB|Terraform code and state
area:kubernetes|1D76DB|K3s, EKS, Helm and Argo CD
area:app|1D76DB|Demo service and container image
area:ci|1D76DB|GitHub Actions and repository automation
area:security|1D76DB|Security controls and tests
area:observability|1D76DB|Metrics, logs, alerts and dashboards
area:docs|1D76DB|Documentation and diagrams
type:epic|5319E7|Milestone-level tracking issue
type:task|C5DEF5|Unit of work with tests and evidence
type:incident|B60205|Incident or controlled failure exercise
type:decision|FBCA04|Decision to record as an ADR
type:demo|0E8A16|Recorded demonstration
EOF
)

# title|description
MILESTONES=$(cat <<'EOF'
M0: Architecture and GitHub foundation|Scope, architecture, trust boundaries, cost guardrails and repository controls. No cloud resources.
M1: Linux, networking and lab automation|Clean hypervisor, template-built node VMs, Ansible-managed hosts, host firewalls and tested runbooks.
M2: Service, containers, K3s and Helm|FastAPI test service in a hardened image, deployed to a three-node K3s cluster with Helm.
M3: Secure CI pipeline|SAST, SCA, DAST, IaC, container and secret scanning gates, SBOM and image signing.
M4: GitOps with Argo CD|Git as the only path to change what runs on the local cluster.
M5: AWS foundation with Terraform|State backend, network, IAM, KMS, ECR and GitHub OIDC federation through reviewed Terraform.
M6: Ephemeral EKS lifecycle|Create, deploy, verify, destroy and audit the AWS environment for each session.
M7: Security hardening|Workload identity, secrets, KMS, admission control and network policy, proven by denied operations.
M8: Observability and incident response|Metrics, logs and alerts that survive cluster failures, and a documented incident.
M9: Reliability and recovery|Failure tests, GitOps recovery, drift detection, backup and restore.
M10: Portfolio and demos|Evidence index, recorded walkthrough and real cost record.
EOF
)

DRY_RUN=false
case "${1:-}" in
  --dry-run) DRY_RUN=true ;;
  "") ;;
  *) echo "usage: $0 [--dry-run]" >&2; exit 2 ;;
esac

die() { echo "error: $*" >&2; exit 1; }

command -v gh >/dev/null || die "gh CLI not found"
gh auth status >/dev/null 2>&1 || die "gh is not authenticated (run: gh auth status)"

repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null) \
  || die "cannot determine the repository; run this from inside the clone"
[[ "$repo" == "$EXPECTED_REPO" ]] \
  || die "refusing to run: current repository is '$repo', expected '$EXPECTED_REPO'"

$DRY_RUN && echo "Dry run against $repo: no changes will be made."

# ---- Labels -----------------------------------------------------------------

declare -A have_color have_desc
while IFS=$'\t' read -r name color desc; do
  have_color["$name"]="${color,,}"
  have_desc["$name"]="$desc"
done < <(gh label list -R "$repo" --limit 500 \
           --json name,color,description \
           --jq '.[] | [.name, .color, .description] | @tsv')

created=0 updated=0 unchanged=0
while IFS='|' read -r name color desc; do
  [[ -z "$name" ]] && continue
  if [[ -z "${have_color[$name]+set}" ]]; then
    echo "label     create    $name"
    $DRY_RUN || gh label create "$name" -R "$repo" --color "$color" --description "$desc" </dev/null >/dev/null
    created=$((created + 1))
  elif [[ "${have_color[$name]}" != "${color,,}" || "${have_desc[$name]}" != "$desc" ]]; then
    echo "label     update    $name"
    $DRY_RUN || gh label edit "$name" -R "$repo" --color "$color" --description "$desc" </dev/null >/dev/null
    updated=$((updated + 1))
  else
    unchanged=$((unchanged + 1))
  fi
done <<< "$LABELS"
echo "labels:     created=$created updated=$updated unchanged=$unchanged"

# ---- Milestones -------------------------------------------------------------

declare -A ms_number ms_desc
while IFS=$'\t' read -r number title desc; do
  ms_number["$title"]="$number"
  ms_desc["$title"]="$desc"
done < <(gh api "repos/$repo/milestones?state=all&per_page=100" \
           --jq '.[] | [.number, .title, (.description // "")] | @tsv')

created=0 updated=0 unchanged=0
while IFS='|' read -r title desc; do
  [[ -z "$title" ]] && continue
  if [[ -z "${ms_number[$title]+set}" ]]; then
    echo "milestone create    $title"
    $DRY_RUN || gh api --method POST "repos/$repo/milestones" \
                  -f title="$title" -f description="$desc" --silent </dev/null
    created=$((created + 1))
  elif [[ "${ms_desc[$title]}" != "$desc" ]]; then
    echo "milestone update    $title"
    $DRY_RUN || gh api --method PATCH "repos/$repo/milestones/${ms_number[$title]}" \
                  -f description="$desc" --silent </dev/null
    updated=$((updated + 1))
  else
    unchanged=$((unchanged + 1))
  fi
done <<< "$MILESTONES"
echo "milestones: created=$created updated=$updated unchanged=$unchanged"
