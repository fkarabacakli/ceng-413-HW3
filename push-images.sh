#!/usr/bin/env sh
# Builds both images for amd64 and arm64 and pushes them to Docker Hub,
# so a cluster on another computer (Killercoda) can pull them.
# Run `docker login` once before this script.
set -eu

USER_NAME="${DOCKERHUB_USER:-hfurkank}"
API_TAG=1.1.0
WEB_TAG=1.0.0

docker buildx build --platform linux/amd64,linux/arm64 \
  -t "$USER_NAME/nalbur-api:$API_TAG" --push ./backend

docker buildx build --platform linux/amd64,linux/arm64 \
  -t "$USER_NAME/nalbur-web:$WEB_TAG" --push ./frontend

echo "Pushed $USER_NAME/nalbur-api:$API_TAG and $USER_NAME/nalbur-web:$WEB_TAG"
