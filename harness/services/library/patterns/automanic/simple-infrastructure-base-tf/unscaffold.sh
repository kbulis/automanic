#!/bin/bash
# Destroys every layer of one stage, in reverse of how they were built: every
# application's infrastructure, then common's, then the shared, and then the
# global infrastructure every stage shares: unscaffold.sh <stage>. Destroying
# the global infrastructure breaks any other stage still standing, so run it
# for the last stage only. It runs only destroys, so do every other step the
# readme's Teardown gives, like unpublishing releases, first. Docker compose
# takes everything else, like IMAGE_TAG and AWS_PROFILE, from the environment,
# as when it's run directly.
set -euo pipefail

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "usage: unscaffold.sh <stage>" >&2
  exit 1
fi

cd "$(dirname "$0")"
if ! docker compose version; then
  echo "unscaffold.sh: docker compose is required" >&2
  exit 1
fi

# Every application's infrastructure, in any order.

# The common application's infrastructure, after every other application's.

# The shared infrastructure, then the global.
docker compose run --rm deploy destroy /infrastructure "$1"
docker compose run --rm deploy destroy /infrastructure/global common
