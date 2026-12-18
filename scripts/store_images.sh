#!/usr/bin/env bash
# Regenerates the Google Play images in store/play/images and the App Store
# screenshots in store/app-store/images (macOS, for sips). Run it after a
# visible design change, then upload the images in Play Console and App Store
# Connect.
set -euo pipefail
cd "$(dirname "$0")/.."

play=store/play/images
app_store=store/app-store/images
fvm flutter test --update-goldens scripts/store_images_test.dart
# Drops images whose shot was renamed or removed, once the new ones exist.
rm -f "$play"/*.jpg "$app_store"/*.jpg
# Play wants an alpha channel on the icon only, and the App Store on none.
for png in "$play"/{phone,tablet,feature}-*.png "$app_store"/*.png; do
  sips -s format jpeg -s formatOptions 95 "$png" --out "${png%.png}.jpg" >/dev/null
  rm "$png"
done
