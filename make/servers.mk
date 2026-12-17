# The servers as code (deploy/servers). Ansible is pinned, in .tools.
ANSIBLE = .tools/ansible/bin/ansible-playbook
SERVERS = cd deploy/servers && ANSIBLE_PYTHON_INTERPRETER=/usr/bin/python3 $(CURDIR)/$(ANSIBLE) site.yml
SECRETS ?=

.PHONY: servers servers-check

$(ANSIBLE): deploy/servers/requirements.txt
	python3 -m venv .tools/ansible
	.tools/ansible/bin/pip install --quiet -r $<
	touch $@

servers-check: $(ANSIBLE) ## Show how the servers differ from deploy/servers; changes nothing
	$(SERVERS) --check --diff

servers: $(ANSIBLE) ## Make the servers match deploy/servers (SECRETS=<dir> also puts secrets in place)
	$(SERVERS) --diff $(if $(SECRETS),-e secrets_dir=$(abspath $(SECRETS)))
