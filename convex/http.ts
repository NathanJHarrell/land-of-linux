import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server";
import { api } from "./_generated/api";

const http = httpRouter();

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

const jsonHeaders = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
};

// POST /auth/login — register or login a player
http.route({
  path: "/auth/login",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const body = await request.json();
    const playerId = await ctx.runMutation(api.players.register, {
      playerName: body.player_name,
    });
    return new Response(JSON.stringify({ player_id: playerId }), {
      headers: jsonHeaders,
    });
  }),
});

// OPTIONS /auth/login
http.route({
  path: "/auth/login",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, { headers: corsHeaders });
  }),
});

// POST /leaderboard/sync — sync player snapshot
http.route({
  path: "/leaderboard/sync",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const body = await request.json();
    const snap = body.snapshot;
    // Transform snake_case keys from Godot to camelCase for Convex
    const snapshot = {
      puppyName: snap.puppy_name ?? snap.puppyName ?? "",
      skillLevels: snap.skill_levels ?? snap.skillLevels ?? {},
      totalLevel: snap.total_level ?? snap.totalLevel ?? 8,
      growthStage: snap.growth_stage ?? snap.growthStage ?? "tiny_pup",
      titles: snap.titles ?? [],
      activeTitle: snap.active_title ?? snap.activeTitle ?? "Newborn Pup",
      bossKills: snap.boss_kills ?? snap.bossKills,
    };
    await ctx.runMutation(api.players.sync, {
      playerId: body.player_id,
      snapshot,
    });
    return new Response(JSON.stringify({ success: true }), {
      headers: jsonHeaders,
    });
  }),
});

// OPTIONS /leaderboard/sync
http.route({
  path: "/leaderboard/sync",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, { headers: corsHeaders });
  }),
});

// GET /leaderboard/fetch?board_type=total — get leaderboard
http.route({
  path: "/leaderboard/fetch",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url);
    const boardType = url.searchParams.get("board_type") || "total";
    const playerId = url.searchParams.get("player_id") || undefined;
    const entries = await ctx.runQuery(api.leaderboard.getLeaderboard, {
      boardType,
      playerId,
    });
    return new Response(JSON.stringify({ entries }), {
      headers: jsonHeaders,
    });
  }),
});

// OPTIONS /leaderboard/fetch
http.route({
  path: "/leaderboard/fetch",
  method: "OPTIONS",
  handler: httpAction(async () => {
    return new Response(null, { headers: corsHeaders });
  }),
});

export default http;
