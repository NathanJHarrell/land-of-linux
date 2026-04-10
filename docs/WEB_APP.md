# Land of Linux Web App

## What this adds

- A browser app shell in `web/`
- A live leaderboard section that fetches from the Convex HTTP API
- A local preview server at `scripts/serve_web.mjs`
- A dedicated Godot export target directory at `web/game/`

## Preview locally

```bash
npm run preview:web
```

Then open:

```text
http://localhost:4173
```

## Export the game into the shell

Use Godot's `Web` export through:

```bash
./scripts/export_web.sh
```

That script exports the web build directly into:

```text
web/game/
```

Recommended:

- Use a single-threaded web export for easier hosting
- Keep the Godot game and the JS shell on the same origin so the iframe load stays simple

## Leaderboard integration

The browser shell leaderboard uses the existing Convex HTTP routes:

- `GET /leaderboard/fetch?board_type=...`
- `POST /auth/login`
- `POST /leaderboard/sync`

Current backend files:

- `convex/http.ts`
- `convex/leaderboard.ts`
- `convex/players.ts`
- `convex/schema.ts`

The shell endpoint configuration lives in:

- `web/config.js`

Godot's in-game service still points here:

- `scripts/autoload/online_service.gd`

Keep those URLs in sync.

## Deployment shape

Deploy the contents of `web/` as a static site after the Godot export exists.
The leaderboard calls go directly to the Convex deployment.
