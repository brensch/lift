# The servers as code (deploy/servers). Ansible is pinned, in .tools.
ANSIBLE = .tools/ansible/bin/ansible-playbook
SERVERS = cd deploy/servers && ANSIBLE_PYTHON_INTERPRETER=/usr/bin/python3 $(CURDIR)/$(ANSIBLE) site.yml
SECRETS ?=

.PHONY: servers servers-check signed-base land sign-deploy

$(ANSIBLE): deploy/servers/requirements.txt
	python3 -m venv .tools/ansible
	.tools/ansible/bin/pip install --quiet -r $<
	touch $@

servers-check: $(ANSIBLE) ## Show how the servers differ from deploy/servers; changes nothing
	$(SERVERS) --check --diff

# Only what is signed, or a branch of it, sets up the servers: main could hold
# something the owner never saw.
servers: $(ANSIBLE) signed-base ## Make the servers match deploy/servers (SECRETS=<dir> also puts secrets in place)
	$(SERVERS) --diff $(if $(SECRETS),-e secrets_dir=$(abspath $(SECRETS)))

signed-base:
	@git fetch -q origin main
	@scripts/release_signing.sh check "$$(git merge-base HEAD origin/main)"

land: ## Merge a green pull request checked out here, and sign it for production (PR=<number>)
	@scripts/release_signing.sh land "$(PR)"

sign-deploy: ## Look at what main has unsigned, and sign it (REF=<commit>, default origin/main)
	@git fetch -q origin main
	@scripts/release_signing.sh sign "$(or $(REF),origin/main)"
