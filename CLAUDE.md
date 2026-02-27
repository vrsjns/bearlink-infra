# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo does

Provisions a single-node [k3s](https://k3s.io) cluster on Hetzner Cloud and deploys the full BearLink URL-shortener stack. Terraform creates the VPS/firewall/SSH key; Ansible installs k3s and deploys via Kubernetes manifests from the separate [bearlink](https://github.com/vrsjns/bearlink) app repo.

## Key commands

```bash
make init       # terraform init
make plan       # terraform plan
make apply      # terraform apply + regenerate ansible/inventory/hosts.yml
make destroy    # destroy all Hetzner resources

make deploy     # full Ansible run: install k3s + deploy BearLink (prompts for vault password)
make redeploy   # Ansible run scoped to --tags bearlink only (skip k3s install)
make kubeconfig # fetch k3s kubeconfig → ~/.kube/bearlink.yaml
make inventory  # regenerate ansible/inventory/hosts.yml from terraform output
```

After `make kubeconfig`, use:
```bash
export KUBECONFIG=~/.kube/bearlink.yaml
kubectl get pods -n bearlink
```

## First-time setup (files that must exist but are gitignored)

| File | Source |
|---|---|
| `terraform/terraform.tfvars` | Copy from `.example`, set `hcloud_token` |
| `ansible/group_vars/vault.yml` | Copy from `.example`, fill secrets, run `ansible-vault encrypt ansible/group_vars/vault.yml` |
| `ansible/inventory/hosts.yml` | Generated automatically by `make apply` or `make inventory` |

## Architecture

The deployment is a two-phase pipeline:

1. **Terraform** (`terraform/`) — provisions Hetzner infrastructure: SSH key upload, firewall (ports 22/80/443/6443), and a CX22 Ubuntu 24.04 server. Outputs the server IP used by `make inventory`.

2. **Ansible** (`ansible/`) — runs `site.yml` which applies two tagged roles sequentially:
   - `k3s` role: installs k3s via the official install script, waits for the node to reach `Ready`, and exports `KUBECONFIG` in root's `.bashrc`.
   - `bearlink` role: clones `github.com/vrsjns/bearlink` to `/opt/bearlink`, creates the `bearlink` namespace, creates a GHCR image pull secret, creates the `bearlink-secrets` Kubernetes Secret from vault variables, then runs `kubectl apply -k /opt/bearlink/k8s/` (Kustomize). The `k8s/secrets.yaml` in the app repo is intentionally excluded from Kustomize resources — secrets are created imperatively from vault values.

## Secrets model

- All secrets live in `ansible/group_vars/vault.yml` (gitignored), encrypted with Ansible Vault.
- `vault.yml.example` documents the required keys.
- Vault variables are passed to `kubectl create secret` with `--dry-run=client -o yaml | kubectl apply -f -` (idempotent). Tasks that handle secrets set `no_log: true`.
- `terraform.tfvars` (gitignored) holds the Hetzner API token. Never commit either secrets file.

## Conventions

- Ansible Vault password is always prompted interactively (`--ask-vault-pass`) — no password file is used.
- The inventory (`ansible/inventory/hosts.yml`) is always generated from Terraform output, never edited manually.
- Manifests in the app repo are applied with `kubectl apply -k` (Kustomize) in a single step; the Kustomize overlay rewrites image names to `ghcr.io/vrsjns/*`.
- `k3s_api_allowed_ips` defaults to `0.0.0.0/0` — lock this down to your IP in `terraform.tfvars` for production.
