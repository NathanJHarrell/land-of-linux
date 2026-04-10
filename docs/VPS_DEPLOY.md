# VPS Deployment

## Files involved

- Godot export preset: `export_presets.cfg`
- Godot web export script: `scripts/export_web.sh`
- Static web shell: `web/`
- VPS deploy script: `scripts/deploy_web.sh`

## 1. Export the Godot game

```bash
./scripts/export_web.sh
```

Expected output:

- `web/game/index.html`
- `web/game/index.js`
- `web/game/index.wasm`
- any additional Godot web export files

## 2. Deploy the site to the VPS

```bash
DEPLOY_HOST=example.com \
DEPLOY_USER=deploy \
DEPLOY_PATH=/var/www/land-of-linux \
./scripts/deploy_web.sh
```

Optional variables:

- `DEPLOY_PORT=22`
- `SSH_KEY_PATH=~/.ssh/id_ed25519`
- `RSYNC_EXTRA_ARGS="--dry-run"`
- `SSH_EXTRA_ARGS="-o StrictHostKeyChecking=accept-new"`

## 3. Serve it from the VPS

A minimal nginx site can point its root at the deployed `web/` directory.

Example:

```nginx
server {
    listen 80;
    server_name landoflinux.example.com;

    root /var/www/land-of-linux;
    index index.html;

    location / {
        add_header Cross-Origin-Embedder-Policy "require-corp" always;
        add_header Cross-Origin-Opener-Policy "same-origin" always;
        add_header Cross-Origin-Resource-Policy "same-origin" always;
        try_files $uri $uri/ /index.html;
    }

    location ~* \\.(wasm|pck)$ {
        add_header Cache-Control "public, max-age=31536000, immutable";
        add_header Cross-Origin-Embedder-Policy "require-corp" always;
        add_header Cross-Origin-Opener-Policy "same-origin" always;
        add_header Cross-Origin-Resource-Policy "same-origin" always;
        types {
            application/wasm wasm;
            application/octet-stream pck;
        }
    }
}
```

For production hosting, serve the site over HTTPS. `localhost` is treated as a secure context during local testing, but a VPS domain is not.

## Leaderboard connection

The shell leaderboard fetches from:

- `web/config.js`

The Godot game fetches from:

- `scripts/autoload/online_service.gd`

Keep both pointed at the same Convex deployment.

Current configured endpoint:

- `https://accomplished-bird-15.convex.site`

## Notes

- The web shell already works without the game export; it will show a placeholder until `web/game/index.html` exists.
- The leaderboard is already reachable over the web backend.
- This preset is configured for a single-threaded web export, which is the safer default for browser hosting.
