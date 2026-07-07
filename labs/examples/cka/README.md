# CKA Bootcamp Labs

Lab pack for Certified Kubernetes Administrator (CKA) training, covering Linux fundamentals, cluster operations, and workload management.

## Labs Included

| Lab | Description | Validation |
|-----|-------------|------------|
| Linux Basics | File/directory operations, permissions | Real (SSH) |
| Cluster Basics | kubectl, cluster info, nodes | Mock |
| Workloads and Scheduling | Pod creation and management | Mock |

## Prerequisites

- **test-ssh container**: Required for Linux Basics lab (real validation)
- **kubectl**: Required for Kubernetes labs (cluster access needed)
- **Kubernetes cluster**: For cluster and workload labs

## Activation

Set the `VITE_LABS_URL` environment variable to load this lab pack:

```bash
# Option 1: Using environment variable directly
VITE_LABS_URL=/labs/cka/labs.json docker compose up -d

# Option 2: Add to .env file
echo "VITE_LABS_URL=/labs/cka/labs.json" >> frontend/.env

# Option 3: For development
cd frontend && VITE_LABS_URL=/labs/cka/labs.json npm run dev
```

## Lab Details

### Linux Basics (Real Validation)

These tasks validate against the actual SSH container:

1. **Create Directory** - `mkdir ~/lab-work`
2. **Create File** - Create `hello.txt` with "Hello World"
3. **Set Permissions** - `chmod 755` on the file

### Cluster Basics (Mock Validation)

Introduces `kubectl` commands:

1. **Verify kubectl** - `kubectl version --client`
2. **Cluster Info** - `kubectl cluster-info`
3. **List Nodes** - `kubectl get nodes`

### Workloads and Scheduling (Mock Validation)

Creates Kubernetes workloads:

1. **Create Pod** - `kubectl run nginx-pod --image=nginx`

## Customization

To modify these labs:

1. Edit `labs.json` in this directory
2. Copy to `frontend/public/labs/cka/labs.json`
3. Restart the frontend to pick up changes

## Converting to Real Validation

To enable real validation for Kubernetes labs:

1. Ensure kubectl is available in the test-ssh container
2. Configure kubeconfig for the student user
3. Change `useRealValidation` to `true` in labs.json
