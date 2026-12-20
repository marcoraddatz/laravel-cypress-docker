#!/usr/bin/env bash
set -euo pipefail

# Read only version settings. Shell environment takes precedence.
if [[ -f .env ]]; then
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        value=${value%%#*}
        value=${value//[[:space:]]/}
        case "$key" in
            PHP_VERSION) PHP_VERSION=${PHP_VERSION:-$value} ;;
            NODE_VERSION) NODE_VERSION=${NODE_VERSION:-$value} ;;
        esac
    done < .env
fi

PHP_VERSION=${PHP_VERSION:-8.6}
NODE_VERSION=${NODE_VERSION:-26}
if [[ ! $PHP_VERSION =~ ^8\.[2-6]$ || ! $NODE_VERSION =~ ^(22|24|26)$ ]]; then
    echo "Expected PHP_VERSION=8.2 through 8.6 and NODE_VERSION=22, 24 or 26. See .env.example." >&2
    exit 1
fi

image="${DOCKER_HUB_USERNAME:-marcoraddatz}/${REPO_NAME:-laravel-cypress-docker}:php$PHP_VERSION-node$NODE_VERSION"
case "${1:-}" in
    '') output=(--load) ;;
    --push) output=(--platform "linux/amd64,linux/arm64" --push) ;;
    *) echo "Usage: ./build.sh [--push]" >&2; exit 1 ;;
esac

docker buildx build --pull "${output[@]}" \
    --build-arg PHP_VERSION="$PHP_VERSION" \
    --build-arg NODE_VERSION="$NODE_VERSION" \
    --tag "$image" .
echo "Built $image"
