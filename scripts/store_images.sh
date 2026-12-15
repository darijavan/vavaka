#!/usr/bin/env bash
# Regenerates the Google Play images in store/play/images (macOS, for sips).
# Run it after a visible design change, then upload the images in Play Console.
set -euo pipefail
cd "$(dirname "$0")/.."

images=store/play/images
fvm flutter test --update-goldens scripts/store_images_test.dart
# Drops images whose shot was renamed or removed, once the new ones exist.
rm -f "$images"/*.jpg
# Play wants an alpha channel on the icon only.
for png in "$images"/{phone,tablet,feature}-*.png; do
  sips -s format jpeg -s formatOptions 95 "$png" --out "${png%.png}.jpg" >/dev/null
  rm "$png"
done
