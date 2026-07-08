# Lab Packs

Lab packs are self-contained collections of lab exercises that can be loaded into Tortilla.

## What is a Lab Pack?

A lab pack is a YAML file containing one or more labs, each with tasks, instructions, hints, and validation commands. Lab packs allow you to:

- Organize related labs into themed collections
- Share lab content independently of the main application
- Version control your lab exercises separately
- Quickly switch between different training curricula

## Directory Structure

```
my-lab-pack/
├── README.md       # Documentation for this lab pack
└── labs.yaml       # Lab pack definition (required)
```

### labs.yaml Schema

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
    useRealValidation: true
    tasks:
      - id: task-id
        title: Task Title
        instructions: |
          ## Markdown instructions

          Supports full markdown with multi-line content.
          
          ```bash
          echo "Hello World"
          ```
        hints:
          - Hint 1
          - Hint 2
        validation:
          command: shell command to validate
          expectedOutput: expected output (trimmed)
```

## Creating a New Lab Pack

1. **Copy the template:**
   ```bash
   cp -r labs/examples/template labs/my-lab-pack
   ```

2. **Edit `labs.yaml`:**
   - Set a unique `id` for your lab pack
   - Add your labs and tasks
   - Write clear markdown instructions (use `|` for multi-line)
   - Define validation commands that return expected output

3. **Add documentation:**
   - Update the `README.md` with your lab pack description
   - Include prerequisites and learning objectives

4. **Test your lab pack:**
   - Activate it using the environment variable (see below)
   - Run through each task to verify validation works

## Activating a Lab Pack

There are three ways to use lab packs:

### Option 1: Mount the labs directory (recommended for development)

Add a volume mount and set `VITE_LABS_URL` in your `docker-compose.yml`:

```yaml
frontend:
  environment:
    VITE_LABS_URL: "/labs/my-lab-pack/labs.yaml"
  volumes:
    - ./frontend:/app
    - frontend_node_modules:/app/node_modules
    - ./labs:/app/public/labs:ro  # Mount labs directory
```

This makes all lab packs in the `labs/` directory available at `/labs/...` URLs.

### Option 2: External URL (for production/sharing)

Host your lab pack file on a web server and reference it directly:

```yaml
frontend:
  environment:
    VITE_LABS_URL: "https://example.com/my-labs.yaml"
```

### Option 3: Built-in labs (default)

Leave `VITE_LABS_URL` empty to use the default Getting Started labs:

```yaml
frontend:
  environment:
    VITE_LABS_URL: ""
```

After changing the configuration, restart the frontend:

```bash
docker compose up -d --force-recreate frontend
```

## Validation Commands

Validation commands are executed via SSH on the `test-ssh` container (the default Docker Compose service for the lab target environment) as the `student` user. Tips:

- **Return clear output:** Commands should output a clear pass/fail indicator
- **Use exact matching:** Output is trimmed and compared exactly to `expectedOutput`
- **Handle errors gracefully:** Use `|| echo FAIL` patterns to catch failures

### Examples

```bash
# Check if directory exists
test -d ~/my-dir && echo PASS || echo FAIL

# Check file permissions
stat -c '%a' ~/myfile.txt

# Verify file content
cat ~/myfile.txt | grep -q "expected content" && echo PASS || echo FAIL

# Check command output
kubectl get pods -n default --no-headers | wc -l
```

## Template

See [examples/template/](examples/template/) for a starter template.

## Best Practices

1. **Use descriptive IDs:** Lab and task IDs should be kebab-case and meaningful
2. **Provide hints:** Include 2-3 hints per task to help learners
3. **Incremental difficulty:** Order tasks from simple to complex
4. **Clear instructions:** Use markdown formatting, code blocks, and examples
5. **Robust validation:** Test validation commands thoroughly before sharing
