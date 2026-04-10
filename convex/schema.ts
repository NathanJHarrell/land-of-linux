import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

export default defineSchema({
  players: defineTable({
    playerName: v.string(),
    puppyName: v.string(),
    growthStage: v.string(),
    activeTitle: v.string(),
    skillLevels: v.object({
      pathfinding: v.number(),
      scouting: v.number(),
      construction: v.number(),
      crafting: v.number(),
      reading: v.number(),
      investigation: v.number(),
      permissions: v.number(),
      plumbing: v.number(),
    }),
    totalLevel: v.number(),
    titlesEarned: v.array(v.string()),
    bossKills: v.optional(v.any()),
    lastSync: v.number(),
  })
    .index("by_total_level", ["totalLevel"])
    .index("by_player_name", ["playerName"]),

  leaderboard_cache: defineTable({
    boardType: v.string(),
    entries: v.array(
      v.object({
        rank: v.number(),
        puppyName: v.string(),
        growthStage: v.string(),
        activeTitle: v.string(),
        value: v.number(),
        playerId: v.string(),
        isCurrentPlayer: v.optional(v.boolean()),
      })
    ),
    updatedAt: v.number(),
  }).index("by_board_type", ["boardType"]),
});
