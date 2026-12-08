# Ansible Nginx Deployment

An Infrastructure as Code project that provisions an Ubuntu Server virtual machine using Terraform and deploys a configurable Nginx web server using Ansible.

The project demonstrates automated infrastructure provisioning, configuration management, reusable Ansible roles, Jinja2 templates, handler-based service management, configuration validation, and idempotent deployments.

**GitHub Repository:**
https://github.com/atefehsaeedian/ansible-nginx-deployment

---

## 1. Project Overview

The goal of this project is to provide a repeatable way to provision a Linux host and install and configure an Nginx web server without manually configuring the application server.

The solution is divided into two main stages:

1. **Infrastructure Provisioning:** Terraform creates an Ubuntu Server virtual machine in VirtualBox.
2. **Configuration Management:** Ansible connects to the virtual machine over SSH and installs and configures Nginx.

The Ansible implementation includes:

- YAML-based inventory.
- A playbook for orchestrating deployment.
- A reusable Nginx role.
- Jinja2 templates for the welcome page and Nginx site configuration.
- Configurable listening port and welcome message.
- Handlers for configuration validation and Nginx reload.
- Idempotent tasks using Ansible modules.

## 2. Architecture

### Infrastructure Architecture

| Component | Role |
|---|---|
| macOS (Intel) | Control Node |
| VirtualBox | Hypervisor |
| Terraform | Infrastructure provisioning |
| Ubuntu Server 24.04 LTS | Managed Node |
| Ansible | Configuration management |
| Nginx | Web server |

### Network Configuration

The virtual machine uses a NAT network adapter with port forwarding:

| Service | Host Address | Guest Address |
|---|---|---|
| SSH | 127.0.0.1:2222 | 127.0.0.1:22 |
| HTTP | 127.0.0.1:8080 | 127.0.0.1:80 |

Ansible connects to the managed node through SSH using the forwarded port.

The Nginx service listens on port 80 by default. Port 8080 on the host is forwarded to port 80 inside the virtual machine.

### Deployment Flow

1. Terraform provisions the Ubuntu virtual machine.
2. Cloud-init creates the Ansible user and configures SSH access.
3. Ansible connects to the managed node.
4. Ansible installs Nginx using the APT package manager.
5. Ansible ensures the Nginx service is enabled and running.
6. Jinja2 templates deploy the welcome page and Nginx site configuration.
7. When the Nginx configuration changes, Ansible validates it using `nginx -t`.
8. Nginx is reloaded only after successful validation.

## 3. Project Structure

```text
Ansible-Nginx-Deployment/
│
├── ansible/
│   ├── inventory/
│   │   └── hosts.yml
│   │
│   ├── playbooks/
│   │   └── site.yml
│   │
│   └── roles/
│       └── nginx/
│           ├── defaults/
│           │   └── main.yml
│           │
│           ├── handlers/
│           │   └── main.yml
│           │
│           ├── tasks/
│           │   └── main.yml
│           │
│           └── templates/
│               ├── default.conf.j2
│               └── index.html.j2
│
├── terraform/
│   ├── cloud-init/
│   │   ├── user-data
│   │   └── meta-data
│   │
│   ├── images/
│   │   ├── ubuntu-24.04-server-cloudimg-amd64.ova
│   │   └── seed.iso
│   │
│   ├── main.tf
│   ├── versions.tf
│   └── .terraform.lock.hcl
│
├── evidence/
│   ├── 01-ansible-run-validation-1.png
│   ├── 01-ansible-run-validation-2.png
│   ├── 03-nginx-config-test.png
│   ├── 04-nginx-http-response.png
│   ├── 05-ansible-idempotency.png
│   └── 06-ansible-lint.png
│
├── ansible.cfg
├── .gitignore
├── TROUBLESHOOTING.md
└── README.md
```

**Note:** Generated infrastructure files, Terraform state files, and downloaded VM images are excluded from Git where applicable. The OVA image and Cloud-init seed ISO must be prepared locally before provisioning.

