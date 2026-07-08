# Container Target

Lightweight Docker container running Alpine Linux with SSH. Best for quick demos and basic Linux exercises.

## Usage

```bash
./run.sh up       # Start Tortilla with container target
./run.sh down     # Stop all services
```

## Branding

Customize the welcome message and logo:

### Custom Welcome Message

```bash
docker compose build --build-arg WELCOME_MESSAGE="Welcome to My Labs" test-ssh
```

### Custom Logo

1. Create a `logo.txt` file with your ASCII art in `targets/container/`
2. Rebuild:
   ```bash
   docker compose build test-ssh
   ```

Or in docker-compose.yml:

```yaml
test-ssh:
  build:
    context: ./targets/container
    args:
      WELCOME_MESSAGE: "Welcome to My Company Labs"
```

## Default Credentials

- **Username:** `student`
- **Password:** `student`

## Installed Tools

- bash, curl, vim, jq, htop, fastfetch
