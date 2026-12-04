#!/usr/bin/env bash
set -euo pipefail

#
# Immiguel Local APK Builder & GitHub Release Publisher
# Compiles Android APK locally using all 16 CPU cores and publishes to GitHub Releases.
#

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "=========================================="
echo "🚀 Immiguel Local APK Builder"
echo "=========================================="

# 1. Determine Version & Flags
NO_PUBLISH=false
VERSION=""

for arg in "$@"; do
  if [ "$arg" == "--no-publish" ]; then
    NO_PUBLISH=true
  elif [ -z "$VERSION" ]; then
    VERSION="$arg"
  fi
done

# If no version is specified, dynamically use current execution date without leading zeros (SemVer-valid CalVer, e.g. 2026.12.4)
if [ -z "$VERSION" ]; then
  VERSION=$(date +"%Y.%-m.%-d")
else
  VERSION=$(echo "$VERSION" | sed -E 's/\.0+([0-9])/.\1/g')
fi

BUILD_NUMBER=$(date +"%Y%m%d")
# Synchronize mobile/pubspec.yaml with today's date
if [ -f "mobile/pubspec.yaml" ]; then
  sed -i -E "s/^version: .*/version: ${VERSION}+${BUILD_NUMBER}/" mobile/pubspec.yaml
fi

TAG="v${VERSION}"
echo "📦 Building Immiguel APK for version: $VERSION ($TAG)"

# 2. Check mise / flutter
export PATH="/usr/sbin:/sbin:$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

if ! command -v mise >/dev/null 2>&1; then
  echo "Installing mise..."
  curl -fsSL https://mise.run | sh
fi

# Ensure rust targets
if command -v rustup >/dev/null 2>&1; then
  echo "🦀 Ensuring Rust Android targets..."
  rustup target add aarch64-linux-android armv7-linux-androideabi || true
fi

# 3. Android SDK & Java setup
if [ -z "${ANDROID_HOME:-}" ]; then
  if [ -d "$HOME/Android/Sdk" ]; then
    export ANDROID_HOME="$HOME/Android/Sdk"
  elif [ -d "/opt/android-sdk" ]; then
    export ANDROID_HOME="/opt/android-sdk"
  fi
fi

if [ -n "${ANDROID_HOME:-}" ]; then
  export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
fi

if [ -z "${ANDROID_HOME:-}" ] || [ ! -d "$ANDROID_HOME" ]; then
  echo "❌ Error: Android SDK not found! Please set ANDROID_HOME or install Android SDK to ~/Android/Sdk"
  exit 1
fi

# 4. Install dependencies and codegen
cd "$ROOT_DIR"

echo "📥 Installing mobile dependencies..."
mise run //mobile:install

echo "⚙️ Generating mobile code..."
mise run //mobile:codegen

# 5. Build APK
cd "$ROOT_DIR/mobile"
echo "🔨 Compiling Android Release APK (ARM & ARM64)..."
export GRADLE_OPTS="-Dorg.gradle.jvmargs=-Xmx3072m -XX:MaxMetaspaceSize=512m -Dorg.gradle.workers.max=4"
unset _JAVA_OPTIONS 2>/dev/null || true

mise exec -- flutter build apk --release --target-platform android-arm,android-arm64

# Free Gradle daemon memory immediately
(cd android && ./gradlew --stop >/dev/null 2>&1 || true)

APK_PATH="build/app/outputs/flutter-apk/app-release.apk"
OUT_APK="build/app/outputs/flutter-apk/immiguel.apk"

if [ -f "$APK_PATH" ]; then
  cp "$APK_PATH" "$OUT_APK"
  echo "✅ APK built successfully at: $ROOT_DIR/mobile/$OUT_APK"
  ls -lh "$OUT_APK"
else
  echo "❌ Error: APK not found at $APK_PATH"
  exit 1
fi

rm -rf "$ROOT_DIR/mobile/ios"
git -C "$ROOT_DIR" checkout -- mobile/pubspec.yaml 2>/dev/null || true

# 6. Publish to GitHub Releases
if [ "$NO_PUBLISH" = true ]; then
  echo "ℹ️ Skipping publish as requested (--no-publish)."
  exit 0
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "⚠️ gh CLI not found. Skipping GitHub Release upload."
  exit 0
fi

echo "🚀 Publishing release $TAG to GitHub..."
# Update git tag to current HEAD and push to remote
git tag -f "$TAG" HEAD 2>/dev/null || true
git push -f origin "$TAG" 2>/dev/null || true

NOTES="### Immiguel Release $TAG

- **Android APK**: \`immiguel.apk\` (with native 50 MB chunked uploads)
- **Docker Image**: \`ghcr.io/migueltheman/immiguel-server:latest\`
- Built locally on 16-core machine."

if ! gh release view "$TAG" -R migueltheman/immiguel >/dev/null 2>&1; then
  echo "Creating new GitHub Release $TAG..."
  gh release create "$TAG" -R migueltheman/immiguel --title "Immiguel $TAG" --notes "$NOTES"
fi

echo "Uploading APK asset to release $TAG..."
if ! gh release upload "$TAG" "$OUT_APK" --clobber -R migueltheman/immiguel; then
  echo "⚠️ gh upload failed, retrying via curl (IPv4 + HTTP/1.1)..."
  REL_ID=$(gh api "repos/migueltheman/immiguel/releases/tags/${TAG}" --jq '.id')
  ASSET_ID=$(gh api "repos/migueltheman/immiguel/releases/tags/${TAG}" --jq '.assets[] | select(.name=="immiguel.apk") | .id' || true)
  if [ -n "$ASSET_ID" ]; then
    gh api -X DELETE "repos/migueltheman/immiguel/releases/assets/${ASSET_ID}" >/dev/null || true
  fi
  curl -4 --http1.1 --fail-with-body --progress-bar --speed-time 30 --speed-limit 1000 \
    -X POST \
    -H "Authorization: Bearer $(gh auth token)" \
    -H "Accept: application/vnd.github+json" \
    -H "Content-Type: application/vnd.android.package-archive" \
    -T "$OUT_APK" \
    "https://uploads.github.com/repos/migueltheman/immiguel/releases/${REL_ID}/assets?name=immiguel.apk" >/dev/null
fi

echo "🎉 Done! Release published: https://github.com/migueltheman/immiguel/releases/tag/$TAG"
