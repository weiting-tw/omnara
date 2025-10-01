# Infrastructure Scripts

This directory contains utility scripts for building, deploying, and managing the Omnara infrastructure.

## Docker Build and Push Script

### `build_and_push.sh`

Builds and pushes multi-platform Docker images (AMD64 + ARM64) to Docker Hub or any container registry.

#### Prerequisites

1. **Docker with buildx support** (Docker Desktop includes this by default)
2. **Docker Hub account** (or other container registry)
3. **Login to Docker Hub**:
   ```bash
   docker login
   ```

#### Usage

##### Basic Usage (Latest Tag)

```bash
IMAGE_PREFIX=a26007565 ./infrastructure/scripts/build_and_push.sh
```

##### With Specific Version Tag

```bash
IMAGE_PREFIX=a26007565 TAG=v1.0.0 ./infrastructure/scripts/build_and_push.sh
```

Or pass tag as argument:

```bash
IMAGE_PREFIX=a26007565 ./infrastructure/scripts/build_and_push.sh v1.0.0
```

##### With Custom Platforms

```bash
IMAGE_PREFIX=a26007565 PLATFORMS=linux/amd64,linux/arm64,linux/arm/v7 ./infrastructure/scripts/build_and_push.sh
```

##### With Frontend Build Args

```bash
IMAGE_PREFIX=a26007565 \
  VITE_API_URL=https://api.example.com \
  VITE_SUPABASE_URL=https://xxx.supabase.co \
  VITE_SUPABASE_ANON_KEY=your_key \
  ./infrastructure/scripts/build_and_push.sh v1.0.0
```

#### Environment Variables

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `IMAGE_PREFIX` | Yes | `$DOCKERHUB_USERNAME` | Docker Hub username or registry prefix |
| `TAG` | No | `latest` | Image tag (version) |
| `PLATFORMS` | No | `linux/amd64,linux/arm64` | Target platforms |
| `VITE_API_URL` | No | - | Frontend API URL (for production builds) |
| `VITE_SUPABASE_URL` | No | - | Supabase project URL |
| `VITE_SUPABASE_ANON_KEY` | No | - | Supabase anonymous key |

#### Images Built

The script builds and pushes the following images:

1. **Backend API** - `{PREFIX}/omnara-backend:{TAG}`
2. **MCP Server** - `{PREFIX}/omnara-mcp-server:{TAG}`
3. **Frontend** - `{PREFIX}/omnara-frontend:{TAG}`
4. **DB Init** - `{PREFIX}/omnara-db-init:{TAG}`

Each image is built for both `linux/amd64` and `linux/arm64` platforms by default.

#### Output

The script provides:
- Build progress for each image
- Build summary with timing
- Success/failure status
- Multi-platform verification

Example output:
```
================================================
Building and pushing multi-platform images
  Prefix:    a26007565
  Tag:       v1.0.0
  Platforms: linux/amd64,linux/arm64
================================================

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Building: omnara-backend
  From:   infrastructure/docker/backend.Dockerfile
  Tag:    a26007565/omnara-backend:v1.0.0
  Also:   a26007565/omnara-backend:latest
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

[build output...]

✅ Successfully built and pushed: a26007565/omnara-backend:v1.0.0

================================================
Build Summary
================================================
Duration: 245s

✅ Successfully built (4):
  - a26007565/omnara-backend:v1.0.0
  - a26007565/omnara-mcp-server:v1.0.0
  - a26007565/omnara-frontend:v1.0.0
  - a26007565/omnara-db-init:v1.0.0

🎉 All images successfully built and pushed!

Verifying multi-platform support...
[verification output...]

✅ Build and push completed successfully!
```

#### CI/CD Integration

For GitHub Actions or other CI/CD:

```yaml
- name: Login to Docker Hub
  uses: docker/login-action@v2
  with:
    username: ${{ secrets.DOCKERHUB_USERNAME }}
    password: ${{ secrets.DOCKERHUB_TOKEN }}

- name: Build and push images
  run: |
    IMAGE_PREFIX=${{ secrets.DOCKERHUB_USERNAME }} \
    TAG=${{ github.ref_name }} \
    ./infrastructure/scripts/build_and_push.sh
```

#### Troubleshooting

**Error: "IMAGE_PREFIX or DOCKERHUB_USERNAME not set"**
- Solution: Set the `IMAGE_PREFIX` environment variable

**Error: "docker buildx builder not found"**
- Solution: The script will automatically create one

**Error: "denied: requested access to the resource is denied"**
- Solution: Run `docker login` first

**Slow build on ARM machines**
- This is normal when building for x86_64 on ARM (emulation)
- Consider using GitHub Actions or x86_64 build machines for faster builds

## Other Scripts

### `format.sh`
Run code formatters (black, isort) on Python code.

### `lint.sh`
Run linters (pyright, ruff) to check code quality.

### `init-db.sh`
Initialize database with Alembic migrations.

### `generate_jwt_keys.py`
Generate RSA key pairs for JWT authentication.

### `check-migration-needed.py`
Check if database migrations are needed.

### `run_all_tests.sh`
Run the complete test suite.
