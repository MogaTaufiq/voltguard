#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="VoltGuard"
BUNDLE_ID="dev.voltguard.app"
VERSION="0.1.0"
BUILD_NUMBER="1"

INSTALL=false
LAUNCH=false

for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=true ;;
    --open) LAUNCH=true ;;
    *)
      echo "Unknown option: $arg"
      echo "Usage: $0 [--install] [--open]"
      exit 1
      ;;
  esac
done

echo "==> Building ${APP_NAME} (release)..."
cd "$ROOT_DIR"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="${BIN_DIR}/${APP_NAME}"

if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: Built executable not found at $BIN_PATH"
  exit 1
fi

DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Render crisp .icns app icon using AppKit/CoreGraphics + iconutil
ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import Foundation

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

func renderIcon(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }

    let s = CGFloat(pixelSize)
    let inset = s * 0.05
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.23
    let bgPath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Layered Liquid Glass obsidian-emerald gradient
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let bgColors = [
        NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.19, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.11, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.09, green: 0.15, blue: 0.14, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: s * 0.15, y: s), end: CGPoint(x: s * 0.85, y: 0), options: [])
    }

    // Specular top-left glass refraction sheen
    let sheenColors = [
        NSColor.white.withAlphaComponent(0.28).cgColor,
        NSColor(calibratedRed: 0.56, green: 0.97, blue: 0.77, alpha: 0.08).cgColor,
        NSColor.clear.cgColor
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sheenColors, locations: [0.0, 0.45, 1.0]) {
        ctx.drawRadialGradient(
            sheen,
            startCenter: CGPoint(x: s * 0.28, y: s * 0.86),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.28, y: s * 0.86),
            endRadius: s * 0.68,
            options: []
        )
    }

    // Luminous emerald ambient core glow
    let glowColors = [
        NSColor(calibratedRed: 0.20, green: 0.91, blue: 0.58, alpha: 0.30).cgColor,
        NSColor.clear.cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.50, y: s * 0.46),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.50, y: s * 0.46),
            endRadius: s * 0.44,
            options: []
        )
    }
    ctx.restoreGState()

    // Specular glass rim highlight
    ctx.addPath(bgPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.28).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    // Shield path (flipped to AppKit bottom-left coordinates)
    let shield = CGMutablePath()
    shield.move(to: CGPoint(x: s * 0.50, y: s * 0.81))
    shield.addLine(to: CGPoint(x: s * 0.76, y: s * 0.71))
    shield.addLine(to: CGPoint(x: s * 0.76, y: s * 0.50))
    shield.addCurve(
        to: CGPoint(x: s * 0.50, y: s * 0.17),
        control1: CGPoint(x: s * 0.76, y: s * 0.34),
        control2: CGPoint(x: s * 0.64, y: s * 0.22)
    )
    shield.addCurve(
        to: CGPoint(x: s * 0.24, y: s * 0.50),
        control1: CGPoint(x: s * 0.36, y: s * 0.22),
        control2: CGPoint(x: s * 0.24, y: s * 0.34)
    )
    shield.addLine(to: CGPoint(x: s * 0.24, y: s * 0.71))
    shield.closeSubpath()

    let emerald = NSColor(calibratedRed: 0.18, green: 0.83, blue: 0.52, alpha: 1.0)
    ctx.addPath(shield)
    ctx.setFillColor(emerald.withAlphaComponent(0.16).cgColor)
    ctx.fillPath()

    ctx.addPath(shield)
    ctx.setStrokeColor(emerald.cgColor)
    ctx.setLineWidth(max(1.5, s * 0.036))
    ctx.setLineJoin(.round)
    ctx.strokePath()

    // Lightning bolt
    let bolt = CGMutablePath()
    bolt.move(to: CGPoint(x: s * 0.54, y: s * 0.71))
    bolt.addLine(to: CGPoint(x: s * 0.38, y: s * 0.48))
    bolt.addLine(to: CGPoint(x: s * 0.50, y: s * 0.48))
    bolt.addLine(to: CGPoint(x: s * 0.46, y: s * 0.29))
    bolt.addLine(to: CGPoint(x: s * 0.62, y: s * 0.52))
    bolt.addLine(to: CGPoint(x: s * 0.50, y: s * 0.52))
    bolt.closeSubpath()

    ctx.addPath(bolt)
    ctx.setFillColor(emerald.cgColor)
    ctx.fillPath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (size, filename) in sizes {
    if let png = renderIcon(pixelSize: size) {
        try? png.write(to: outputDir.appendingPathComponent(filename))
    }
}
SWIFT

if command -v iconutil >/dev/null 2>&1; then
  iconutil -c icns "$ICONSET_DIR" -o "${RESOURCES_DIR}/AppIcon.icns"
fi
rm -rf "$(dirname "$ICONSET_DIR")"

cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Built: ${APP_BUNDLE}"

if [[ "$INSTALL" == true ]]; then
  INSTALL_DIR="$HOME/Applications"
  mkdir -p "$INSTALL_DIR"
  rm -rf "${INSTALL_DIR}/${APP_NAME}.app"
  cp -R "$APP_BUNDLE" "${INSTALL_DIR}/${APP_NAME}.app"
  echo "==> Installed to: ${INSTALL_DIR}/${APP_NAME}.app"
  TARGET_APP="${INSTALL_DIR}/${APP_NAME}.app"
else
  TARGET_APP="$APP_BUNDLE"
fi

if [[ "$LAUNCH" == true ]]; then
  echo "==> Launching ${TARGET_APP}..."
  open "$TARGET_APP"
fi
