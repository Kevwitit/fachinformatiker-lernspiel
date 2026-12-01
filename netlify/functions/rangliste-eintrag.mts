// POST /api/leaderboard/submit
//   {id, name, ticket, score, mode, stats:{distance, correct, wrong, coins}}  -> Lauf eintragen
//   {id, name, rename:true}                                                -> nur Namen setzen
import type { Config } from "@netlify/functions";
import {
  preflight, cleanName, foldName, implausible, isBanned, json, loadBoard, MAX_PLAYERS, originBlocked,
  parseStats, publicEntry, ranked, runStore, sameSecret, tagOf, validId, boardStore, BOARD_KEY,
  RULES, type Run,
} from "../lib/rangliste.mts";

export default async (req: Request) => {
  if (req.method === "OPTIONS") return preflight(req);
  if (req.method !== "POST") return json(req, { error: "Methode nicht erlaubt" }, 405);
  if (originBlocked(req)) return json(req, { error: "Nicht erlaubt" }, 403);
  const text = await req.text();
  if (text.length > 1000) return json(req, { error: "Anfrage zu groß" }, 413);
  let body: Record<string, unknown>;
  try {
    const parsed = JSON.parse(text);
    if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new Error();
    body = parsed;
  } catch {
    return json(req, { error: "Ungültiges JSON" }, 400);
  }

  const id = validId(body.id);
  if (!id) return json(req, { error: "Ungültige Spieler-ID" }, 400);
  const name = cleanName(body.name);
  if (!name) return json(req, { error: "Name nicht erlaubt (2–16 Zeichen, keine Beleidigungen)" }, 422);
  if (isBanned(id, name)) return json(req, { error: "Gesperrt" }, 403);

  const board = await loadBoard();
  // Namen sind eindeutig, damit sich niemand als jemand anderes ausgibt
  const taken = Object.entries(board.players)
    .some(([other, e]) => other !== id && foldName(e.name) === foldName(name));
  if (taken) return json(req, { error: "Name ist schon vergeben" }, 409);

  const old = board.players[id];

  if (body.rename === true) {
    if (old && old.name !== name) {
      old.name = name;
      await boardStore().setJSON(BOARD_KEY, board);
    }
    return json(req, { ok: true, tag: tagOf(id) });
  }

  // ---- Lauf eintragen: Ticket prüfen und sofort verbrauchen (kein Replay)
  const ticket = typeof body.ticket === "string" ? body.ticket : "";
  const runs = runStore();
  const run = (await runs.get(id, { type: "json" })) as Run | null;
  if (!run || !ticket || !sameSecret(run.ticket, ticket)) {
    return json(req, { error: "Kein gültiges Lauf-Ticket" }, 403);
  }
  await runs.delete(id);

  const elapsed = Date.now() - run.start;
  if (elapsed > RULES.maxRunSeconds * 1000 + 60_000) return json(req, { error: "Ticket abgelaufen" }, 403);
  if (body.mode !== run.mode) return json(req, { error: "Modus passt nicht zum Ticket" }, 400);

  const score = typeof body.score === "number" && Number.isInteger(body.score) ? body.score : -1;
  const stats = parseStats(body.stats);
  if (score < 0 || !stats) return json(req, { error: "Ungültige Laufdaten" }, 400);
  const why = implausible(score, stats, elapsed);
  if (why) {
    console.warn(`Abgelehnt (${tagOf(id)}): ${why}`);
    return json(req, { error: `Lauf nicht plausibel: ${why}` }, 422);
  }

  const now = Date.now();
  if (old) {
    old.name = name;
    if (score > old.score) Object.assign(old, { score, mode: run.mode, ts: now });
  } else if (score > 0) {
    if (Object.keys(board.players).length >= MAX_PLAYERS) {
      const weakest = ranked(board).at(-1);
      if (weakest && weakest.score >= score) return json(req, { ok: true, me: null, total: MAX_PLAYERS });
      if (weakest) delete board.players[weakest.id];
    }
    board.players[id] = { name, score, mode: run.mode, ts: now };
  }
  if (old || score > 0) await boardStore().setJSON(BOARD_KEY, board);

  const list = ranked(board);
  const me = list.find((e) => e.id === id);
  return json(req, { ok: true, total: list.length, me: me ? publicEntry(me) : null });
};

export const config: Config = {
  path: "/api/leaderboard/submit",
  method: ["POST", "OPTIONS"],
  rateLimit: { windowLimit: 60, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
