#!/bin/zsh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# reynard-browser-zh: `--only idevice` or `--only zipfoundation` builds one
# dependency. The Xcode 27 compatibility job rebuilds ZIPFoundation with its
# own compiler, because a .swiftmodule only loads in the compiler that made it;
# it sets REYNARD_DEPLOYMENT_TARGET_OVERRIDE as for the app. Shipping builds
# leave it unset and target iOS 13.
ONLY=""
if [[ "${1:-}" == "--only" ]]; then
  ONLY="${2:?--only needs idevice or zipfoundation}"
  case "$ONLY" in
    idevice|zipfoundation) ;;
    *) echo "Unknown dependency: $ONLY" >&2; exit 64 ;;
  esac
fi

IOS_DEPLOYMENT_TARGET="13.0"
THIRD_PARTY_DIR="$REPO_ROOT/browser/Reynard/ThirdParty"
BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

# Fetches one pinned commit and fails unless HEAD is exactly that commit.
fetch_revision() {
  local url="$1" revision="$2" directory="$3"
  git init -q "$directory"
  git -C "$directory" fetch -q --depth 1 "$url" "$revision"
  git -C "$directory" checkout -q --detach FETCH_HEAD
  if [[ "$(git -C "$directory" rev-parse HEAD)" != "$revision" ]]; then
    echo "$url did not resolve to $revision" >&2
    exit 1
  fi
}

IDEVICE_REVISION="d32c8189c51c2789496b0768039419c3705498c3" # idevice 0.1.68
IDEVICE_BUILD_DIR="$BUILD_DIR/idevice"
IDEVICE_OUTPUT_DIR="$THIRD_PARTY_DIR/idevice"
# The stamp records what built the library, so a cached copy is reused only
# for the same revision and deployment target.
IDEVICE_STAMP="$IDEVICE_REVISION ios$IOS_DEPLOYMENT_TARGET"
# Kept outside ThirdParty, whose files Xcode would copy into the app.
IDEVICE_STAMP_FILE="$REPO_ROOT/build/deps/idevice.stamp"

build_idevice() {
  if [[ -s "$IDEVICE_OUTPUT_DIR/libidevice_ffi.a" ]] &&
     [[ "$(cat "$IDEVICE_STAMP_FILE" 2>/dev/null)" == "$IDEVICE_STAMP" ]]; then
    echo "idevice $IDEVICE_REVISION is already built."
    return
  fi

  fetch_revision https://github.com/jkcoxson/idevice.git "$IDEVICE_REVISION" "$IDEVICE_BUILD_DIR"

  local rust_target="aarch64-apple-ios"
  local deployment_flag="-miphoneos-version-min=${IOS_DEPLOYMENT_TARGET}"

  if ! rustup target list --installed | grep -Fxq "$rust_target"; then
    rustup target add "$rust_target"
  fi

  IPHONEOS_DEPLOYMENT_TARGET="$IOS_DEPLOYMENT_TARGET" \
  RUSTFLAGS="${RUSTFLAGS:+$RUSTFLAGS }-C link-arg=${deployment_flag}" \
    cargo build --manifest-path "$IDEVICE_BUILD_DIR/ffi/Cargo.toml" \
    --target-dir "$IDEVICE_BUILD_DIR/target" --release --locked \
    --target "$rust_target" --no-default-features --features full,ring

  mkdir -p "$IDEVICE_OUTPUT_DIR"
  cp "$IDEVICE_BUILD_DIR/target/$rust_target/release/libidevice_ffi.a" "$IDEVICE_OUTPUT_DIR/"
  mkdir -p "$(dirname "$IDEVICE_STAMP_FILE")"
  print -r -- "$IDEVICE_STAMP" > "$IDEVICE_STAMP_FILE"
}

ZIPFOUNDATION_REVISION="e7048f0569f0ba37df26f8357f560b9d25e9a284" # ZIPFoundation 0.9.21
ZIPFOUNDATION_OUTPUT_DIR="$THIRD_PARTY_DIR/ZIPFoundation"
ZIPFOUNDATION_BUILD_DIR="$BUILD_DIR/ZIPFoundation"

build_zipfoundation() {
  fetch_revision https://github.com/weichsel/ZIPFoundation.git "$ZIPFOUNDATION_REVISION" "$ZIPFOUNDATION_BUILD_DIR"

  xcrun --sdk iphoneos swiftc \
    -target "arm64-apple-ios${REYNARD_DEPLOYMENT_TARGET_OVERRIDE:-$IOS_DEPLOYMENT_TARGET}" \
    -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" \
    -swift-version 5 -module-name ZIPFoundation \
    -O -whole-module-optimization \
    -emit-library -static -emit-module \
    -emit-module-path "$ZIPFOUNDATION_BUILD_DIR/ZIPFoundation.swiftmodule" \
    -o "$ZIPFOUNDATION_BUILD_DIR/libZIPFoundation.a" \
    "$ZIPFOUNDATION_BUILD_DIR"/Sources/ZIPFoundation/*.swift

  mkdir -p "$ZIPFOUNDATION_OUTPUT_DIR"
  rm -rf "$ZIPFOUNDATION_OUTPUT_DIR/ZIPFoundation.swiftmodule"
  cp -R "$ZIPFOUNDATION_BUILD_DIR"/{libZIPFoundation.a,ZIPFoundation.swiftmodule} "$ZIPFOUNDATION_OUTPUT_DIR/"
}

if [[ -z "$ONLY" || "$ONLY" == "idevice" ]]; then
  build_idevice
fi
if [[ -z "$ONLY" || "$ONLY" == "zipfoundation" ]]; then
  build_zipfoundation
fi
