# Branding

This directory is for organization-specific branding configurations.

## Structure

```
branding/
├── README.md           # This file
├── examples/
│   └── sample/         # Template for new branding
│       ├── docker-compose.yml
│       ├── README.md
│       └── public/
│           ├── images/  # Your logos
│           └── fonts/   # Custom fonts (optional)
└── <your-company>/     # Your branded config (gitignored)
```

## Creating Custom Branding

1. Copy the sample template:
   ```bash
   cp -r branding/examples/sample branding/my-company
   ```

2. Add your logo files to `public/images/`

3. Edit `docker-compose.yml` with your settings

4. Run your branded version:
   ```bash
   cd branding/my-company
   docker compose up -d
   ```

## For Internal Forks

If your organization maintains an internal fork:

1. Fork the public repo
2. Create your branding folder (e.g., `branding/acme/`)
3. Remove `branding/*/` from `.gitignore` to track your config
4. Keep examples/ for reference

This allows you to receive upstream updates while maintaining your branding.
