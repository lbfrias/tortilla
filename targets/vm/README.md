# VM Targets for Tortilla

Automated provisioning of VirtualBox VMs as SSH targets for Tortilla labs. Ideal for multi-node exercises like Kubernetes cluster setup.

## Overview

This module creates headless Debian 13 VMs that serve as remote targets for Tortilla's browser-based SSH interface via Guacamole. VMs are provisioned with cloud-init and feature:

- **Customizable resources** - CPU, memory, disk size per VM
- **VM-to-VM networking** - Internal network for cluster communication
- **SSH access** - Both from host and via Guacamole web terminal
- **fastfetch branding** - Custom logo displays on login

### Architecture

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                           Host Machine                                           │
│                                                                                  │
│  ┌───────────────────────────────────────────────────────────────────────────┐   │
│  │                          VirtualBox                                       │   │
│  │                                                                           │   │
│  │   ┌────────────────────┐  ┌────────────────────┐  ┌────────────────────┐  │   │
│  │   │ tortilla-node-1    │  │ tortilla-node-2    │  │ tortilla-node-3    │  │   │
│  │   │   Debian 13        │  │   Debian 13        │  │   Debian 13        │  │   │
│  │   │  2 CPU / 2GB RAM   │  │  2 CPU / 2GB RAM   │  │  2 CPU / 2GB RAM   │  │   │
│  │   │                    │  │                    │  │                    │  │   │
│  │   │ NAT: 2210 → 22     │  │ NAT: 2211 → 22     │  │ NAT: 2212 → 22     │  │   │
│  │   │ IP: 192.168.100.11 │  │ IP: 192.168.100.12 │  │ IP: 192.168.100.13 │  │   │
│  │   └────────┬───────────┘  └────────┬───────────┘  └──────┬─────────────┘  │   │
│  │            │                       │                     │                │   │
│  │            └──────── Internal Network ───────────────────┘                │   │
│  │                    (tortilla-internal)                                    │   │
│  └───────────────────────────────────────────────────────────────────────────┘   │
│                                     │                                            │
│                              Port Forwarding                                     │
│                          (localhost:2210-2212)                                   │
│                                     │                                            │
│  ┌──────────────────────────────────┼──────────────────────────────┐             │
│  │             Tortilla (Docker)    │                              │             │
│  │                                  │                              │             │
│  │  ┌──────────┐    ┌───────────┐   │    ┌──────────────────────┐  │             │
│  │  │ Frontend │◄──►│ Guacamole │◄──┴───►│ host.docker.internal │  │             │
│  │  │  :3000   │    │   :8080   │        │     :2210-2212       │  │             │
│  │  └──────────┘    └───────────┘        └──────────────────────┘  │             │
│  └─────────────────────────────────────────────────────────────────┘             │
└──────────────────────────────────────────────────────────────────────────────────┘
```

### Network Design

Each VM has two network interfaces:

| Interface | Network | Purpose |
|-----------|---------|---------|
| enp0s8 | NAT + Port Forward | Host SSH access (localhost:221X → VM:22) |
| enp0s9 | Internal Network | VM-to-VM communication (192.168.100.X) |

This design works on all platforms, including **Apple Silicon Macs** where VirtualBox host-only networking has known issues.

## Prerequisites

| Requirement | Version | Notes |
|-------------|---------|-------|
| VirtualBox | 7.0+ | `VBoxManage` must be in PATH |
| bash | 4.0+ | Standard on Linux/macOS |
| curl | any | For downloading images |
| hdiutil (macOS) | built-in | For creating cloud-init ISOs |
| mkisofs/genisoimage (Linux) | any | For creating cloud-init ISOs |
| Disk space | ~5GB+ | Base image (~1.5GB) + VMs (~1.5GB each, grows dynamically) |

### Verify Prerequisites

```bash
VBoxManage --version     # Check VirtualBox
which curl               # Check curl
which hdiutil || which mkisofs  # Check ISO creation
```

## Quick Start

```bash
# From repository root
./run.sh vm-up        # Download image, create VMs, start Tortilla
./run.sh vm-status    # Check VM status
./run.sh vm-ssh 1     # SSH into VM 1
./run.sh vm-clean     # Stop services, remove volumes, destroy VMs
```

### What `vm-up` Does

1. Downloads Debian 13 cloud image (first run only, ~500MB)
2. Converts to VDI format
3. Creates configured number of VMs with cloud-init
4. Waits for SSH to become available
5. Starts Tortilla Docker services
6. Registers VMs with Guacamole

## Configuration

Override defaults via environment variables:

```bash
# Example: 5 VMs with custom credentials
VM_COUNT=5 SSH_USER=admin SSH_PASSWORD=secret ./run.sh vm-up
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `VM_COUNT` | `3` | Number of VMs to create |
| `VM_CPUS` | `2` | CPUs per VM |
| `VM_MEMORY_MB` | `2048` | Memory per VM (MB) |
| `VM_DISK_SIZE_MB` | `10240` | Max disk size per VM (10GB, grows dynamically) |
| `VM_NAME_PREFIX` | `tortilla-<arch>-node` | VM name prefix (arch = amd64/arm64) |
| `VM_SSH_PORT_START` | `2210` | Starting SSH port |
| `VM_INTERNAL_IP_PREFIX` | `192.168.100` | Internal network prefix |
| `SSH_USER` | `student` | Username for VM SSH access |
| `SSH_PASSWORD` | `student` | Password for VM SSH access |
| `WELCOME_MESSAGE` | `Welcome to Tortilla...` | Message shown on login |
| `LOGO_FILE` | *(none)* | Path to ASCII art logo file |

