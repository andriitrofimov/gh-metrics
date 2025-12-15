#!/bin/bash

# Check if date argument is provided
if [ -z "$1" ]; then
  echo "Error: Date argument is required (format: YYYY-MM-DD)"
  echo "Usage: $0 YYYY-MM-DD [repos_file]"
  echo ""
  echo "repos_file: Optional path to file with list of repositories (owner/repo format)"
  echo "           If not provided, fetches all repositories from the organization"
  exit 1
fi

# Configuration
ORG="pixellot"
SINCE_DATE="$1"
REPOS_FILE="${2:-}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FETCH_SCRIPT="$SCRIPT_DIR/fetch-repo-prs.sh"

# Check if fetch script exists
if [ ! -f "$FETCH_SCRIPT" ]; then
  echo "Error: fetch-repo-prs.sh not found in $SCRIPT_DIR"
  exit 1
fi

# Get list of repositories
if [ -n "$REPOS_FILE" ]; then
  # Read from file
  if [ ! -f "$REPOS_FILE" ]; then
    echo "Error: Repositories file not found: $REPOS_FILE"
    exit 1
  fi
  echo "Reading repositories from $REPOS_FILE..."
  REPOS=$(cat "$REPOS_FILE")
else
  # Fetch all repos from organization
  echo "Fetching all repositories from organization: $ORG..."
  REPOS=$(gh repo list "$ORG" --limit 1000 --json nameWithOwner --jq '.[].nameWithOwner')
fi

# Count repositories
REPO_COUNT=$(echo "$REPOS" | wc -l | xargs)
echo "Found $REPO_COUNT repositories to process"
echo ""

# Process each repository
CURRENT=0
FAILED_REPOS=()

for REPO in $REPOS; do
  CURRENT=$((CURRENT + 1))
  echo "========================================="
  echo "Processing repository $CURRENT/$REPO_COUNT: $REPO"
  echo "========================================="
  
  # Run fetch script for this repository
  if "$FETCH_SCRIPT" "$REPO" "$SINCE_DATE"; then
    echo ""
  else
    echo "[ERROR] Failed to fetch PRs for $REPO"
    FAILED_REPOS+=("$REPO")
    echo ""
  fi
done

echo "========================================="
echo "Summary"
echo "========================================="
echo "Total repositories: $REPO_COUNT"
echo "Successful: $((REPO_COUNT - ${#FAILED_REPOS[@]}))"
echo "Failed: ${#FAILED_REPOS[@]}"

if [ ${#FAILED_REPOS[@]} -gt 0 ]; then
  echo ""
  echo "Failed repositories:"
  for REPO in "${FAILED_REPOS[@]}"; do
    echo "  - $REPO"
  done
  exit 1
fi

echo ""
echo "✓ All repositories processed successfully!"
