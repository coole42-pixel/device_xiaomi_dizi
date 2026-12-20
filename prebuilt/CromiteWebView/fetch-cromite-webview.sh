#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK="${SCRIPT_DIR}/arm64_SystemWebView.apk"
VERSION="v153.0.8010.37-11507ac1061b5ea227806f5e84db5a57df6ccf6a"
URL="https://github.com/uazo/cromite/releases/download/${VERSION}/arm64_SystemWebView.apk"
SHA256="dcb233a86d58ca922f8aa08dd4216c9158450866286d727a1358e502e935baa3"

if [ -f "${APK}" ] && echo "${SHA256}  ${APK}" | sha256sum --status -c -; then
    echo "Cromite SystemWebView ${VERSION} already present and verified."
    exit 0
fi

echo "Downloading Cromite SystemWebView ${VERSION}..."
curl -fL -o "${APK}" "${URL}"
echo "${SHA256}  ${APK}" | sha256sum -c -
