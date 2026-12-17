# Formatting and linting, every language. Thin wrappers over scripts/lint.sh,
# which is also exactly what CI runs — see docs/linting.md.
#
#   make fmt                  format everything in place
#   make lint-check           what CI enforces: format check + lint, all languages
#   make fmt LANGS="dart web" limit to some languages
#
# Languages: dart rust web python shell kotlin swift proto

.PHONY: tools fmt fmt-check lint lint-check

LANGS ?=

# Bun and the pinned formatters, linters and generators, in .tools/bin.
tools:
	scripts/install_tools.sh

fmt: tools
	scripts/lint.sh fmt $(LANGS)

fmt-check: tools
	scripts/lint.sh fmt-check $(LANGS)

lint: tools
	scripts/lint.sh lint $(LANGS)

# Run this before pushing. CI runs the same thing and fails on any finding.
lint-check: tools
	scripts/lint.sh check $(LANGS)
