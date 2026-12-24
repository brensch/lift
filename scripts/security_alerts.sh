#!/usr/bin/env bash
# Everything GitHub's security scans have open on this repo, worst first: what
# our own code is told off for, packages with known holes, leaked secrets
# (never their values). `make security`; docs/security.md.
set -euo pipefail

repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"

echo "── code ──"
gh api --paginate "repos/$repo/code-scanning/alerts?state=open&per_page=100" --jq '
	.[] | [(.rule.security_severity_level // .rule.severity // "note"), .tool.name, .rule.id,
	"\(.most_recent_instance.location.path):\(.most_recent_instance.location.start_line)", "#\(.number)"] | @tsv' |
	awk -F'\t' -v OFS='\t' '{
		rank = index("critical high     medium   error    low      warning  note", $1)
		print rank, $0
	}' | sort -n -k1,1 | cut -f2- | column -t -s $'\t'

echo "── packages ──"
gh api --paginate "repos/$repo/dependabot/alerts?state=open&per_page=100" --jq '
	.[] | [.security_advisory.severity, .dependency.package.name, .dependency.manifest_path,
	.security_advisory.summary, "#\(.number)"] | @tsv' | column -t -s $'\t'

echo "── secrets ──"
gh api --paginate "repos/$repo/secret-scanning/alerts?state=open&hide_secret=true&per_page=100" --jq '
	.[] | [.secret_type_display_name, .html_url] | @tsv' | column -t -s $'\t'
