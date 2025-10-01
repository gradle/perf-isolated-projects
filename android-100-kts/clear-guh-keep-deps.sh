#!/usr/bin/env bash
set -euo pipefail

GUH="./gradle-user-home"

# Remove .gradle in current directory
rm -rf .gradle

# Remove gradle-user-home but preserve caches/modules-2
if [ -d "$GUH" ]; then
  find "$GUH" -mindepth 1 -maxdepth 1 \
    ! -name caches ! -name wrapper \
    -exec rm -rf {} +

  if [ -d "$GUH/caches" ]; then
    find "$GUH/caches" -mindepth 1 -maxdepth 1 \
      ! -name modules-2 \
      -exec rm -rf {} +
  fi
fi