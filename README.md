# SnapCast Add-on for Home Assistant

Multi-room audio server for Home Assistant, powered by [SnapCast](https://github.com/badaix/snapcast). Supports TCP audio input, Spotify Connect (via Librespot), and AirPlay (via shairport-sync).

## Installation

1. Go to **Settings** > **Add-ons** > **Add-on Store**
2. Click **...** (top right) > **Repositories**
3. Add: `https://github.com/llenoir/ha-addon-snapcast`
4. Find **SnapCast** in the store and click **Install**

## Configuration

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `enable_librespot` | bool | `false` | Enable Spotify Connect source |
| `spotify_username` | string | `""` | Spotify username (required if librespot enabled) |
| `spotify_password` | password | `""` | Spotify password |
| `enable_airplay` | bool | `false` | Enable AirPlay source (shairport-sync) |
| `airplay_device_name` | string | `"SnapCast"` | AirPlay device name visible on your network |
| `codec` | string | `"pcm"` | Audio codec (`pcm`, `flac`, `opus`, `vorbis`) |
| `sampleformat` | string | `"48000:16:2"` | Sample format (rate:bits:channels) |
| `buffer_ms` | int | `1000` | Stream buffer in milliseconds |

## Usage

### Sending audio via TCP

Send any audio to port 4953 using ffmpeg:

```bash
ffmpeg -i input.mp3 -f s16le -ar 48000 -ac 2 tcp://homeassistant.local:4953
```

### Connecting clients

Install a [SnapClient](https://github.com/badaix/snapcast) on each device you want to play audio on. Clients auto-discover the server on your network.

### SnapWeb UI

Access the built-in web interface at `http://homeassistant.local:1780` to manage groups and zones.

## Ports

| Port | Protocol | Description |
|------|----------|-------------|
| 1704 | TCP | Audio streaming (server to clients) |
| 1705 | TCP | JSON-RPC control |
| 1780 | HTTP | SnapWeb UI |
| 4953 | TCP | Audio input (send audio here) |
