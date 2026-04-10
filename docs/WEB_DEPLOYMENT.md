# Web Deployment

## How It Works

Godot 4 exports to web as a WebAssembly build that runs in the browser. The engine compiles the entire game (GDScript, scenes, assets) into a `.wasm` binary plus a JavaScript loader and an HTML shell page. When a player visits the page, the browser downloads the files and runs the game in a canvas element — no plugins or installs needed.

## Export Output

The Godot "Web" export produces:

- `.html` — shell page that loads the game
- `.js` — JavaScript loader/glue code
- `.wasm` — compiled engine + game logic
- `.pck` — packed resource file (scenes, textures, scripts, data)

## Key Technical Details

- **Rendering**: Falls back from Vulkan to OpenGL ES 3.0 / WebGL 2 automatically in browsers
- **Save data**: `SaveSystem` uses `user://` paths, which Godot maps to IndexedDB in the browser — saves persist across sessions in the same browser
- **Input**: Mouse clicks and touch events both work (the `_is_press_event()` checks handle `InputEventMouseButton` and `InputEventScreenTouch`)
- **SVG assets**: All character portraits and furniture are SVGs, which Godot rasterizes at import time into textures — they ship as `.ctex` files in the `.pck`, so no runtime SVG rendering needed in the browser
- **Performance**: The lazy-loading approach (using `load()` instead of `preload()` for zones and UI panels) helps with web builds since it avoids a massive upfront download stall

## Building

1. Open the project in Godot
2. Go to Project > Export
3. Add or select the "Web" export preset
4. Click "Export Project" and choose an output directory
5. Or from the command line: `godot4 --export-release "Web"`

## Hosting

The output files can be hosted on any static web server. Requirements:

- The server must serve `.wasm` files with the `application/wasm` MIME type
- CORS headers may be needed if assets are served from a different domain
- SharedArrayBuffer requires these headers for threading support:
  - `Cross-Origin-Opener-Policy: same-origin`
  - `Cross-Origin-Embedder-Policy: require-corp`
