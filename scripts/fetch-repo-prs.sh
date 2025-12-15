#!/bin/bash

# Check if required arguments are provided
if [ -z "$1" ] || [ -z "$2" ]; then
  echo "Error: Repository and date arguments are required"
  echo "Usage: $0 OWNER/REPO YYYY-MM-DD [page_size]"
  exit 1
fi

# Configuration
REPO="$1"
SINCE_DATE="$2"
PAGE_SIZE=${3:-100}  # Default page size is 100

# Extract owner and repo name
OWNER=$(echo "$REPO" | cut -d'/' -f1)
REPO_NAME=$(echo "$REPO" | cut -d'/' -f2)

# Create output directory
mkdir -p output/pr

OUTPUT_FILE="output/pr/${REPO_NAME}.json"

# Validate date format
if ! date -j -f "%Y-%m-%d" "$SINCE_DATE" >/dev/null 2>&1; then
  echo "Error: Invalid date format. Use YYYY-MM-DD"
  exit 1
fi

# Convert to ISO 8601 timestamp
SINCE_TIMESTAMP="${SINCE_DATE}T00:00:00Z"

# GraphQL query to fetch pull requests with pagination
query='
query($owner: String!, $repo: String!, $first: Int!, $after: String) {
  repository(owner: $owner, name: $repo) {
    pullRequests(first: $first, after: $after, orderBy: {field: CREATED_AT, direction: DESC}) {
      nodes {
        number
        author {
          login
        }
        state
        additions
        deletions
        changedFiles
        commits {
          totalCount
        }
        createdAt
        mergedAt
        closedAt
        reviews(first: 100) {
          nodes {
            author {
              login
            }
          }
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
}
'

# Initialize variables
AFTER=""
HAS_NEXT_PAGE=true
ALL_NODES="[]"
TOTAL_FETCHED=0
SHOULD_STOP=false

echo "[$REPO] Fetching pull requests since $SINCE_DATE..."

# Pagination loop
while [ "$HAS_NEXT_PAGE" = "true" ] && [ "$SHOULD_STOP" = "false" ]; do
  # Execute GraphQL query
  if [ -z "$AFTER" ]; then
    RESPONSE=$(gh api graphql \
      -f query="$query" \
      -f owner="$OWNER" \
      -f repo="$REPO_NAME" \
      -F first="$PAGE_SIZE")
  else
    RESPONSE=$(gh api graphql \
      -f query="$query" \
      -f owner="$OWNER" \
      -f repo="$REPO_NAME" \
      -F first="$PAGE_SIZE" \
      -f after="$AFTER")
  fi

  # Extract nodes and pagination info
  NODES=$(echo "$RESPONSE" | jq '.data.repository.pullRequests.nodes')
  HAS_NEXT_PAGE=$(echo "$RESPONSE" | jq -r '.data.repository.pullRequests.pageInfo.hasNextPage')
  AFTER=$(echo "$RESPONSE" | jq -r '.data.repository.pullRequests.pageInfo.endCursor')
  
  # Filter nodes by date and check if we should stop
  FILTERED_NODES=$(echo "$NODES" | jq --arg since "$SINCE_TIMESTAMP" '[.[] | select(.createdAt >= $since)]')
  FILTERED_COUNT=$(echo "$FILTERED_NODES" | jq 'length')
  NODE_COUNT=$(echo "$NODES" | jq 'length')
  
  # If filtered count is less than total count, we've passed the date threshold
  if [ "$FILTERED_COUNT" -lt "$NODE_COUNT" ]; then
    SHOULD_STOP=true
  fi
  
  # Transform and merge filtered nodes into all nodes
  TRANSFORMED_NODES=$(echo "$FILTERED_NODES" | jq '[.[] | {
    id: .number,
    author: .author.login,
    state: .state,
    additions: .additions,
    deletions: .deletions,
    changedFiles: .changedFiles,
    commits: .commits.totalCount,
    createdAt: .createdAt,
    mergedAt: .mergedAt,
    closedAt: .closedAt,
    reviewers: ([.reviews.nodes[]?.author.login] | unique)
  }]')
  
  ALL_NODES=$(echo "$ALL_NODES" "$TRANSFORMED_NODES" | jq -s '.[0] + .[1]')
  TOTAL_FETCHED=$((TOTAL_FETCHED + FILTERED_COUNT))
  
  echo "[$REPO] Fetched $TOTAL_FETCHED PRs so far..."
  
  # Stop if no more pages or if we've gone past the date
  if [ "$HAS_NEXT_PAGE" != "true" ] || [ "$SHOULD_STOP" = "true" ]; then
    break
  fi
done

# Save to file
echo "$ALL_NODES" > "$OUTPUT_FILE"

echo "[$REPO] ✓ Complete! Saved $TOTAL_FETCHED pull requests to $OUTPUT_FILE"
