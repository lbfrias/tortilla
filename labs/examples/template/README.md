# Lab Pack Template

This is a starter template for creating new lab packs.

## Quick Start

1. Copy this directory to create your lab pack:
   ```bash
   cp -r labs/examples/template labs/my-lab-pack
   ```

2. Edit `labs.yaml`:
   - Update the `id`, `name`, and `description`
   - Replace the example lab with your content
   - Add tasks with instructions, hints, and validation

3. Update this `README.md` with your lab pack documentation

4. Activate your lab pack:
   ```bash
   LAB_PACK=./labs/my-lab-pack docker compose up -d
   ```

## Files

| File | Description |
|------|-------------|
| `labs.yaml` | Lab pack definition (required) |
| `README.md` | Documentation for your lab pack |

## Documentation

For complete documentation on creating lab packs, see the main [Lab Packs README](../../README.md).
