# Web Export Target

The export script writes the Godot web build directly into this directory.

Run:

```bash
./scripts/export_web.sh
```

Expected extracted output:
- `web/game/index.html`
- `web/game/index.js`
- `web/game/index.wasm`
- additional Godot export files as generated

The JS shell in `web/index.html` loads `./game/index.html` into an iframe.
