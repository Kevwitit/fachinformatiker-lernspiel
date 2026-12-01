// GET /api/leaderboard -> Top 100 (öffentlich, kurz im CDN gecacht)
import type { Config } from "@netlify/functions";
import { preflight, json, loadBoard, originBlocked, publicEntry, ranked } from "../lib/rangliste.mts";

export default async (req: Request) => {
  if (req.method === "OPTIONS") return preflight(req);
  if (originBlocked(req)) return json(req, { error: "Nicht erlaubt" }, 403);
  const list = ranked(await loadBoard());
  return json(
    req,
    { total: list.length, top: list.slice(0, 100).map(publicEntry), updated: Date.now() },
    200,
    {
      // Viele Abrufe (ganze Klasse, alle 10 s) landen im CDN statt in der Function
      "cache-control": "public, max-age=0, must-revalidate",
      "netlify-cdn-cache-control": "public, s-maxage=5, stale-while-revalidate=10",
    },
  );
};

export const config: Config = {
  path: "/api/leaderboard",
  method: ["GET", "OPTIONS"],
  rateLimit: { windowLimit: 600, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
