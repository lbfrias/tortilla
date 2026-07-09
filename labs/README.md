# Lab Packs

Lab packs are self-contained collections of lab exercises that can be loaded into Tortilla.

## Quick Start

1. **Copy the template:**
   ```bash
   cp -r labs/examples/template labs/my-lab-pack
   ```

2. **Edit `labs.yaml`** with your labs and tasks

3. **Activate it** by setting `VITE_LABS_URL` (see below)

4. **Test it** by running through each task

> **📖 For detailed authoring guidance**, see [docs/LAB_AUTHORING.md](../docs/LAB_AUTHORING.md) — includes writing tips, validation patterns, hints strategy, and complete examples.

## Lab Pack Schema

```yaml
id: unique-pack-id
name: Display Name
version: "1.0.0"
description: Description of the lab pack

labs:
  - id: lab-id
    title: Lab Title
    description: Lab description
    estimatedMinutes: 15
    useRealValidation: true    # true = SSH validation, false = mock
    tasks:
      - id: task-id
        title: Task Title
        instructions: |
          ## Markdown instructions
          Supports full markdown with code blocks.
        hints:
          - Hint 1
          - Hint 2
        validation:
          command: test -d ~/my-dir && echo PASS || echo FAIL
          expectedOutput: PASS
```

## Activating a Lab Pack

### Option 1: Mount the labs directory (development)

```yaml
frontend:
  environment:
    VITE_LABS_URL: "/labs/my-lab-pack/labs.yaml"
  volumes:
    - ./labs:/app/public/labs:ro
```

### Option 2: External URL (production)

```yaml
frontend:
  environment:
    VITE_LABS_URL: "https://example.com/my-labs.yaml"
```

### Option 3: Built-in labs (default)

Leave `VITE_LABS_URL` empty to use the default Getting Started labs.

After changing, restart: `docker compose up -d --force-recreate frontend`

## Examples

See [examples/](examples/) for sample lab packs:
- `template/` - Starter template
- `linux-basics/` - Example Linux fundamentals labs
