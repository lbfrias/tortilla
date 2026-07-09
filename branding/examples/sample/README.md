# Sample Branding Template

Copy this directory to create your own branded version.

## Setup

1. Copy this directory:
   ```bash
   cp -r branding/examples/sample branding/my-company
   ```

2. Add your assets:
   - `public/images/my-logo.svg` - Your logo
   - `public/images/my-logo-white.svg` - White/inverted version
   - `public/fonts/` - Custom fonts (optional)

3. Edit `docker-compose.yml`:
   - Update `VITE_APP_NAME`, `VITE_ORG_NAME` environment variables
   - Set `VITE_PRIMARY_COLOR` to your brand color
   - Update `VITE_LOGO_URL` and `VITE_LOGO_WHITE_URL` paths

4. Start:
   ```bash
   cd branding/my-company
   docker compose up -d
   ```

5. Access at http://localhost:3001

## Hot Reload

- Code changes in `frontend/src/` are hot-reloaded automatically
- Environment variable changes require container restart:
  ```bash
  docker compose up -d --force-recreate frontend
  ```
