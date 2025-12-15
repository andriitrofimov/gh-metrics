.PHONY: help fetch-repos fetch-all fetch-repo metrics report clean clean-all

# Default organization
ORG := pixellot

# Default date (can be overridden: make fetch-all SINCE=2024-01-01)
SINCE := 2025-01-01

# Repositories file (optional)
REPOS_FILE :=

help:
	@echo "Pixellot PR Metrics - Available targets:"
	@echo ""
	@echo "  make fetch-repos [ORG=org-name] [SINCE=YYYY-MM-DD]"
	@echo "    Fetch list of all repositories and filter 'latest' by date"
	@echo "    ORG: Organization name (default: $(ORG))"
	@echo "    SINCE: Cutoff date for 'latest' repos (default: $(SINCE))"
	@echo ""
	@echo "  make fetch-all [SINCE=YYYY-MM-DD] [REPOS_FILE=path]"
	@echo "    Fetch PRs for all repositories in the organization"
	@echo "    SINCE: Start date for PRs (default: $(SINCE))"
	@echo "    REPOS_FILE: Optional file with specific repos to fetch"
	@echo ""
	@echo "  make fetch-repo REPO=owner/repo [SINCE=YYYY-MM-DD]"
	@echo "    Fetch PRs for a specific repository"
	@echo "    REPO: Repository in owner/repo format (required)"
	@echo "    SINCE: Start date for PRs (default: $(SINCE))"
	@echo ""
	@echo "  make metrics"
	@echo "    Generate author metrics from collected PR data"
	@echo ""
	@echo "  make report [SINCE=YYYY-MM-DD] [REPOS_FILE=path]"
	@echo "    Fetch PRs and generate metrics (single command)"
	@echo "    SINCE: Start date for PRs (default: $(SINCE))"
	@echo "    REPOS_FILE: Optional file with specific repos to fetch"
	@echo ""
	@echo "  make clean"
	@echo "    Remove all generated PR data files"
	@echo ""
	@echo "  make clean-all"
	@echo "    Remove all generated files (PR data and metrics)"
	@echo ""
	@echo "Examples:"
	@echo "  make fetch-repos"
	@echo "  make fetch-repos SINCE=2025-12-01"
	@echo "  make fetch-all SINCE=2025-01-01"
	@echo "  make fetch-all SINCE=2025-01-01 REPOS_FILE=repos.txt"
	@echo "  make fetch-repo REPO=pixellot/dashboard-backend SINCE=2025-01-01"
	@echo "  make metrics"
	@echo "  make report SINCE=2025-01-01 REPOS_FILE=repos.txt"

fetch-repos:
	@./scripts/fetch-repos.sh $(ORG) $(SINCE)

fetch-all:
	@if [ -n "$(REPOS_FILE)" ]; then \
		./scripts/fetch-org-prs.sh $(SINCE) $(REPOS_FILE); \
	else \
		./scripts/fetch-org-prs.sh $(SINCE); \
	fi

fetch-repo:
	@if [ -z "$(REPO)" ]; then \
		echo "Error: REPO parameter is required"; \
		echo "Usage: make fetch-repo REPO=owner/repo [SINCE=YYYY-MM-DD]"; \
		exit 1; \
	fi
	@./scripts/fetch-repo-prs.sh $(REPO) $(SINCE)

metrics:
	@./scripts/generate-author-metrics.sh

report:
	@echo "========================================="
	@echo "Generating PR Metrics Report"
	@echo "========================================="
	@echo ""
	@$(MAKE) fetch-all SINCE=$(SINCE) REPOS_FILE=$(REPOS_FILE)
	@echo ""
	@echo "========================================="
	@echo "Generating Metrics..."
	@echo "========================================="
	@$(MAKE) metrics
	@echo ""
	@echo "========================================="
	@echo "✓ Report Complete!"
	@echo "========================================="
	@echo "Metrics available at: output/metrics/author-metrics.csv"

clean:
	@echo "Removing all PR data files..."
	@rm -rf output/pr/*.json
	@echo "✓ Clean complete"

clean-all:
	@echo "Removing all generated files..."
	@rm -rf output/pr/*.json output/metrics/*.json output/metrics/*.csv
	@echo "✓ Clean complete"
