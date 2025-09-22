#!/usr/bin/env bash
set -euo pipefail
#
# Build and push multi-arch images for the services to a registry (e.g. Docker Hub).
# Usage (local):
#   IMAGE_PREFIX=myuser TAG=v1.0.0 ./scripts/build_and_push.sh
# In CI: set `DOCKERHUB_USERNAME` / `DOCKERHUB_TOKEN` and login prior to running or use the
# GitHub Actions workflow added in `.github/workflows/docker-publish.yml`.
#
IMAGE_PREFIX="${IMAGE_PREFIX:-${DOCKERHUB_USERNAME:-}}"
TAG="${TAG:-${1:-latest}}"
if [ -z "$IMAGE_PREFIX" ]; then
  echo "ERROR: set IMAGE_PREFIX or DOCKERHUB_USERNAME (e.g. IMAGE_PREFIX=myuser)" && exit 1
fi

# Ensure buildx builder exists
docker buildx inspect omnara-builder >/dev/null 2>&1 || docker buildx create --name omnara-builder --use

echo "Building and pushing images with prefix=${IMAGE_PREFIX} tag=${TAG}"

# Use a simple list mapping (image:dockerfile) to remain compatible with macOS
# default bash (which doesn't support associative arrays).
FILEMAP_LIST="agent-dashboard-backend:docker/backend.Dockerfile \
agent-dashboard-mcp:docker/servers.Dockerfile \
agent-dashboard-frontend:docker/frontend.Dockerfile \
agent-dashboard-db-init:docker/db-init.Dockerfile"

for pair in $FILEMAP_LIST; do
  image="${pair%%:*}"
  dockerfile="${pair#*:}"
  echo "-> building ${IMAGE_PREFIX}/${image}:${TAG} from ${dockerfile}"

  args=(--platform linux/amd64,linux/arm64 -t "${IMAGE_PREFIX}/${image}:${TAG}" -t "${IMAGE_PREFIX}/${image}:latest" -f "${dockerfile}" . --push)

  # frontend may need build args (VITE_*). Add them if present in env.
  if [ "${image}" = "agent-dashboard-frontend" ]; then
    if [ -n "${VITE_API_URL:-}" ]; then
      args+=(--build-arg "VITE_API_URL=${VITE_API_URL}")
    fi
    if [ -n "${VITE_SUPABASE_URL:-}" ]; then
      args+=(--build-arg "VITE_SUPABASE_URL=${VITE_SUPABASE_URL}")
    fi
    if [ -n "${VITE_SUPABASE_ANON_KEY:-}" ]; then
      args+=(--build-arg "VITE_SUPABASE_ANON_KEY=${VITE_SUPABASE_ANON_KEY}")
    fi
  fi

  docker buildx build "${args[@]}"
done

echo "All images pushed."
