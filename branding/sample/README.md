# Sample Branding Template

Copy this directory to create your own branded version.

## File Structure

```
branding/sample/
├── config.env              # Branding variables (edit this!)
├── docker-compose.yml      # Container target (extends base compose)
├── docker-compose.vm.yml   # VM target (extends VM compose)
├── logo.txt                # ASCII logo for SSH terminal
├── public/
│   ├── images/             # Logo SVGs, icons
│   ├── fonts/              # Custom fonts (optional)
│   └── styles/             # Custom CSS (optional)
└── README.md
```

## Setup

1. Copy this directory:
   ```bash
   cp -r branding/sample branding/my-company
   ```

2. Add your assets:
   - `public/images/my-logo.svg` - Your logo
   - `public/images/my-logo-white.svg` - White/inverted version
   - `public/fonts/` - Custom fonts (optional)
   - `logo.txt` - ASCII art logo for SSH terminal

3. Edit `config.env`:
   ```bash
   APP_NAME="My Lab"
   ORG_NAME="My Organization"
   PRIMARY_COLOR="#FF6200"
   LOGO_URL="/images/my-logo.svg"
   LOGO_WHITE_URL="/images/my-logo-white.svg"
   WELCOME_MESSAGE="Welcome to My Lab!"
   LABS_URL="/labs/my-labs/labs.yaml"
   ```

4. Start your branded deployment:
   ```bash
   # Container target (single-node labs)
   ./run.sh up --brand my-company

   # VM target (multi-node labs like Kubernetes)
   ./run.sh vm-up --brand my-company
   ```

5. Access at http://localhost:3000

## Architecture

Both compose files use Docker Compose `include` + `extends`:
- `include` imports services from base compose (container or VM version)
- `extends` inherits `frontend`, overriding only branding settings
- Variables are read from `config.env` with sensible defaults

### Why Two Compose Files?

| File | Target | test-ssh | Use case |
|------|--------|----------|----------|
| `docker-compose.yml` | Container | ✅ | Single-node labs |
| `docker-compose.vm.yml` | VMs | ❌ | Multi-node labs |

## Hot Reload

- Code changes in `frontend/src/` are hot-reloaded automatically
- Branding variable changes require container restart:
  ```bash
  ./run.sh rebuild --brand my-company
  ```
