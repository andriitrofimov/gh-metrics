#!/bin/bash

# Configuration
ORG="${1:-pixellot}"
SINCE="${2:-2025-01-01}"
JSON_FILE="repositories.all.json"
ALL_FILE="repositories.all.txt"
LATEST_FILE="repositories.latest.txt"
LIMIT=1000

echo "Fetching all repositories from organization: $ORG..."

# Fetch all repositories with detailed information and format JSON
gh repo list "$ORG" \
  --limit "$LIMIT" \
  --json nameWithOwner,name,description,updatedAt,pushedAt \
  | jq '.' > "$JSON_FILE"

# Convert SINCE date to ISO 8601 timestamp
SINCE_TIMESTAMP="${SINCE}T00:00:00Z"

# Generate repositories.all.txt (all repos)
jq -r '.[].nameWithOwner' "$JSON_FILE" > "$ALL_FILE"

# Generate repositories.latest.txt (repos updated since SINCE date)
jq -r --arg cutoff "$SINCE_TIMESTAMP" \
  '[.[] | select(.updatedAt >= $cutoff or .pushedAt >= $cutoff)] | .[].nameWithOwner' \
  "$JSON_FILE" > "$LATEST_FILE"

# Count repositories
TOTAL_COUNT=$(jq 'length' "$JSON_FILE")
LATEST_COUNT=$(wc -l < "$LATEST_FILE" | xargs)

echo ""
echo "✓ Found $TOTAL_COUNT repositories"
echo "✓ $LATEST_COUNT repositories updated since $SINCE"
echo ""
echo "Output files:"
echo "  - $JSON_FILE (detailed info)"
echo "  - $ALL_FILE (all repos)"
echo "  - $LATEST_FILE (repos updated since $SINCE)"
