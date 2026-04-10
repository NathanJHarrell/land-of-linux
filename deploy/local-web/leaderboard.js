import { appConfig } from "./config.js";

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

export function createLeaderboardController({
  boardListEl,
  titleEl,
  statusEl,
  bodyEl,
  emptyEl,
  refreshButton
}) {
  const state = {
    activeBoard: "total",
    loaded: false,
    loading: false
  };

  function renderBoardButtons() {
    boardListEl.innerHTML = "";
    for (const board of appConfig.leaderboardBoards) {
      const button = document.createElement("button");
      button.type = "button";
      button.className = "board-chip" + (board.id === state.activeBoard ? " is-active" : "");
      button.textContent = board.label;
      button.addEventListener("click", () => {
        state.activeBoard = board.id;
        renderBoardButtons();
        void fetchBoard();
      });
      boardListEl.appendChild(button);
    }
  }

  function renderRows(entries) {
    bodyEl.innerHTML = entries
      .map((entry) => {
        const rank = Number(entry.rank ?? 0);
        const puppyName = escapeHtml(entry.puppyName ?? "Unknown Pup");
        const growthStage = escapeHtml(entry.growthStage ?? "unknown");
        const activeTitle = escapeHtml(entry.activeTitle ?? "");
        const value = Number(entry.value ?? 0);

        return `
          <tr>
            <td class="leaderboard-rank">#${rank}</td>
            <td>${puppyName}</td>
            <td class="leaderboard-stage">${growthStage.replaceAll("_", " ")}</td>
            <td>${activeTitle}</td>
            <td>${value}</td>
          </tr>
        `;
      })
      .join("");
  }

  async function fetchBoard() {
    if (state.loading) {
      return;
    }

    state.loading = true;
    const selectedBoard = appConfig.leaderboardBoards.find((board) => board.id === state.activeBoard);
    titleEl.textContent = selectedBoard?.label ?? state.activeBoard;
    statusEl.textContent = `Loading ${titleEl.textContent}...`;

    try {
      const response = await fetch(
        `${appConfig.leaderboardApiBaseUrl}/leaderboard/fetch?board_type=${encodeURIComponent(state.activeBoard)}`,
        { headers: { Accept: "application/json" } }
      );

      if (!response.ok) {
        throw new Error(`Leaderboard request failed with ${response.status}`);
      }

      const payload = await response.json();
      const entries = Array.isArray(payload.entries) ? payload.entries : [];

      renderRows(entries);
      emptyEl.hidden = entries.length > 0;
      statusEl.textContent = entries.length > 0
        ? `Showing ${entries.length} ranked entries from the live web board.`
        : "No entries available yet.";
      state.loaded = true;
    } catch (error) {
      bodyEl.innerHTML = "";
      emptyEl.hidden = false;
      emptyEl.textContent = "Unable to reach the leaderboard service right now.";
      statusEl.textContent = error instanceof Error ? error.message : "Unknown leaderboard error.";
    } finally {
      state.loading = false;
    }
  }

  refreshButton.addEventListener("click", () => {
    void fetchBoard();
  });

  renderBoardButtons();

  return {
    activate() {
      if (!state.loaded) {
        void fetchBoard();
      }
    },
    refresh() {
      void fetchBoard();
    }
  };
}
