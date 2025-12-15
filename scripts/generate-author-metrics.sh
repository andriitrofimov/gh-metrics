#!/bin/bash

# Configuration
PR_DIR="output/pr"
METRICS_DIR="output/metrics"
OUTPUT_CSV="$METRICS_DIR/author-metrics.csv"
OUTPUT_JSON="$METRICS_DIR/author-metrics.json"

# Check if PR directory exists and has files
if [ ! -d "$PR_DIR" ] || [ -z "$(ls -A $PR_DIR/*.json 2>/dev/null)" ]; then
  echo "Error: No PR data found in $PR_DIR/"
  echo "Run 'make fetch-all' first to collect PR data"
  exit 1
fi

# Create metrics directory
mkdir -p "$METRICS_DIR"

echo "Generating author metrics from PR data..."

# Count files to process
FILE_COUNT=$(ls -1 "$PR_DIR"/*.json 2>/dev/null | wc -l | xargs)
echo "Processing $FILE_COUNT repository files..."

# Combine all PR data and aggregate by author and week
jq -s '
  # Flatten all arrays into one and add week_start field
  [.[][] | select(.author != null) | 
    . + {
      week_start: (
        .createdAt | fromdateiso8601 | 
        (. - ((. + 259200) % 604800)) | 
        strftime("%Y-%m-%d")
      )
    }
  ] as $all_prs |
  
  # Group by author and week
  ($all_prs | group_by([.author, .week_start])) |
  
  # Calculate metrics for each author-week combination
  map(
    .[0].author as $current_author |
    .[0].week_start as $week |
    {
      date: $week,
      author: $current_author,
      total_prs: length,
      merged_prs: ([.[] | select(.state == "MERGED")] | length),
      open_prs: ([.[] | select(.state == "OPEN")] | length),
      closed_prs: ([.[] | select(.state == "CLOSED")] | length),
      total_additions: ([.[].additions] | add // 0),
      total_deletions: ([.[].deletions] | add // 0),
      total_changed_files: ([.[].changedFiles] | add // 0),
      total_commits: ([.[].commits] | add // 0),
      avg_additions: (([.[].additions] | add // 0) / length | floor),
      avg_deletions: (([.[].deletions] | add // 0) / length | floor),
      avg_changed_files: (([.[].changedFiles] | add // 0) / length | floor),
      avg_commits: (([.[].commits] | add // 0) / length | floor),
      avg_time_to_merge_hours: (
        [.[] | select(.state == "MERGED" and .mergedAt != null and .createdAt != null) |
          (((.mergedAt | fromdateiso8601) - (.createdAt | fromdateiso8601)) / 3600)
        ] | 
        if length > 0 then (add / length | floor) else 0 end
      ),
      avg_time_to_merge_days: (
        [.[] | select(.state == "MERGED" and .mergedAt != null and .createdAt != null) |
          (((.mergedAt | fromdateiso8601) - (.createdAt | fromdateiso8601)) / 86400)
        ] | 
        if length > 0 then (add / length * 10 | floor / 10) else 0 end
      ),
      prs_reviewed: (
        $all_prs | 
        [.[] | select(.author != $current_author and .week_start == $week and (.reviewers // [] | contains([$current_author])))] | 
        length
      )
    }
  ) |
  
  # Sort by date and author
  sort_by([.date, .author])
' "$PR_DIR"/*.json > "$OUTPUT_JSON"

# Convert JSON to CSV
echo "date,author,total_prs,merged_prs,open_prs,closed_prs,total_additions,total_deletions,total_changed_files,total_commits,avg_additions,avg_deletions,avg_changed_files,avg_commits,avg_time_to_merge_hours,avg_time_to_merge_days,prs_reviewed" > "$OUTPUT_CSV"

jq -r '.[] | [
  .date,
  .author,
  .total_prs,
  .merged_prs,
  .open_prs,
  .closed_prs,
  .total_additions,
  .total_deletions,
  .total_changed_files,
  .total_commits,
  .avg_additions,
  .avg_deletions,
  .avg_changed_files,
  .avg_commits,
  .avg_time_to_merge_hours,
  .avg_time_to_merge_days,
  .prs_reviewed
] | @csv' "$OUTPUT_JSON" >> "$OUTPUT_CSV"

# Get stats
RECORD_COUNT=$(jq 'length' "$OUTPUT_JSON")
AUTHOR_COUNT=$(jq '[.[].author] | unique | length' "$OUTPUT_JSON")
WEEK_COUNT=$(jq '[.[].date] | unique | length' "$OUTPUT_JSON")

echo ""
echo "✓ Metrics generated successfully!"
echo "  Records: $RECORD_COUNT (across $WEEK_COUNT weeks)"
echo "  Authors: $AUTHOR_COUNT"
echo "  Output [csv]: $OUTPUT_CSV"
echo "  Output [json]: $OUTPUT_JSON"
