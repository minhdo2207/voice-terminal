#!/bin/bash
# Build MeetingNotes Mac app, wrap in .app bundle, and launch.
# Requires macOS 14+ and Swift 5.9+ (Xcode installed).

set -e
cd "$(dirname "$0")"

echo "→ Building..."
swift build

APP_DIR=./MeetingNotes.app
echo "→ Creating .app bundle at $APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp .build/arm64-apple-macosx/debug/MeetingNotes "$APP_DIR/Contents/MacOS/MeetingNotes"
cp Info.plist "$APP_DIR/Contents/Info.plist"

echo "→ Ad-hoc code signing"
codesign --force --deep --sign - "$APP_DIR" 2>&1 | tail -1

# Kill any running instance
pkill -f "MeetingNotes.app/Contents/MacOS" 2>/dev/null || true
sleep 1

echo "→ Launching MeetingNotes"
open "$APP_DIR"
sleep 1
osascript -e 'tell application "MeetingNotes" to activate' 2>/dev/null || true

echo ""
echo "✅ MeetingNotes is running. Check the Dock."
echo ""
echo "Next steps:"
echo "  1. Settings → paste Anthropic API key (or use OAuth — see README)"
echo "  2. Settings → choose transcription language"
echo "  3. Record tab → click the red button to start recording"
