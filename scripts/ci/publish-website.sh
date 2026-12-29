#!/usr/bin/env bash
# Uploads the built website and tells CloudFront to load it again.
set -euo pipefail

bucket="$(jq -er .bucket "$1")"
distribution="$(jq -er .distribution "$1")"
folder="$2"
test -s "$folder/index.html"

# File names in assets contain a checksum, so browsers may keep them for a year. Old files stay,
# because somebody may still have the previous page open.
aws s3 sync "$folder/assets" "s3://$bucket/assets" --no-progress \
  --cache-control 'public, max-age=31536000, immutable'
aws s3 sync "$folder" "s3://$bucket" --no-progress --exclude 'assets/*' --exclude index.html \
  --cache-control 'public, max-age=3600'
# Last, when all files that it needs are there.
aws s3 cp "$folder/index.html" "s3://$bucket/index.html" --no-progress --cache-control no-cache

id="$(aws cloudfront create-invalidation --distribution-id "$distribution" --paths '/*' \
  --query Invalidation.Id --output text)"
aws cloudfront wait invalidation-completed --distribution-id "$distribution" --id "$id"
echo 'The website is published'
