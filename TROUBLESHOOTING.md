# Troubleshooting

This document records technical issues encountered during the development of the Ansible Nginx Deployment project, along with their causes, diagnostic steps, and solutions.

The purpose is to document practical troubleshooting experience and make the environment easier to reproduce.

## 1. Terraform Provider Naming Error

**Problem:**

Terraform initially reported that it could not find the expected `hashicorp/virtualbox` provider.

**Cause:**

The local provider name in the Terraform configuration did not match the prefix used by the resource type.

The resource was defined as:

```hcl
resource "virtualbox_vm" "ansible_nginx" {
}
```

However, the provider was initially declared using the local name `vbox`.

**Solution:**

The local provider name was changed to `virtualbox`, while keeping the actual provider source unchanged:

```hcl
terraform {
  required_providers {
    virtualbox = {
      source  = "eran132/vbox"
      version = "2.1.1"
    }
  }
}

provider "virtualbox" {}
```

After the correction, `terraform init` and `terraform validate` completed successfully.

## 2. Cloud-init Seed ISO Was Not Attached Automatically

**Problem:**

After Terraform created the virtual machine, the Cloud-init seed ISO was not visible in the VM's optical storage devices.

The Terraform state showed the configured ISO path, but `VBoxManage showvminfo` did not show the ISO as attached.

**Cause:**

The configured `optical_disks` value was present in Terraform state, but the ISO had not actually been attached to the virtual machine.

**Solution:**

The VM was powered off, and the seed ISO was attached manually using VirtualBox:

```bash
VBoxManage storageattach "ansible-nginx-server" \
  --storagectl "IDE" \
  --port 1 \
  --device 0 \
  --type dvddrive \
  --medium "$PWD/images/seed.iso"
```

The VM was then started again.

**Verification:**

The optical disk appeared in the VM storage configuration. Cloud-init successfully detected the NoCloud data source:

```text
DataSourceNoCloud [seed=/dev/sr0]
status: done
errors: []
```

This confirmed that the cloud-init configuration was successfully processed.

## 3. SSH Host Key Identification Changed

**Problem:**

The first SSH connection to the new virtual machine produced a warning:

```text
WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!
```

**Cause:**

An older SSH host key was already stored in the local `known_hosts` file for `[127.0.0.1]:2222`.

The port forwarding configuration now directed this address and port to the newly created virtual machine, whose SSH host key was different.

**Solution:**

The new host fingerprint was checked against the fingerprint displayed by SSH. After verifying that it matched the intended VM, the old entry was removed:

```bash
ssh-keygen -R "[127.0.0.1]:2222"
```

The SSH connection was then established successfully, and the new host key was accepted.

## 4. Terraform Plan Reports Existing Network Settings as Changes

**Problem:**

Terraform continued to propose an in-place update for the network adapter, even though the network configuration and port forwarding rules were already present in VirtualBox.

The plan reported additions for:

- Network adapter device: `IntelPro1000MTServer`
- SSH port forwarding: host port `2222` to guest port `22`
- HTTP port forwarding: host port `8080` to guest port `80`

**Investigation:**

The actual VirtualBox configuration was checked using:

```bash
VBoxManage showvminfo "ansible-nginx-server"
```

The output confirmed that the NAT adapter and both port forwarding rules existed.

However, `terraform state show` did not show the corresponding network adapter device and port forwarding values.

**Current Status:**

The configuration and the actual VirtualBox settings are present, but Terraform continues to report differences during planning.

This appears to be a state refresh or provider behavior discrepancy. Its exact cause has not yet been confirmed.

No additional `terraform apply` was performed solely to remove these reported differences.

Further investigation may be required to determine whether this behavior is related to the provider implementation or its state refresh mechanism.

## 5. Git Repository Permission Issue

**Problem:**

The Git repository directory became owned by the root user after running `sudo git init`.

This caused file ownership and permission issues when using Git as the normal macOS user.

**Solution:**

Ownership of the project directory was restored to the current user:

```bash
sudo chown -R "$(id -un):$(id -gn)" .
```

Afterward, Git commands could be executed normally without using `sudo`.

## 6. Ansible Handler Execution and Notification Issues

### Issue 1: Handler Block Was Not Executed as Expected

**Issue:**

During the initial implementation, validation and reload operations were grouped inside a block-based handler structure. The playbook did not recognize or execute the intended handler operations as expected when notified by the Nginx configuration task.

**Resolution:**

The block-based structure was replaced with two independent handlers, each having its own name and task definition:

1. `Validate Nginx Configuration`
2. `Reload Nginx`

The configuration template task was then configured to notify both handlers directly and in the required order.

### Issue 2: Reload Handler Was Not Triggered

**Issue:**

An initial attempt was made to trigger the reload handler by notifying it from the validation handler.

However, the validation handler used `changed_when: false` because running `nginx -t` only checks the configuration and does not modify the system.

**Root Cause:**

Ansible only triggers a notification from a handler when that handler reports a change. Since the validation handler always reports `ok`, it did not notify the reload handler.

**Resolution:**

Both handlers were configured to be notified directly by the Nginx configuration template task:

1. Validate Nginx configuration using `nginx -t`.
2. Reload Nginx only after successful validation.

The final implementation uses two independent handlers:

- `Validate Nginx Configuration`
- `Reload Nginx`

**Verification:**

The corrected implementation was tested successfully:

- When the Nginx configuration changed, validation ran first, followed by reload.
- When no relevant changes occurred, neither handler was executed.
- When the playbook was executed again without configuration changes, it completed with `changed=0`.

This approach ensures configuration validation before reload and prevents unnecessary service reloads.
