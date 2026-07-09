# Branding

This directory is for organization-specific branding configurations.

## Structure

```
branding/
├── README.md           # This file
├── sample/             # Template for new branding
│   ├── config.env              # Branding variables (APP_NAME, PRIMARY_COLOR, etc.)
│   ├── docker-compose.yml      # Extends base compose (container target)
│   ├── docker-compose.vm.yml   # Extends VM compose (VM target)
│   ├── logo.txt                # ASCII logo for terminal (container/VM)
│   ├── README.md
│   └── public/
│       ├── images/             # Your logos
│       └── fonts/              # Custom fonts (optional)
└── <your-company>/     # Your branded config (gitignored)
```

## Quick Start

List available brands:
```bash
./run.sh brand-list
```

Run with branding:
```bash
# Container target
./run.sh up --brand sample
./run.sh down --brand sample

# VM target
./run.sh vm-up --brand sample
./run.sh vm-down --brand sample
```

## Creating Custom Branding

1. Copy the sample template:
   ```bash
   cp -r branding/sample branding/my-company
   ```

2. Edit `config.env` with your branding variables:
   ```bash
   # config.env
   APP_NAME=My Training Lab
   ORG_NAME=My Company
   PRIMARY_COLOR=#FF6200
   LOGO_URL=/images/my-logo.svg
   LOGO_WHITE_URL=/images/my-logo-white.svg
   ```

3. Add your logo files to `public/images/`

4. (Optional) Customize `logo.txt` for terminal ASCII art displayed on SSH login

5. Run your branded version:
   ```bash
   ./run.sh up --brand my-company
   ```

## Branding Folder Contents

| File | Purpose |
|------|---------|
| `config.env` | All branding variables (APP_NAME, PRIMARY_COLOR, etc.) |
| `docker-compose.yml` | Extends base compose for container target |
| `docker-compose.vm.yml` | Extends VM compose for VM target |
| `logo.txt` | ASCII logo shown in SSH terminal for container/VM targets |
| `public/images/` | Logo files (SVG, PNG) |
| `public/fonts/` | Custom font files (optional) |

### Why Two Compose Files?

| File | Target | test-ssh container | Use case |
|------|--------|-------------------|----------|
| `docker-compose.yml` | Container | ✅ Included | Single-node labs |
| `docker-compose.vm.yml` | VMs | ❌ Excluded | Multi-node labs (K8s, etc.) |

Both files share the same frontend branding (colors, logos, mounts). The VM version excludes the test-ssh container because VirtualBox VMs replace it.

## How It Works

The branded compose files use Docker Compose's `include` and `extends` features to inherit from the base configuration:

```yaml
# branding/my-company/docker-compose.yml
include:
  - ../../docker-compose.yml

services:
  frontend:
    extends:
      service: frontend
    env_file:
      - config.env
    volumes:
      - ./public:/app/public:ro
```

This approach:
- Inherits all base services without duplication
- Applies branding overrides via `config.env`
- Mounts custom assets from `public/`

## Alternative: Manual Docker Compose

The old workflow still works if you prefer:
```bash
cd branding/my-company
docker compose up -d
```

## For Internal Forks

If your organization maintains an internal fork:

1. Fork the public repo
2. Create your branding folder (e.g., `branding/acme/`)
3. Remove `branding/*/` from `.gitignore` to track your config
4. Keep sample/ for reference

This allows you to receive upstream updates while maintaining your branding.
