# Linux Basics Labs

A beginner-friendly lab pack covering fundamental Linux command-line skills.

## Labs Included

1. **Navigation & Files** - Basic navigation and file operations
2. **Text Processing** - Working with text files and streams
3. **Permissions & Ownership** - Understanding Linux file permissions

## Usage

Set this lab pack in your environment:

```yaml
# docker-compose.yml
frontend:
  environment:
    VITE_LABS_URL: /labs/linux-basics/labs.json
```

Or copy `labs.json` to `frontend/public/labs/linux-basics/`.

## Target Compatibility

These labs work with both:
- **Container target** (`./run.sh up`) - Alpine Linux
- **VM target** (`./run.sh vm-up`) - Debian 13

All commands use POSIX-compatible syntax.
