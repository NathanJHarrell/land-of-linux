import { appConfig } from "./config.js";
import { createLeaderboardController } from "./leaderboard.js";

const navButtons = Array.from(document.querySelectorAll("[data-panel]"));
const heroPanelButtons = Array.from(document.querySelectorAll("[data-open-panel]"));
const panels = Array.from(document.querySelectorAll("[data-panel-id]"));
const gameStatusEl = document.querySelector("#game-status");
const gameFrameEl = document.querySelector("#game-frame");
const gameFrameWrapEl = document.querySelector("#game-frame-wrap");
const gamePlaceholderEl = document.querySelector("#game-placeholder");
const gamePlaceholderTitleEl = gamePlaceholderEl?.querySelector("h3");
const gamePlaceholderTextEl = gamePlaceholderEl?.querySelector("p");
const gamePlaceholderStepsEl = gamePlaceholderEl?.querySelector("ol");
const reloadGameButton = document.querySelector("#reload-game-button");

let gameLoaded = false;
let gameLoading = false;

const leaderboard = createLeaderboardController({
  boardListEl: document.querySelector("#leaderboard-board-list"),
  titleEl: document.querySelector("#leaderboard-title"),
  statusEl: document.querySelector("#leaderboard-status"),
  bodyEl: document.querySelector("#leaderboard-body"),
  emptyEl: document.querySelector("#leaderboard-empty"),
  refreshButton: document.querySelector("#refresh-leaderboard-button")
});

function setActivePanel(panelId) {
  for (const button of navButtons) {
    button.classList.toggle("is-active", button.dataset.panel === panelId);
  }

  for (const panel of panels) {
    panel.classList.toggle("is-active", panel.dataset.panelId === panelId);
  }

  if (panelId === "play") {
    void ensureGameLoaded();
  }

  if (panelId === "leaderboard") {
    leaderboard.activate();
  }
}

async function probeGameBuild() {
  const response = await fetch(appConfig.gameUrl, {
    method: "GET",
    headers: {
      Accept: "text/html"
    }
  });

  if (!response.ok) {
    throw new Error(`Game export not found at ${appConfig.gameUrl}`);
  }
}

function showGamePlaceholder(title, text, steps = []) {
  gameFrameEl.removeAttribute("src");
  gameFrameWrapEl.hidden = true;
  gamePlaceholderEl.hidden = false;
  gameLoaded = false;

  if (gamePlaceholderTitleEl) {
    gamePlaceholderTitleEl.textContent = title;
  }

  if (gamePlaceholderTextEl) {
    gamePlaceholderTextEl.innerHTML = text;
  }

  if (gamePlaceholderStepsEl) {
    gamePlaceholderStepsEl.innerHTML = steps.map((step) => `<li>${step}</li>`).join("");
  }
}

async function ensureGameLoaded(forceReload = false) {
  if (gameLoading) {
    return;
  }

  if (gameLoaded && !forceReload) {
    return;
  }

  gameLoading = true;
  gameStatusEl.textContent = "Checking for a playable web export...";

  try {
    if (window.location.protocol === "file:") {
      showGamePlaceholder(
        "Open This Over HTTP",
        "The web build is present, but <code>file://</code> loading will not work for the Godot export. Open this site through a local web server instead.",
        [
          "For the source shell: run <code>npm run preview:web</code> and open <code>http://127.0.0.1:4173</code>.",
          "For the deployed copy: run <code>WEB_ROOT=/home/nate/land-of-linux/deploy/local-web PORT=4181 npm run preview:web</code> and open <code>http://127.0.0.1:4181</code>.",
          "Do not open <code>web/index.html</code> directly with a <code>file://</code> URL."
        ]
      );
      gameStatusEl.textContent = "The browser shell must be opened over HTTP, not file://.";
      return;
    }

    await probeGameBuild();
    gameFrameEl.src = `${appConfig.gameUrl}${forceReload ? `?t=${Date.now()}` : ""}`;
    gameFrameWrapEl.hidden = false;
    gamePlaceholderEl.hidden = true;
    gameStatusEl.textContent = "Game export found. Loading the browser build now.";
    gameLoaded = true;
  } catch (error) {
    showGamePlaceholder(
      "Web Build Not Found Yet",
      "Export the Godot project to <code>web/game/index.html</code>, then reload this panel.",
      [
        "Open the project in Godot.",
        "Create a <code>Web</code> export preset.",
        "Set the export path to <code>web/game/index.html</code>.",
        "Use a single-threaded export for simpler hosting."
      ]
    );
    gameStatusEl.textContent = error instanceof Error ? error.message : "Unable to find the game export.";
  } finally {
    gameLoading = false;
  }
}

for (const button of navButtons) {
  button.addEventListener("click", () => {
    setActivePanel(button.dataset.panel);
  });
}

for (const button of heroPanelButtons) {
  button.addEventListener("click", () => {
    setActivePanel(button.dataset.openPanel);
  });
}

reloadGameButton.addEventListener("click", () => {
  void ensureGameLoaded(true);
});

setActivePanel("play");
