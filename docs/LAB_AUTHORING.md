# Lab Pack Authoring Best Practices

This guide provides comprehensive best practices for creating high-quality lab packs for Tortilla.

## Table of Contents

- [Lab Pack Structure](#lab-pack-structure)
- [Writing Good Task Instructions](#writing-good-task-instructions)
- [Validation Command Best Practices](#validation-command-best-practices)
- [Hints Strategy](#hints-strategy)
- [Estimated Time Guidelines](#estimated-time-guidelines)
- [Testing Your Lab Pack](#testing-your-lab-pack)
- [Common Validation Patterns](#common-validation-patterns)
- [Complete Annotated Example](#complete-annotated-example)

---

## Lab Pack Structure

### File Format

Lab packs can be written in **YAML** (recommended) or **JSON**. YAML is preferred for its readability with multi-line markdown content.

### Directory Structure

```
my-lab-pack/
├── README.md           # Documentation for users
└── labs.yaml           # Lab pack definition (required)
```

### Schema Overview

```yaml
# Pack metadata (optional but recommended)
id: unique-pack-id          # Kebab-case identifier
name: Display Name          # Human-readable name
version: "1.0.0"            # Semantic version
description: Description    # Brief overview

# Labs array (required)
labs:
  - id: lab-id                    # Unique within pack
    title: Lab Title              # Display title
    description: Brief overview   # Shown in module list
    estimatedMinutes: 15          # Time estimate
    useRealValidation: true       # true = SSH, false = mock
    tasks:
      - id: task-id               # Unique within lab
        title: Task Title         # Display title
        instructions: |           # Markdown content
          ## Instructions
          Your content here.
        hints:                    # Progressive help
          - First hint
          - More detailed hint
        validation:               # Optional
          command: shell command  # Runs via SSH
          expectedOutput: PASS    # Exact match (trimmed)
```

### Naming Conventions

| Element | Convention | Example |
|---------|------------|---------|
| Pack ID | `kebab-case` | `kubernetes-fundamentals` |
| Lab ID | `kebab-case` | `pod-management` |
| Task ID | `kebab-case` | `create-deployment` |
| Version | Semantic | `1.2.0` |

---

## Writing Good Task Instructions

### Structure Template

Follow this consistent structure for each task:

```markdown
## [Topic/Action]

[Brief explanation of the concept - 1-2 sentences]

### [Reference Table] (optional)

| Command | Description |
|---------|-------------|
| `cmd1` | What it does |
| `cmd2` | What it does |

### Your Task

[Clear, numbered steps if multiple actions required]

```bash
the-exact-command-to-run
```

[Optional: verification command]

```bash
command-to-verify-result
```
```

### Instruction Writing Principles

#### 1. Be Explicit and Actionable

❌ **Bad:**
```markdown
Configure the network settings appropriately.
```

✅ **Good:**
```markdown
Edit `/etc/hosts` and add this line:
```bash
192.168.1.100 myserver
```
```

#### 2. Show, Don't Just Tell

❌ **Bad:**
```markdown
Create a file with the required content.
```

✅ **Good:**
```markdown
Create `config.yaml` with the following content:

```bash
cat > ~/config.yaml << 'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: my-config
EOF
```
```

#### 3. Explain the "Why"

Include brief context so learners understand concepts:

```markdown
## Environment Variables

Environment variables store configuration outside your code, 
making it easy to change settings without modifying scripts.

### Your Task
...
```

#### 4. Use Consistent Markdown Formatting

- **Headers**: Use `##` for main sections, `###` for subsections
- **Code blocks**: Always use triple backticks with language hint
- **Tables**: For command references and comparisons
- **Bold**: For UI elements (`**Validate**`) and emphasis
- **Inline code**: For file paths, commands, values (`/etc/hosts`)

#### 5. Keep Instructions Scannable

- Short paragraphs (2-3 sentences max)
- Bullet points for lists
- Clear visual hierarchy
- White space between sections

---

## Validation Command Best Practices

### Core Principles

1. **Idempotent**: Running multiple times produces same result
2. **Binary output**: Clear PASS/FAIL (no ambiguous output)
3. **Fast execution**: Under 5 seconds
4. **Silent on success**: Minimal output except result
5. **Informative on failure**: Help users understand what went wrong

### The PASS/FAIL Pattern

Use this pattern for all validations:

```bash
# Basic pattern
condition && echo PASS || echo FAIL

# Examples
test -f ~/myfile.txt && echo PASS || echo FAIL
grep -q "pattern" ~/file.txt && echo PASS || echo FAIL
```

### Output Handling

Always redirect stderr and handle errors gracefully:

```bash
# Suppress errors, show only result
cat ~/file.txt 2>/dev/null | grep -q "expected" && echo PASS || echo FAIL

# Test command exists
command -v kubectl &>/dev/null && echo PASS || echo FAIL
```

### Compound Conditions

For tasks requiring multiple checks:

```bash
# All conditions must pass
test -f ~/file1.txt && test -d ~/dir1 && echo PASS || echo FAIL

# With specific content check
test -f ~/config.yaml && grep -q "name: myconfig" ~/config.yaml && echo PASS || echo FAIL
```

### Avoid These Mistakes

❌ **Non-deterministic output:**
```bash
ls ~/directory  # Output varies, can't match exactly
```

❌ **Multiple lines of output:**
```bash
echo "Checking file..."
echo "PASS"  # Only first line may be captured
```

❌ **Exit codes without output:**
```bash
test -f ~/file.txt  # No output to match
```

❌ **Commands that require user input:**
```bash
rm -i ~/file.txt  # Prompts for confirmation
```

### Numeric Comparisons

For counting validations:

```bash
# At least N items
test $(ls ~/dir | wc -l) -ge 3 && echo PASS || echo FAIL

# Exact count
test $(wc -l < ~/file.txt) -eq 10 && echo PASS || echo FAIL

# Within range
count=$(kubectl get pods --no-headers | wc -l)
test $count -ge 2 && test $count -le 5 && echo PASS || echo FAIL
```

---

## Hints Strategy

### Progressive Disclosure

Design hints to provide increasingly specific help:

```yaml
hints:
  - "Hint 1: Conceptual nudge"       # Points in right direction
  - "Hint 2: Specific guidance"      # Names the command/approach
  - "Hint 3: Nearly the answer"      # Shows syntax/example
```

### Example Progression

```yaml
hints:
  - "The command to check file permissions starts with 'ch'"
  - "Use `chmod` to change permissions. The numeric mode 755 makes files executable."
  - "Try: `chmod 755 ~/script.sh`"
```

### Hint Writing Guidelines

1. **First hint**: Direction without giving away the answer
2. **Second hint**: Name the tool/command needed
3. **Third hint**: Provide syntax or near-complete example

### What to Include in Hints

- Common mistakes to avoid
- Related commands for exploration
- Documentation references
- Shortcuts and alternatives

```yaml
hints:
  - "Remember that hidden files start with a dot (.)"
  - "Use `ls -a` to show hidden files, or `ls -la` for details"
  - "If stuck, try: man ls"
```

---

## Estimated Time Guidelines

### Time Estimation Rules

| Task Type | Minutes | Examples |
|-----------|---------|----------|
| Simple command | 2-3 | `pwd`, `ls`, `cd` |
| Create/edit file | 3-5 | `touch`, `echo >`, `cat >` |
| Configuration | 5-10 | Edit config files, set permissions |
| Multi-step task | 8-15 | Install + configure + verify |
| Complex scenario | 15-30 | Deploy app, troubleshoot issue |

### Lab-Level Guidelines

- **Introductory labs**: 5-15 minutes (3-5 tasks)
- **Standard labs**: 15-30 minutes (5-8 tasks)
- **Advanced labs**: 30-60 minutes (8-12 tasks)

### Factors to Consider

- Reading time for instructions
- Typing/execution time
- Troubleshooting buffer (add 20%)
- Breaks between tasks
- Learner experience level

### Pro Tip

**Test with real users**: Have someone unfamiliar with the content time themselves. Beginners typically take 2-3x longer than experts.

---

## Testing Your Lab Pack

### Development Workflow

1. **Mount your lab pack**:
   ```yaml
   # docker-compose.yml
   frontend:
     environment:
       VITE_LABS_URL: "/labs/my-pack/labs.yaml"
     volumes:
       - ./labs:/app/public/labs:ro
   ```

2. **Start the environment**:
   ```bash
   docker compose up -d --force-recreate frontend
   ```

3. **Test each task manually**:
   - Execute the instructions yourself
   - Verify validation commands work
   - Check hints are helpful

### Validation Command Testing

Test commands directly on the SSH target:

```bash
# SSH into the test container
docker compose exec test-ssh sh

# Switch to student user
su - student

# Test your validation command
test -f ~/myfile.txt && echo PASS || echo FAIL
```

### Testing Checklist

- [ ] All YAML syntax is valid (no parse errors)
- [ ] Each lab has unique ID within pack
- [ ] Each task has unique ID within lab
- [ ] All validation commands return PASS when task is complete
- [ ] All validation commands return FAIL when task is incomplete
- [ ] Hints progressively reveal the solution
- [ ] Instructions are clear and complete
- [ ] Code blocks are properly formatted
- [ ] Time estimates are realistic

### Common Testing Issues

| Issue | Solution |
|-------|----------|
| YAML parse error | Check indentation, use quotes for special characters |
| Validation always fails | Test command in container manually |
| Validation always passes | Ensure command actually checks the required state |
| Markdown not rendering | Check for proper line breaks and code fence syntax |

---

## Common Validation Patterns

### File Existence Checks

```bash
# Single file
test -f ~/path/to/file.txt && echo PASS || echo FAIL

# Multiple files
test -f ~/file1.txt && test -f ~/file2.txt && echo PASS || echo FAIL

# File or directory
test -e ~/path && echo PASS || echo FAIL

# Directory only
test -d ~/mydir && echo PASS || echo FAIL

# File doesn't exist (cleanup validation)
test ! -f ~/oldfile.txt && echo PASS || echo FAIL
```

### File Content Checks

```bash
# Contains specific text
grep -q "expected text" ~/file.txt && echo PASS || echo FAIL

# Contains pattern (regex)
grep -qE "^server=.+" ~/config.ini && echo PASS || echo FAIL

# Exact content match
echo "expected content" | diff -q - ~/file.txt &>/dev/null && echo PASS || echo FAIL

# Multi-line content check
grep -q "line1" ~/file.txt && grep -q "line2" ~/file.txt && echo PASS || echo FAIL
```

### Permission Checks

```bash
# Numeric permissions
stat -c "%a" ~/file.txt 2>/dev/null | grep -q "755" && echo PASS || echo FAIL

# Executable
test -x ~/script.sh && echo PASS || echo FAIL

# Readable by all
ls -l ~/file.txt | grep -q "^-r..r..r.." && echo PASS || echo FAIL
```

### Service and Process Checks

```bash
# Service running (systemd)
systemctl is-active nginx &>/dev/null && echo PASS || echo FAIL

# Process running
pgrep -x nginx &>/dev/null && echo PASS || echo FAIL

# Port listening
ss -tln | grep -q ":8080 " && echo PASS || echo FAIL

# HTTP endpoint responding
curl -sf http://localhost:8080/health &>/dev/null && echo PASS || echo FAIL
```

### Command Output Checks

```bash
# Specific output value
kubectl get pods -o name 2>/dev/null | grep -q "pod/nginx" && echo PASS || echo FAIL

# Count of items
test $(docker ps -q | wc -l) -ge 2 && echo PASS || echo FAIL

# Output equals expected
test "$(cat ~/result.txt)" = "expected value" && echo PASS || echo FAIL
```

### Environment and Variable Checks

```bash
# Environment variable set
test -n "$MY_VAR" && echo PASS || echo FAIL

# Environment variable has specific value
test "$MY_VAR" = "expected" && echo PASS || echo FAIL

# Alias exists
alias myalias &>/dev/null && echo PASS || echo FAIL
```

### Network Checks

```bash
# DNS resolution
host example.com &>/dev/null && echo PASS || echo FAIL

# Connectivity to host
ping -c 1 -W 2 192.168.1.1 &>/dev/null && echo PASS || echo FAIL

# Firewall rule exists
iptables -L INPUT -n 2>/dev/null | grep -q "8080" && echo PASS || echo FAIL
```

---

## Complete Annotated Example

Here's a complete, well-structured lab pack demonstrating all best practices:

```yaml
# =============================================================================
# Lab Pack: Docker Basics
# 
# A beginner-friendly introduction to Docker containers.
# Estimated total time: 25 minutes
# =============================================================================

id: docker-basics                          # Unique, kebab-case identifier
name: Docker Basics                        # Human-readable display name
version: "1.0.0"                           # Semantic versioning
description: Learn Docker fundamentals     # Brief description for UI

labs:
  # ===========================================================================
  # Lab 1: Your First Container
  # ===========================================================================
  - id: first-container                    # Unique within this pack
    title: Your First Container            # Displayed in module list
    description: Run and manage Docker containers
    estimatedMinutes: 15                   # Realistic time estimate
    useRealValidation: true                # Use SSH validation (not mock)
    
    tasks:
      # -----------------------------------------------------------------------
      # Task 1: Check Docker Installation
      # -----------------------------------------------------------------------
      - id: verify-docker                  # Unique within this lab
        title: Verify Docker Installation
        instructions: |
          ## Verify Docker is Installed
          
          Before we begin, let's confirm Docker is available on this system.

          ### Your Task

          Run the following command to check the Docker version:

          ```bash
          docker --version
          ```

          You should see output like: `Docker version 24.0.x, build xxxxx`

          Click **Validate** when ready to continue.
        hints:
          # Progressive disclosure: conceptual → specific → nearly the answer
          - "Docker commands always start with `docker`"
          - "Use `--version` or `-v` to check versions of most CLI tools"
        validation:
          # Idempotent, binary output, fast
          command: docker --version &>/dev/null && echo PASS || echo FAIL
          expectedOutput: PASS

      # -----------------------------------------------------------------------
      # Task 2: Pull an Image
      # -----------------------------------------------------------------------
      - id: pull-image
        title: Pull an Image
        instructions: |
          ## Pull a Docker Image

          Docker images are templates for containers. Before running a 
          container, you need to download (pull) the image.

          ### Your Task

          Pull the official Alpine Linux image (small and fast):

          ```bash
          docker pull alpine:latest
          ```

          This downloads the image from Docker Hub.

          ### Verify

          List your local images:

          ```bash
          docker images
          ```

          You should see `alpine` in the list.
        hints:
          - "Images are stored locally after pulling"
          - "Use `docker pull [image:tag]` to download images"
          - "The `alpine:latest` image is only ~5MB"
        validation:
          # Check the image exists locally
          command: docker images -q alpine:latest | grep -q . && echo PASS || echo FAIL
          expectedOutput: PASS

      # -----------------------------------------------------------------------
      # Task 3: Run a Container
      # -----------------------------------------------------------------------
      - id: run-container
        title: Run a Container
        instructions: |
          ## Run Your First Container

          The `docker run` command creates and starts a container from an image.

          ### Common Options

          | Option | Description |
          |--------|-------------|
          | `-it` | Interactive mode with terminal |
          | `-d` | Detached (background) mode |
          | `--name` | Assign a name |
          | `--rm` | Remove when stopped |

          ### Your Task

          Run a detached Alpine container named `my-alpine`:

          ```bash
          docker run -d --name my-alpine alpine:latest sleep 3600
          ```

          This starts Alpine and keeps it running for 1 hour.

          ### Verify

          Check running containers:

          ```bash
          docker ps
          ```

          You should see `my-alpine` in the list.
        hints:
          - "The `-d` flag runs containers in the background"
          - "`sleep 3600` keeps the container alive (it would exit immediately otherwise)"
          - "Use `docker ps` to see running containers, `docker ps -a` for all"
        validation:
          # Check container is running with correct name
          command: docker ps --format '{{.Names}}' | grep -q "^my-alpine$" && echo PASS || echo FAIL
          expectedOutput: PASS

      # -----------------------------------------------------------------------
      # Task 4: Execute Commands in Container
      # -----------------------------------------------------------------------
      - id: exec-command
        title: Execute Commands
        instructions: |
          ## Execute Commands Inside a Container

          Use `docker exec` to run commands in a running container.

          ### Your Task

          1. Run a command inside your container:

          ```bash
          docker exec my-alpine cat /etc/os-release
          ```

          2. Create a file inside the container:

          ```bash
          docker exec my-alpine sh -c 'echo "Hello from inside!" > /tmp/hello.txt'
          ```

          3. Verify the file:

          ```bash
          docker exec my-alpine cat /tmp/hello.txt
          ```
        hints:
          - "`docker exec` requires the container to be running"
          - "Use `sh -c 'command'` for commands with pipes or redirects"
        validation:
          # Verify file was created inside container
          command: docker exec my-alpine cat /tmp/hello.txt 2>/dev/null | grep -q "Hello" && echo PASS || echo FAIL
          expectedOutput: PASS

      # -----------------------------------------------------------------------
      # Task 5: Cleanup
      # -----------------------------------------------------------------------
      - id: cleanup
        title: Clean Up
        instructions: |
          ## Clean Up Resources

          Good practice: remove containers and images when done.

          ### Your Task

          1. Stop the container:

          ```bash
          docker stop my-alpine
          ```

          2. Remove the container:

          ```bash
          docker rm my-alpine
          ```

          3. Verify it's gone:

          ```bash
          docker ps -a | grep my-alpine
          ```

          The grep should return no results.

          🎉 **Congratulations!** You've completed your first Docker lab!
        hints:
          - "You can combine stop and remove: `docker rm -f my-alpine`"
          - "Use `docker system prune` to clean up all unused resources"
        validation:
          # Container should not exist
          command: docker ps -a --format '{{.Names}}' | grep -q "^my-alpine$" && echo FAIL || echo PASS
          expectedOutput: PASS
```

### Why This Example Works

1. **Clear structure**: Consistent headers, formatting, and task layout
2. **Progressive complexity**: Starts simple, builds on previous tasks
3. **Robust validation**: Each validation is idempotent and returns PASS/FAIL
4. **Helpful hints**: Three hints per task with progressive detail
5. **Reference tables**: Quick-reference for command options
6. **Verification steps**: Shows users how to check their own work
7. **Celebration**: Ends with congratulations for completing the lab

---

## Quick Reference Card

### Lab Pack Checklist

```
□ YAML syntax valid
□ Unique IDs (pack, labs, tasks)
□ Realistic time estimates
□ useRealValidation set correctly
□ All validations tested manually
□ Hints follow progressive disclosure
□ Instructions use consistent formatting
□ Code blocks have language hints
□ README.md included
```

### Validation Command Template

```bash
# Standard pattern
<check-command> && echo PASS || echo FAIL

# With error suppression
<check-command> 2>/dev/null && echo PASS || echo FAIL

# Multiple conditions
<check1> && <check2> && echo PASS || echo FAIL
```

### Time Estimate Quick Guide

| Task Complexity | Minutes |
|-----------------|---------|
| Simple (one command) | 2-3 |
| Moderate (create/edit) | 5-8 |
| Complex (multi-step) | 10-15 |
| Advanced (troubleshooting) | 15-30 |

---

## See Also

- [labs/README.md](../labs/README.md) - Lab pack schema reference
- [labs/examples/](../labs/examples/) - Example lab packs
- [AGENTS.md](../AGENTS.md) - Technical documentation
