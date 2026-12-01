// POST /api/leaderboard/start {id, mode} -> {ticket}
// Ein Ticket pro Lauf. Der Server merkt sich die Startzeit.
import type { Config } from "@netlify/functions";
import { preflight, json, MODES, newTicket, originBlocked, runStore, validId, type Run } from "../lib/rangliste.mts";

export default async (req: Request) => {
  if (req.method === "OPTIONS") return preflight(req);
  if (req.method !== "POST") return json(req, { error: "Methode nicht erlaubt" }, 405);
  if (originBlocked(req)) return json(req, { error: "Nicht erlaubt" }, 403);
  const text = await req.text();
  if (text.length > 300) return json(req, { error: "Anfrage zu groß" }, 413);
  let body: { id?: unknown; mode?: unknown };
  try {
    body = JSON.parse(text);
  } catch {
    return json(req, { error: "Ungültiges JSON" }, 400);
  }
  const id = validId(body.id);
  if (!id) return json(req, { error: "Ungültige Spieler-ID" }, 400);
  const mode = typeof body.mode === "string" && MODES.has(body.mode) ? body.mode : null;
  if (!mode) return json(req, { error: "Modus zählt nicht für die Rangliste" }, 400);

  const store = runStore();
  const old = (await store.get(id, { type: "json" })) as Run | null;
  if (old && Date.now() - old.start < 3000) return json(req, { error: "Zu schnell" }, 429);
  const run: Run = { ticket: newTicket(), mode, start: Date.now() };
  await store.setJSON(id, run); // ersetzt einen alten, nicht beendeten Lauf
  return json(req, { ticket: run.ticket });
};

export const config: Config = {
  path: "/api/leaderboard/start",
  method: ["POST", "OPTIONS"],
  rateLimit: { windowLimit: 60, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