## 4. Requirements and Prerequisites

### Control Node

The project was developed and tested using the following environment:

| Component | Tested Version |
|---|---|
| Operating System | macOS 26.7.3 (Intel x86_64) |
| Terraform | 1.16.5 |
| VirtualBox | 7.2.16r174877 |
| Ansible Core | 2.22.0 |
| Python | 3.15.2 |
| Git | 2.53.0 |
| Ansible Lint | 26.11.1 |

### Managed Node

| Component | Tested Version |
|---|---|
| Operating System | Ubuntu Server 24.04.5 LTS |
| Architecture | AMD64 |
| Python | 3.12.3 |
| Nginx | 1.24.0 |

### Required Tools

Install the following tools on the Control Node:

- VirtualBox
- Terraform
- Python
- Ansible Core
- OpenSSH
- Git

Install `ansible-lint` for code quality validation:

```bash
pipx install ansible-lint
```

Verify the installations:

```bash
terraform version
VBoxManage --version
ansible --version
ansible-lint --version
ssh -V
```

## 5. Infrastructure Provisioning with Terraform

### 5.1 Clone the Repository

```bash
git clone git@github.com:atefehsaeedian/ansible-nginx-deployment.git

cd ansible-nginx-deployment
```

HTTPS can also be used instead of SSH:

```bash
git clone https://github.com/atefehsaeedian/ansible-nginx-deployment.git
```

### 5.2 Prepare the Ubuntu Server Image

Download the official Ubuntu Server 24.04 cloud image from Canonical:

