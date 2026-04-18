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

# Input validation — fall back to defaults if empty
[ -z "$CODEC" ] && CODEC="pcm"
[ -z "$SAMPLEFORMAT" ] && SAMPLEFORMAT="48000:16:2"
[ -z "$BUFFER_MS" ] && BUFFER_MS="1000"

# Build sources list in a temp file — TCP is always present
SOURCES_FILE=$(mktemp)
trap 'rm -f "$SOURCES_FILE"' EXIT

echo "source = tcp://0.0.0.0:4953?name=tcp_stream" > "$SOURCES_FILE"

# Librespot source (managed by snapserver, no separate process needed)
if [ "$ENABLE_LIBRESPOT" = "true" ]; then
    echo "[snapcast] Enabling Librespot source (Spotify Connect)"
    # URL-encode credentials for safe URI embedding
    SPOTIFY_USERNAME_ENC=$(printf '%s' "$SPOTIFY_USERNAME" | jq -Rr @uri)
    SPOTIFY_PASSWORD_ENC=$(printf '%s' "$SPOTIFY_PASSWORD" | jq -Rr @uri)
    echo "source = librespot://librespot?name=Spotify&username=${SPOTIFY_USERNAME_ENC}&password=${SPOTIFY_PASSWORD_ENC}&bitrate=320&volume=100&sampleformat=44100:16:2" >> "$SOURCES_FILE"
fi

# AirPlay source (managed by snapserver via airplay:// source directive)
if [ "$ENABLE_AIRPLAY" = "true" ]; then
    echo "[snapcast] Enabling AirPlay source (shairport-sync)"
    AIRPLAY_DEVICE_NAME_ENC=$(printf '%s' "$AIRPLAY_DEVICE_NAME" | jq -Rr @uri)
    echo "source = airplay:///usr/bin/shairport-sync?name=AirPlay&devicename=${AIRPLAY_DEVICE_NAME_ENC}" >> "$SOURCES_FILE"
fi

# Log configured sources — redact credentials
echo "[snapcast] Configured sources:"
sed 's/\(password=\)[^&]*/\1***REDACTED***/g' "$SOURCES_FILE"

# Generate snapserver.conf from template
# Use sed 'r' for multi-line SOURCES, envsubst for scalar values
export SNAP_CODEC="$CODEC"
export SNAP_SAMPLEFORMAT="$SAMPLEFORMAT"
export SNAP_BUFFER="$BUFFER_MS"

sed -e "/%%SOURCES%%/{
    r ${SOURCES_FILE}
    d
}" "$TEMPLATE" | envsubst '${SNAP_CODEC} ${SNAP_SAMPLEFORMAT} ${SNAP_BUFFER}' > "$CONF"

rm -f "$SOURCES_FILE"

echo "[snapcast] Generated ${CONF}"

# Launch snapserver in foreground (PID 1)
echo "[snapcast] Starting snapserver"
exec snapserver --config "$CONF"
