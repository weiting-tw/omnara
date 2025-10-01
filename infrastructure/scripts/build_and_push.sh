#!/usr/bin/env bash
set -euo pipefail
#
# Build and push multi-arch images for the services to a registry (e.g. Docker Hub).
# Usage (local):
#   IMAGE_PREFIX=myuser TAG=v1.0.0 ./infrastructure/scripts/build_and_push.sh
# Or with default latest tag:
#   IMAGE_PREFIX=myuser ./infrastructure/scripts/build_and_push.sh
# In CI: set `DOCKERHUB_USERNAME` / `DOCKERHUB_TOKEN` and login prior to running or use the
# GitHub Actions workflow added in `.github/workflows/docker-publish.yml`.
#
IMAGE_PREFIX="${IMAGE_PREFIX:-${DOCKERHUB_USERNAME:-}}"
TAG="${TAG:-${1:-latest}}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"

if [ -z "$IMAGE_PREFIX" ]; then
  echo "ERROR: set IMAGE_PREFIX or DOCKERHUB_USERNAME (e.g. IMAGE_PREFIX=myuser)" && exit 1
fi

# Change to project root directory (script is in infrastructure/scripts/)
cd "$(dirname "$0")/../.." || exit 1

# Ensure buildx builder exists
echo "Checking buildx builder..."
if ! docker buildx inspect omnara-builder >/dev/null 2>&1; then
  echo "Creating buildx builder 'omnara-builder'..."
  docker buildx create --name omnara-builder --driver docker-container --bootstrap --use
else
  echo "Using existing buildx builder 'omnara-builder'"
  docker buildx use omnara-builder
fi

echo ""
echo "================================================"
echo "Building and pushing multi-platform images"
echo "  Prefix:    ${IMAGE_PREFIX}"
echo "  Tag:       ${TAG}"
echo "  Platforms: ${PLATFORMS}"
echo "================================================"
echo ""

# Use a simple list mapping (image:dockerfile) to remain compatible with macOS
# default bash (which doesn't support associative arrays).
FILEMAP_LIST="omnara-backend:infrastructure/docker/backend.Dockerfile \
omnara-mcp-server:infrastructure/docker/servers.Dockerfile \
omnara-frontend:infrastructure/docker/frontend.Dockerfile \
omnara-db-init:infrastructure/docker/db-init.Dockerfile"

START_TIME=$(date +%s)
BUILT_IMAGES=()
FAILED_IMAGES=()

for pair in $FILEMAP_LIST; do
  image="${pair%%:*}"
  dockerfile="${pair#*:}"

  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Building: ${image}"
  echo "  From:   ${dockerfile}"
  echo "  Tag:    ${IMAGE_PREFIX}/${image}:${TAG}"
  if [ "${TAG}" != "latest" ]; then
    echo "  Also:   ${IMAGE_PREFIX}/${image}:latest"
  fi
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  # Build args array
  args=(
    --platform "${PLATFORMS}"
    -t "${IMAGE_PREFIX}/${image}:${TAG}"
    -f "${dockerfile}"
    .
    --push
  )

  # Add latest tag if TAG is not latest
  if [ "${TAG}" != "latest" ]; then
    args+=(-t "${IMAGE_PREFIX}/${image}:latest")
  fi

  # frontend may need build args (VITE_*). Add them if present in env.
  if [ "${image}" = "omnara-frontend" ]; then
    if [ -n "${VITE_API_URL:-}" ]; then
      args+=(--build-arg "VITE_API_URL=${VITE_API_URL}")
      echo "  Build arg: VITE_API_URL=${VITE_API_URL}"
    fi
    if [ -n "${VITE_SUPABASE_URL:-}" ]; then
      args+=(--build-arg "VITE_SUPABASE_URL=${VITE_SUPABASE_URL}")
      echo "  Build arg: VITE_SUPABASE_URL=${VITE_SUPABASE_URL}"
    fi
    if [ -n "${VITE_SUPABASE_ANON_KEY:-}" ]; then
      args+=(--build-arg "VITE_SUPABASE_ANON_KEY=***")
      echo "  Build arg: VITE_SUPABASE_ANON_KEY=***"
    fi
  fi

  echo ""

  # Build and push
  if docker buildx build "${args[@]}"; then
    BUILT_IMAGES+=("${image}")
    echo ""
    echo "✅ Successfully built and pushed: ${IMAGE_PREFIX}/${image}:${TAG}"
  else
    FAILED_IMAGES+=("${image}")
    echo ""
    echo "❌ Failed to build: ${IMAGE_PREFIX}/${image}:${TAG}"
  fi
done

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo ""
echo "================================================"
echo "Build Summary"
echo "================================================"
echo "Duration: ${DURATION}s"
echo ""

if [ ${#BUILT_IMAGES[@]} -gt 0 ]; then
  echo "✅ Successfully built (${#BUILT_IMAGES[@]}):"
  for img in "${BUILT_IMAGES[@]}"; do
    echo "  - ${IMAGE_PREFIX}/${img}:${TAG}"
  done
  echo ""
fi

if [ ${#FAILED_IMAGES[@]} -gt 0 ]; then
  echo "❌ Failed to build (${#FAILED_IMAGES[@]}):"
  for img in "${FAILED_IMAGES[@]}"; do
    echo "  - ${IMAGE_PREFIX}/${img}:${TAG}"
  done
  echo ""
  exit 1
fi

echo "🎉 All images successfully built and pushed!"
echo ""

# Verify multi-platform support
echo "Verifying multi-platform support..."
for img in "${BUILT_IMAGES[@]}"; do
  echo ""
  echo "Checking ${IMAGE_PREFIX}/${img}:${TAG}:"
  docker buildx imagetools inspect "${IMAGE_PREFIX}/${img}:${TAG}" | grep -E "Name:|Platform:" | head -5 || true
done

echo ""
echo "✅ Build and push completed successfully!"
