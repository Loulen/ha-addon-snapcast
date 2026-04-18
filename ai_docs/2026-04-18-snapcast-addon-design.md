# SnapCast Home Assistant Add-on — Design

## Context

Port direct du Docker `Loulen/docker-snapcast` en add-on HA local, style `claude-cron-addon` (Alpine, `init: false`, pas de s6-overlay). L'add-on fait tourner SnapCast server avec toutes les sources audio intégrées (monolithique).

## Architecture

```
HAOS (Raspberry Pi)
├── Supervisor
│   └── SnapCast addon (local_snapcast)
│       ├── /config/snapserver.conf  ← config persistante
│       ├── /data/                   ← données persistantes snapserver
│       ├── /audio/                  ← FIFOs pour sources pipe
│       └── run.sh                   ← lance les services + snapserver foreground
```

### Ports exposés

| Port | Usage |
|------|-------|
| 1704 | Streaming audio (snapclients s'y connectent) |
| 1705 | TCP JSON-RPC (contrôle/monitoring) |
| 1780 | HTTP + SnapWeb (UI web) |
| 4953 | Source TCP entrante (envoi audio) |

### Services internes

1. **snapserver** (toujours actif, foreground) — coeur du système
2. **librespot** (optionnel) — source Spotify Connect
3. **shairport-sync** (optionnel) — source AirPlay

### Sources audio configurées

- **TCP** (toujours actif) : `tcp://0.0.0.0:4953?name=tcp_stream` — priorité principale
- **Librespot** (optionnel) : `librespot://librespot?name=Spotify&username=...&password=...`
- **Shairport-sync** (optionnel) : `airplay:///usr/bin/shairport-sync?name=AirPlay`
- **Pipe** (optionnel) : `pipe:////audio/snapcast_fifo?name=Pipe`

## Config HA (config.yaml)

```yaml
name: SnapCast
version: "0.1.0"
slug: snapcast
description: Multi-room audio with SnapCast server
arch:
  - aarch64
startup: services
boot: auto
init: false
map:
  - config:rw
ports:
  1704/tcp: 1704
  1705/tcp: 1705
  1780/tcp: 1780
  4953/tcp: 4953
ports_description:
  1704/tcp: Audio streaming
  1705/tcp: TCP JSON-RPC
  1780/tcp: HTTP/SnapWeb
  4953/tcp: TCP audio input
options:
  enable_librespot: false
  spotify_username: ""
  spotify_password: ""
  enable_airplay: false
  airplay_device_name: "SnapCast"
  codec: "pcm"
  sampleformat: "48000:16:2"
  buffer_ms: 1000
schema:
  enable_librespot: bool
  spotify_username: str
  spotify_password: password
  enable_airplay: bool
  airplay_device_name: str
  codec: str
  sampleformat: str
  buffer_ms: int
```

## Dockerfile

Base Alpine (pas linuxserver, pas HA base image). Installe :
- `snapcast` (snapserver + snapweb)
- `librespot` (@testing)
- `shairport-sync` (@testing)
- `alsa-utils`

## run.sh — Entrypoint

1. Lit `/data/options.json` (injecté par HA Supervisor)
2. Génère `/config/snapserver.conf` à partir des options (si pas de conf custom existante, ou mode "managed")
3. Si `enable_airplay` : lance `shairport-sync` en background
4. Lance `snapserver` en foreground avec la conf générée
   - Librespot est géré directement par snapserver via la source `librespot://`

Note : pas besoin de lancer librespot séparément, snapserver le fork lui-même via la directive source.

## Critère d'acceptation principal

Depuis le PC de dev (`192.168.1.x`), envoyer un flux audio PCM via TCP sur le port 4953 du Raspberry Pi, et vérifier que :

1. Le flux est reçu par snapserver (visible dans l'API JSON-RPC et SnapWeb)
2. Le stream est actif et redistribuable aux clients

### Test automatisé

```bash
# Depuis le PC de dev :

# 1. Envoyer un tone de test en PCM 48000:16:2 via TCP
ffmpeg -f lavfi -i "sine=frequency=440:duration=10" \
  -f s16le -ar 48000 -ac 2 \
  tcp://192.168.1.147:4953

# 2. Pendant l'envoi, vérifier via l'API JSON-RPC que le stream est actif
curl -s -X POST -H "Content-Type: application/json" \
  -d '{"id":1,"jsonrpc":"2.0","method":"Server.GetStatus"}' \
  http://192.168.1.147:1705 | jq '.result.server.streams'

# Le stream "tcp_stream" doit apparaître avec status "playing"
```

### Test manuel (bonus)

Depuis un téléphone Android avec l'app SnapCast, se connecter au serveur et écouter le tone de 440Hz.
