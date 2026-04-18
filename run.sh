#!/bin/bash
set -euo pipefail

CONFIG="/data/options.json"
TEMPLATE="/snapserver.conf.template"
CONF="/config/snapserver.conf"

echo "[snapcast] Reading options from ${CONFIG}"

# Read options
ENABLE_LIBRESPOT=$(jq -r '.enable_librespot // false' "$CONFIG")
SPOTIFY_USERNAME=$(jq -r '.spotify_username // ""' "$CONFIG")
SPOTIFY_PASSWORD=$(jq -r '.spotify_password // ""' "$CONFIG")
ENABLE_AIRPLAY=$(jq -r '.enable_airplay // false' "$CONFIG")
AIRPLAY_DEVICE_NAME=$(jq -r '.airplay_device_name // "SnapCast"' "$CONFIG")
CODEC=$(jq -r '.codec // "pcm"' "$CONFIG")
SAMPLEFORMAT=$(jq -r '.sampleformat // "48000:16:2"' "$CONFIG")
BUFFER_MS=$(jq -r '.buffer_ms // 1000' "$CONFIG")

# Build sources list in a temp file — TCP is always present
SOURCES_FILE=$(mktemp)
trap "rm -f $SOURCES_FILE" EXIT

echo "source = tcp://0.0.0.0:4953?name=tcp_stream" > "$SOURCES_FILE"

# Librespot source (managed by snapserver, no separate process needed)
if [ "$ENABLE_LIBRESPOT" = "true" ]; then
    echo "[snapcast] Enabling Librespot source (Spotify Connect)"
    echo "source = librespot://librespot?name=Spotify&username=${SPOTIFY_USERNAME}&password=${SPOTIFY_PASSWORD}&bitrate=320&volume=100&sampleformat=44100:16:2" >> "$SOURCES_FILE"
fi

# AirPlay source (shairport-sync launched as background process)
if [ "$ENABLE_AIRPLAY" = "true" ]; then
    echo "[snapcast] Enabling AirPlay source (shairport-sync)"
    echo "source = airplay:///usr/bin/shairport-sync?name=AirPlay&devicename=${AIRPLAY_DEVICE_NAME}" >> "$SOURCES_FILE"
fi

echo "[snapcast] Configured sources:"
cat "$SOURCES_FILE"

# Generate snapserver.conf from template
# Use sed 'r' command for multi-line SOURCES replacement, then simple substitutions
sed -e "/%%SOURCES%%/{
    r ${SOURCES_FILE}
    d
}" \
    -e "s|%%CODEC%%|${CODEC}|g" \
    -e "s|%%SAMPLEFORMAT%%|${SAMPLEFORMAT}|g" \
    -e "s|%%BUFFER%%|${BUFFER_MS}|g" \
    "$TEMPLATE" > "$CONF"

rm -f "$SOURCES_FILE"

echo "[snapcast] Generated ${CONF}"

# Launch shairport-sync in background if AirPlay is enabled
if [ "$ENABLE_AIRPLAY" = "true" ]; then
    echo "[snapcast] Starting shairport-sync in background"
    shairport-sync -d -a "$AIRPLAY_DEVICE_NAME" || echo "[snapcast] WARNING: shairport-sync failed to start"
fi

# Launch snapserver in foreground (PID 1)
echo "[snapcast] Starting snapserver"
exec snapserver --config "$CONF"
