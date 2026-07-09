# Targets

Target environments for Tortilla labs. Each target type provides SSH-accessible hosts for students to connect to via Guacamole.

## Available Target Types

### Container (`container/`)

Lightweight Docker container running Alpine Linux with SSH. Best for quick demos and basic Linux exercises.

| Pros | Cons |
|------|------|
| Fast startup (~5 seconds) | Single container only |
| Minimal resources | No systemd |
| Works everywhere Docker runs | Not suitable for infrastructure exercises |

### VM (`vm/`)

Full VirtualBox VMs running Debian 13. Best for realistic multi-node environments and exercises requiring real VMs.

| Pros | Cons |
|------|------|
| Real VMs with systemd | Requires VirtualBox |
| Multiple nodes with networking | More resources (~2GB RAM per VM) |
| Full OS features | Longer startup (~30 seconds per VM) |
| VM-to-VM communication | |

## Choosing a Target

| Use Case | Recommended |
|----------|-------------|
| Basic Linux commands | Container |
| File editing, scripting | Container |
| Quick demos | Container |
| Multi-node exercises | VM |
| Kubernetes labs | VM |
| Systemd/networking | VM |

## Quick Start

### Container Target (Default)

```bash
./run.sh up           # Start Tortilla with container SSH target
./run.sh down         # Stop all services
```

### VM Target

```bash
./run.sh vm-up        # Create VMs + start Tortilla + register with Guacamole
./run.sh vm-ssh 1     # SSH into VM 1
./run.sh vm-status    # Check VM status
./run.sh vm-clean     # Stop services, remove volumes, destroy VMs
```

### VM Configuration

```bash
# Customize VM count and resources
VM_COUNT=5 VM_MEMORY_MB=4096 ./run.sh vm-up
```

See [vm/README.md](vm/README.md) for full VM documentation.

## All Commands

```bash
./run.sh help         # Show all available commands
```

| Command | Description |
|---------|-------------|
| `up` | Start with container target |
| `down` | Stop services |
| `clean` | Stop and remove volumes |
| `vm-up` | Create VMs and start Tortilla |
| `vm-down` | Stop Tortilla (VMs keep running) |
| `vm-clean` | Stop services, remove volumes, destroy VMs |
| `vm-status` | Show VM status |
| `vm-ssh N` | SSH into VM N |
