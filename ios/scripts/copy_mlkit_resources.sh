#!/bin/sh
# ML Kit's object detection code is linked into the app, so at run time it
# looks for MLKitObjectDetectionCommonResources.bundle (the object localizer
# model) next to the app's own resources. With Swift Package Manager the
# bundle is only shipped inside the MLKitObjectDetection*.framework folders,
# and the first detection crashes with MLKMissingLocalizerModel. Copy it to
# the top of the app bundle, where CocoaPods used to put it.
set -e

APP="${TARGET_BUILD_DIR}/${WRAPPER_NAME}"
NAME="MLKitObjectDetectionCommonResources.bundle"

for framework in MLKitObjectDetectionCustom MLKitObjectDetection; do
  SOURCE="${APP}/Frameworks/${framework}.framework/${NAME}"
  if [ -d "${SOURCE}" ]; then
    rm -rf "${APP:?}/${NAME}"
    cp -R "${SOURCE}" "${APP}/${NAME}"
    echo "Copied ${NAME} from ${framework}.framework"
    exit 0
  fi
done

echo "warning: ${NAME} not found in the app's frameworks; ML Kit object detection will crash at run time."