[Ubuntu 24.04 Server Cloud Image](https://cloud-images.ubuntu.com/releases/server/24.04/release/ubuntu-24.04-server-cloudimg-amd64.ova)

Place the downloaded OVA file in:

```text
terraform/images/
```

The expected filename is:

```text
ubuntu-24.04-server-cloudimg-amd64.ova
```

Verify its SHA256 checksum against Canonical's official checksum file:

```bash
cd terraform/images

curl -fLO https://cloud-images.ubuntu.com/releases/server/24.04/release/SHA256SUMS

grep 'ubuntu-24.04-server-cloudimg-amd64.ova' SHA256SUMS | shasum -a 256 -c -
```

Return to the Terraform directory:

```bash
cd ..
```

### 5.3 Prepare Cloud-init

Cloud-init is used to configure the initial VM user and SSH access during the first boot.

The following files are provided:

- `cloud-init/user-data`
- `cloud-init/meta-data`

The `user-data` file defines:

- VM hostname.
- Ansible user.
- Sudo privileges.
- SSH public key authentication.
- Password authentication disabled.
- Root login disabled.

Before provisioning a new environment, replace the example SSH public key in `cloud-init/user-data` with the public key corresponding to the private key configured in the Ansible inventory.

The private key must remain on the Control Node and must not be committed to Git.

Generate a dedicated SSH key if needed:

```bash
ssh-keygen -t ed25519 \
  -f ~/.ssh/ansible-nginx-server \
  -C ansible-nginx-deployment
```

Use the contents of `~/.ssh/ansible-nginx-server.pub` as the Cloud-init authorized key.

### 5.4 Generate the Cloud-init Seed ISO

Cloud-init NoCloud requires a seed ISO containing the `user-data` and `meta-data` files.

From the `terraform` directory, generate the ISO:

```bash
hdiutil makehybrid \
  -o images/seed.iso \
  -hfs \
  -joliet \
  -iso \
  -default-volume-name cidata \
  cloud-init
```

The ISO must use the volume label `cidata`.

The resulting file should be available at:

```text
terraform/images/seed.iso
```

### 5.5 Initialize and Validate Terraform

From the repository root:

```bash
cd terraform

terraform init

terraform fmt -check

terraform validate

terraform plan
```

These commands:

- Initialize the VirtualBox provider.
- Check Terraform formatting.
- Validate the Terraform configuration.
- Display the proposed infrastructure changes.

### 5.6 Provision the Virtual Machine

For a fresh deployment with a new Terraform state:

```bash
terraform apply
```

Review the proposed changes and confirm when prompted.

The VM is provisioned with the following configuration:

| Setting | Value |
|---|---|
| VM Name | ansible-nginx-server |
| OS | Ubuntu Server 24.04 LTS |
| CPU | 2 vCPUs |
| Memory | 2 GiB |
| Disk | 10 GiB |
| Network | NAT |
| SSH Forwarding | Host 2222 → Guest 22 |
| HTTP Forwarding | Host 8080 → Guest 80 |

### 5.7 Verify Cloud-init ISO Attachment

The VirtualBox provider may not automatically attach the Cloud-init seed ISO in this environment.

Check the VM configuration:

```bash
VBoxManage showvminfo "ansible-nginx-server"
```

If the seed ISO is not attached, power off the VM and attach it manually:

```bash
VBoxManage controlvm "ansible-nginx-server" acpipowerbutton
```

After the VM is powered off, run the following command from the `terraform` directory:

```bash
VBoxManage storageattach "ansible-nginx-server" \
  --storagectl "IDE" \
  --port 1 \
  --device 0 \
  --type dvddrive \
  --medium "$PWD/images/seed.iso"
```

Start the VM:

```bash
VBoxManage startvm "ansible-nginx-server" --type headless
```

Allow cloud-init to complete its initial configuration before attempting SSH access.

### 5.8 Verify SSH Connectivity

The Ansible inventory uses the following connection details:

- Host: `127.0.0.1`
- Port: `2222`
- User: `ansible`
- Private key: `~/.ssh/ansible-nginx-server`

Test the connection:

```bash
ssh -i ~/.ssh/ansible-nginx-server \
  -p 2222 \
  ansible@127.0.0.1
```

Verify the managed node:

```bash
hostname
whoami
python3 --version
sudo -n whoami
```

Expected values include:

```text
ansible-nginx-server
ansible
Python 3.12.3
root
```

Return to the repository root before running Ansible.

## 6. Ansible Configuration

### 6.1 Ansible Configuration

The repository contains an `ansible.cfg` file:

```ini
[defaults]
roles_path = ./ansible/roles
```

This configuration tells Ansible where to find the reusable roles.

### 6.2 Inventory

The inventory is defined in YAML format:

`ansible/inventory/hosts.yml`

It specifies the managed host, SSH connection details, privilege escalation, and Python interpreter.

The inventory uses:

```yaml
all:
  children:
    web:
      hosts:
        ansible-nginx-server:
          ansible_host: 127.0.0.1
          ansible_port: 2222
          ansible_user: ansible
          ansible_ssh_private_key_file: ~/.ssh/ansible-nginx-server
          ansible_become: true
          ansible_python_interpreter: /usr/bin/python3.12
```

Validate the inventory:

```bash
ansible-inventory -i ansible/inventory/hosts.yml --list

ansible-inventory -i ansible/inventory/hosts.yml --graph
```

### 6.3 Test Ansible Connectivity

```bash
ansible -i ansible/inventory/hosts.yml web -m ansible.builtin.ping
```

Expected result:

```text
ansible-nginx-server | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

### 6.4 Playbook

The main playbook is:

`ansible/playbooks/site.yml`

It targets the `web` inventory group, enables privilege escalation, and applies the reusable `nginx` role.

### 6.5 Reusable Nginx Role

The Nginx role is organized into the following directories:

| Directory | Responsibility |
|---|---|
| defaults | Default configuration variables |
| tasks | Installation and configuration tasks |
| handlers | Configuration validation and service reload |
| templates | Jinja2 templates |

#### Tasks

The role uses Ansible modules to:

- Install Nginx using `ansible.builtin.apt`.
- Ensure the service is enabled and running using `ansible.builtin.service`.
- Deploy the custom welcome page using `ansible.builtin.template`.
- Deploy the Nginx site configuration using `ansible.builtin.template`.

#### Templates

Two Jinja2 templates are used:

- `index.html.j2`: Generates the custom welcome page.
- `default.conf.j2`: Generates the Nginx site configuration.

#### Handlers

The Nginx configuration task notifies two handlers:

1. `Validate Nginx Configuration`
2. `Reload Nginx`

The validation handler runs:

```bash
nginx -t
```

It uses `changed_when: false` because configuration testing does not change the system state.

The reload handler uses the Ansible service module to reload Nginx.

Both handlers are notified directly by the configuration template task. This ensures validation runs before reload and prevents unnecessary service reloads.

## 7. Configuration Variables

The role defines its default variables in:

`ansible/roles/nginx/defaults/main.yml`

```yaml
nginx_port: 80

nginx_welcome_message: "Welcome to my Ansible-managed Nginx server!"
```

| Variable | Default Value | Description |
|---|---|---|
| `nginx_port` | `80` | Nginx listening port |
| `nginx_welcome_message` | `Welcome to my Ansible-managed Nginx server!` | Welcome message displayed on the web page |

Both variables can be overridden at runtime using Ansible extra variables.

## 8. Deploy Nginx

From the repository root, execute:

```bash
ansible-playbook \
  -i ansible/inventory/hosts.yml \
  ansible/playbooks/site.yml
```

The playbook performs the following operations:

1. Gathers managed node facts.
2. Installs Nginx if it is not already installed.
3. Ensures Nginx is enabled and running.
4. Deploys the custom HTML welcome page.
5. Deploys the Nginx site configuration.
6. Validates the configuration and reloads Nginx when the configuration changes.

A successful deployment should complete without unreachable hosts or failed tasks.

## 9. Customization and Variable Override

The listening port and welcome message can be changed without modifying the role's default variable files.

Example:

```bash
ansible-playbook \
  -i ansible/inventory/hosts.yml \
  ansible/playbooks/site.yml \
  -e '{"nginx_port": 8081, "nginx_welcome_message": "Welcome to the Ansible override test!"}'
```

This changes the Nginx listening port to `8081` and updates the welcome message.

To test the custom port directly from the managed node:

```bash
ssh nginx-lab 'curl -i http://127.0.0.1:8081'
```

**Network note:** The default VirtualBox HTTP forwarding rule maps host port 8080 to guest port 80. It does not automatically forward host port 8081 to guest port 8081. The override test above checks the custom port from inside the managed node.

To restore the default configuration, execute the playbook without extra variables:

```bash
ansible-playbook \
  -i ansible/inventory/hosts.yml \
  ansible/playbooks/site.yml
```

The default port and welcome message will be restored.

## 10. Validation and Testing

The implementation was validated using the following tests.

### 10.1 Ansible Syntax Check

```bash
ansible-playbook \
  -i ansible/inventory/hosts.yml \
  --syntax-check \
  ansible/playbooks/site.yml
```

### 10.2 Nginx Configuration Test

Run the following command on the managed node:

```bash
sudo nginx -t
```

Expected output:

```text
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

### 10.3 HTTP Response Test

From the Control Node:

```bash
curl -i http://127.0.0.1:8080
```

Expected response:

```text
HTTP/1.1 200 OK
```

The returned HTML should contain:

```html
<h1>Welcome to my Ansible-managed Nginx server!</h1>
```

### 10.4 Idempotency Test

Run the playbook a second time without changing any configuration:

```bash
ansible-playbook \
  -i ansible/inventory/hosts.yml \
  ansible/playbooks/site.yml
```

Expected result:

```text
PLAY RECAP
ansible-nginx-server : ok=5 changed=0 unreachable=0 failed=0
```

A `changed=0` result confirms that the managed node is already in the desired state and no unnecessary changes were made.

### 10.5 Variable Override Test

The deployment was tested with an overridden listening port and welcome message.

The custom configuration was successfully applied, and the original defaults were restored by running the playbook without extra variables.

### 10.6 Handler Execution Test

The handler execution order was verified:

1. Configuration template changes triggered the validation handler.
2. The validation handler successfully executed `nginx -t`.
3. The reload handler ran after successful validation.
4. No handlers ran during an idempotent execution with no configuration changes.

## 11. Ansible Lint

The project was checked using `ansible-lint`:

```bash
ansible-lint ansible/playbooks/site.yml
```

Validation result:

```text
Passed: 0 failure(s), 0 warning(s) in 4 files processed of 4 encountered.
Last profile that met the validation criteria was 'production'.
```

The project passed the Ansible Lint validation without rule failures or lint warnings.

Some environment-level deprecation messages were observed from Ansible callback plugins and the SSH/Cryptography dependency. These did not result in Ansible Lint rule failures or warnings.

## 12. Evidence

The `evidence/` directory contains screenshots documenting the implementation and validation results.

| Evidence | Description |
|---|---|
| `01-ansible-run-validation-1.png` | Successful Ansible deployment output |
| `01-ansible-run-validation-2.png` | Ansible handler execution and deployment result |
| `03-nginx-config-test.png` | Successful Nginx configuration validation using `nginx -t` |
| `04-nginx-http-response.png` | Successful HTTP response using `curl -i` |
| `05-ansible-idempotency.png` | Idempotency test showing `changed=0` |
| `06-ansible-lint.png` | Successful Ansible Lint validation |

## 13. Assumptions and Limitations

### Assumptions

- The Control Node has Terraform, VirtualBox, Ansible, Python, and SSH installed.
- The Ubuntu Server OVA image is available locally.
- The Cloud-init seed ISO is generated before the first VM boot.
- SSH public key authentication is configured for the `ansible` user.
- The managed node has network connectivity to the Ubuntu package repositories during installation.
- The `ansible` user has passwordless sudo privileges.
- The default Nginx listening port is 80.

### Limitations

- The infrastructure provisioning currently targets VirtualBox and the specified Ubuntu Server image.
- The provided inventory uses a local NAT port-forwarding configuration and is intended for this lab environment.
- The default HTTP port-forwarding rule maps host port 8080 to guest port 80. Custom listening ports require an additional forwarding rule if they need to be accessed from outside the guest.
- The Cloud-init seed ISO may require manual attachment if the VirtualBox provider does not attach it automatically.
- The Terraform state file and generated infrastructure images are not included in the repository.

## 14. Troubleshooting

During implementation, several infrastructure and Ansible issues were encountered and resolved.

The `TROUBLESHOOTING.md` file documents the issues, root causes, and resolutions, including:

- Terraform provider configuration.
- Cloud-init seed ISO attachment.
- SSH host key changes.
- Terraform network configuration drift.
- Git repository permissions.
- Ansible handler block and notification issues.

Refer to [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for detailed troubleshooting notes.

## 15. Optional Validation

The project includes an Ansible Lint validation step.

No CI pipeline was added because the focus of this implementation was the required infrastructure provisioning and Ansible-based Nginx deployment.

---

## 16. Project Summary

This project demonstrates an end-to-end Infrastructure as Code workflow:

- Terraform-based virtual machine provisioning.
- Cloud-init-based initial server configuration.
- SSH-based Ansible connectivity.
- Reusable Ansible role design.
- Jinja2-based configuration management.
- Handler-based configuration validation and service reload.
- Configurable deployment variables.
- Idempotent execution.
- Successful HTTP and Nginx configuration validation.
- Ansible Lint validation.

The result is a repeatable Nginx deployment solution with documented infrastructure setup, configuration management, testing, and troubleshooting.

---

## 17. Author

**Atefeh Saeedian**

Junior DevOps Engineer

GitHub: [@atefehsaeedian](https://github.com/atefehsaeedian)