### Branding

Customize the login experience for your organization:

```bash
# Custom welcome message
WELCOME_MESSAGE="Welcome to My Company Labs" ./run.sh vm-up

# Custom logo (plain text file with ASCII art)
LOGO_FILE=./my-logo.txt ./run.sh vm-up

# Both
WELCOME_MESSAGE="Welcome to My Labs" LOGO_FILE=./logo.txt ./run.sh vm-up
```

### Disk Space

VM disks are **dynamically allocated** - they only consume actual used space:

| What You See | Actual Disk Usage |
|--------------|-------------------|
| 10GB per VM (configured max) | ~1.5GB per VM (initial) |
| 30GB total (3 VMs × 10GB) | ~4.5GB total |

Disks grow as data is written inside the VM.

## SSH Access

### From Host

```bash
ssh -p 2210 student@localhost  # VM 1
ssh -p 2211 student@localhost  # VM 2
ssh -p 2212 student@localhost  # VM 3
```

Or use the helper:

```bash
./run.sh vm-ssh 1   # SSH to VM 1
./run.sh vm-ssh 2   # SSH to VM 2
```

**Credentials:** `student` / `student` (override with `SSH_USER`/`SSH_PASSWORD` env vars)

### From Browser (Guacamole)

1. Open http://localhost:3000
2. Login: `student` / `student`
3. Select "Tortilla Node 1" (or 2, 3, etc.)

### VM-to-VM Communication

VMs can reach each other via the internal network:

```bash
# From inside VM 1:
ping 192.168.100.12   # Ping VM 2
ssh student@192.168.100.13   # SSH to VM 3
```

## Directory Structure

```
vm/                                   # In repository
├── config.sh                         # Configuration variables
├── README.md                         # This file
├── cloud-init/
│   ├── user-data.template            # Cloud-init config (users, packages, etc.)
│   └── meta-data.template            # Instance metadata
└── scripts/
    ├── download-image.sh             # Download & convert Debian image
    ├── create-vm.sh                  # Create single VM
    ├── create-vms.sh                 # Create all VMs
    ├── generate-cloud-init.sh        # Generate cloud-init ISO
    ├── wait-for-ssh.sh               # Wait for VM SSH availability
    ├── register-guacamole-connections.sh  # Register VMs in Guacamole
    └── teardown.sh                   # Destroy all VMs

~/.tortilla/vm/                       # On host (outside repo)
├── cache/                            # Downloaded images (~3GB each)
│   ├── debian-13-arm64.raw           # Original image
│   └── debian-13-arm64.vdi           # Converted VirtualBox image
└── output/                           # VM files (~1.5GB each)
    ├── tortilla-node-1/
    ├── tortilla-node-2/
    └── tortilla-node-3/
```

**Note:** VM images are stored in `~/.tortilla/vm/` (not in the repository) so the repo can be copied without large files. Override with `TORTILLA_HOME` environment variable.

## Customizing VMs

### Cloud-Init Configuration

Edit `cloud-init/user-data.template` to customize:

- Installed packages
- User configuration
- SSH settings
- Login branding (fastfetch)
- Network configuration

### Adding Packages

```yaml
packages:
  - fastfetch
  - vim
  - htop
  - your-package
```

### Custom Login Banner

The template includes fastfetch with a custom Tortilla logo. To change:

1. Create your ASCII art
2. Base64 encode it: `cat logo.txt | base64`
3. Replace the `content` in the logo write_files entry

**Logo Attribution:** The default Tortilla logo is based on [Taco icons created by Triberion - Flaticon](https://www.flaticon.com/free-icons/taco).

## Troubleshooting

### VM won't start

```bash
# Check VirtualBox
VBoxManage --version

# List existing VMs
VBoxManage list vms

# Check for conflicts
VBoxManage list runningvms
```

### SSH connection refused

VMs need ~30 seconds after boot for cloud-init to complete:

```bash
# Check VM status
./run.sh vm-status

# Manually test SSH
ssh -p 2210 -o ConnectTimeout=5 student@localhost
```

### Port conflicts

```bash
# Check if ports are in use
lsof -i :2210

# Use different port range
VM_SSH_PORT_START=3210 ./run.sh vm-up
```

### Guacamole can't connect

Verify Docker can reach the VMs:

```bash
# From inside a Docker container
docker run --rm alpine nc -zv host.docker.internal 2210
```

### Apple Silicon Notes

- Use NAT networking (default) - host-only networking has issues
- VirtualBox keyboard input in GUI mode may not work - use SSH instead
- VMs use `Debian_arm64` OS type with EFI firmware

## Development

### Testing Cloud-Init Changes

```bash
# Destroy and recreate a single VM
VBoxManage controlvm tortilla-node-1 poweroff 2>/dev/null
VBoxManage unregistervm tortilla-node-1 --delete 2>/dev/null
VM_COUNT=1 ./scripts/create-vms.sh
```

### Viewing Cloud-Init Logs

```bash
ssh -p 2210 student@localhost
sudo cat /var/log/cloud-init-output.log
```

### Force Re-download Image

```bash
rm -rf ~/.tortilla/vm/cache/*
./run.sh vm-up
```

### Custom Storage Location

```bash
# Store VM files in a different location
TORTILLA_HOME=/path/to/storage ./run.sh vm-up
```
