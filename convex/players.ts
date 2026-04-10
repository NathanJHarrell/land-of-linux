import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { internal } from "./_generated/api";

export const register = mutation({
  args: {
    playerName: v.string(),
  },
  handler: async (ctx, args) => {
    // Check if player already exists by name
    const existing = await ctx.db
      .query("players")
      .withIndex("by_player_name", (q) => q.eq("playerName", args.playerName))
      .first();

    if (existing) {
      return existing._id;
    }

    // Create new player with default values
    const playerId = await ctx.db.insert("players", {
      playerName: args.playerName,
      puppyName: args.playerName,
      growthStage: "tiny_pup",
      activeTitle: "Newborn Pup",
      skillLevels: {
        pathfinding: 1,
        scouting: 1,
        construction: 1,
        crafting: 1,
        reading: 1,
        investigation: 1,
        permissions: 1,
        plumbing: 1,
      },
      totalLevel: 8,
      titlesEarned: ["Newborn Pup"],
      bossKills: undefined,
      lastSync: Date.now(),
    });

    return playerId;
  },
});

export const sync = mutation({
  args: {
    playerId: v.id("players"),
    snapshot: v.object({
      puppyName: v.string(),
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
      growthStage: v.string(),
      titles: v.array(v.string()),
      activeTitle: v.string(),
      bossKills: v.optional(v.any()),
    }),
  },
  handler: async (ctx, args) => {
    const player = await ctx.db.get(args.playerId);
    if (!player) {
      throw new Error("Player not found");
    }

    await ctx.db.patch(args.playerId, {
      puppyName: args.snapshot.puppyName,
      skillLevels: args.snapshot.skillLevels,
      totalLevel: args.snapshot.totalLevel,
      growthStage: args.snapshot.growthStage,
      titlesEarned: args.snapshot.titles,
      activeTitle: args.snapshot.activeTitle,
      bossKills: args.snapshot.bossKills,
      lastSync: Date.now(),
    });

    // Trigger leaderboard cache rebuild
    await ctx.scheduler.runAfter(0, internal.leaderboard.rebuildCache, {});
  },
});

export const getPlayer = query({
  args: {
    playerId: v.id("players"),
  },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.playerId);
  },
});
