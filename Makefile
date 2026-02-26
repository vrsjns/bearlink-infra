.PHONY: init plan apply destroy inventory deploy kubeconfig

# ── Terraform ──────────────────────────────────────────────────────────────────

init:
	cd terraform && terraform init

plan: init
	cd terraform && terraform plan

apply: init
	cd terraform && terraform apply -auto-approve
	$(MAKE) inventory

destroy:
	cd terraform && terraform destroy -auto-approve

# ── Ansible inventory ──────────────────────────────────────────────────────────

# Generates ansible/inventory/hosts.yml from Terraform output.
# Run after `make apply` or any time the server IP changes.
inventory:
	@IP=$$(cd terraform && terraform output -raw server_ip 2>/dev/null) && \
	printf 'all:\n  hosts:\n    bearlink:\n      ansible_host: %s\n      ansible_user: root\n' "$$IP" \
	  > ansible/inventory/hosts.yml && \
	echo "Inventory updated — server: $$IP"

# ── Ansible deploy ─────────────────────────────────────────────────────────────

# Full deploy: install k3s + deploy BearLink.
# Prompts for the Ansible Vault password (protects ansible/group_vars/vault.yml).
deploy:
	ansible-playbook \
	  -i ansible/inventory/hosts.yml \
	  ansible/site.yml \
	  --ask-vault-pass

# Re-deploy BearLink only (skip k3s installation).
redeploy:
	ansible-playbook \
	  -i ansible/inventory/hosts.yml \
	  ansible/site.yml \
	  --ask-vault-pass \
	  --tags bearlink

# ── Kubeconfig ────────────────────────────────────────────────────────────────

# Fetch the k3s kubeconfig from the server and save to ~/.kube/bearlink.yaml.
# After running: export KUBECONFIG=~/.kube/bearlink.yaml
kubeconfig:
	@IP=$$(cd terraform && terraform output -raw server_ip) && \
	scp -o StrictHostKeyChecking=no root@$$IP:/etc/rancher/k3s/k3s.yaml ~/.kube/bearlink.yaml && \
	sed -i "s|https://127.0.0.1:6443|https://$$IP:6443|" ~/.kube/bearlink.yaml && \
	chmod 600 ~/.kube/bearlink.yaml && \
	echo "Saved to ~/.kube/bearlink.yaml" && \
	echo "Run: export KUBECONFIG=~/.kube/bearlink.yaml"
