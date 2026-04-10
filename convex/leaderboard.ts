import { query, internalMutation } from "./_generated/server";
import { v } from "convex/values";

const SKILL_NAMES = [
  "pathfinding",
  "scouting",
  "construction",
  "crafting",
  "reading",
  "investigation",
  "permissions",
  "plumbing",
] as const;

const ALL_BOARD_TYPES = ["total", ...SKILL_NAMES];

type SkillName = (typeof SKILL_NAMES)[number];

export const getLeaderboard = query({
  args: {
    boardType: v.string(),
    playerId: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const { boardType, playerId } = args;

    // Try cache first
    const cached = await ctx.db
      .query("leaderboard_cache")
      .withIndex("by_board_type", (q) => q.eq("boardType", boardType))
      .first();

    if (cached) {
      if (playerId) {
        return cached.entries.map((e: any) => ({
          ...e,
          isCurrentPlayer: e.playerId === playerId,
        }));
      }
      return cached.entries;
    }

    // Fall back to live query
    const allPlayers = await ctx.db.query("players").collect();

    let sorted;
    if (boardType === "total") {
      sorted = allPlayers.sort((a, b) => b.totalLevel - a.totalLevel);
    } else if (SKILL_NAMES.includes(boardType as SkillName)) {
      const skill = boardType as SkillName;
      sorted = allPlayers.sort(
        (a, b) => b.skillLevels[skill] - a.skillLevels[skill]
      );
    } else {
      return [];
    }

    const top50 = sorted.slice(0, 50);

    return top50.map((player, index) => ({
      rank: index + 1,
      puppyName: player.puppyName,
      growthStage: player.growthStage,
      activeTitle: player.activeTitle,
      value:
        boardType === "total"
          ? player.totalLevel
          : player.skillLevels[boardType as SkillName],
      playerId: player._id,
      isCurrentPlayer: playerId ? player._id === playerId : false,
    }));
  },
});

export const rebuildCache = internalMutation({
  args: {},
  handler: async (ctx) => {
    const allPlayers = await ctx.db.query("players").collect();
    const now = Date.now();

    for (const boardType of ALL_BOARD_TYPES) {
      let sorted;
      if (boardType === "total") {
        sorted = [...allPlayers].sort((a, b) => b.totalLevel - a.totalLevel);
      } else {
        const skill = boardType as SkillName;
        sorted = [...allPlayers].sort(
          (a, b) => b.skillLevels[skill] - a.skillLevels[skill]
        );
      }

      const top50 = sorted.slice(0, 50);
      const entries = top50.map((player, index) => ({
        rank: index + 1,
        puppyName: player.puppyName,
        growthStage: player.growthStage,
        activeTitle: player.activeTitle,
        value:
          boardType === "total"
            ? player.totalLevel
            : player.skillLevels[boardType as SkillName],
        playerId: player._id as string,
        isCurrentPlayer: false,
      }));

      // Upsert the cache entry
      const existing = await ctx.db
        .query("leaderboard_cache")
        .withIndex("by_board_type", (q) => q.eq("boardType", boardType))
        .first();

      if (existing) {
        await ctx.db.patch(existing._id, {
          entries,
          updatedAt: now,
        });
      } else {
        await ctx.db.insert("leaderboard_cache", {
          boardType,
          entries,
          updatedAt: now,
        });
      }
    }
  },
});
