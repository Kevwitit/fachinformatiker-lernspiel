// Gemeinsame Rangliste für alle Versionen des Spiels (Browser, Windows,
// Mac, Linux, Android). Gespeichert werden nur: zufällige Spieler-ID,
// selbst gewählter Spitzname, bester Punktestand, Modus und Zeitpunkt.
// Keine E-Mail, kein echter Name, keine IP-Adresse.
//
// GET  /api/leaderboard?id=<spieler-id>   -> Top 100 + eigener Platz
// POST /api/leaderboard  {id, name, score, mode}
import { getStore } from "@netlify/blobs";
import type { Config } from "@netlify/functions";

const KEY = "board-v1";
const MAX_PLAYERS = 2000;
const MAX_SCORE = 10_000_000;
const MIN_GAP_MS = 4_000; // höchstens ein Eintrag alle 4 Sekunden pro Spieler
const MODES = new Set(["ap1", "ap2", "mix", "rechnen"]);

// Grober Filter gegen Beleidigungen im Spitznamen (Kleinbuchstaben, ohne Leerzeichen)
const BLOCKED = [
  "nazi", "hitler", "heil", "fick", "fuck", "hure", "nutte", "wichser", "fotze",
  "schwuchtel", "spast", "missgeburt", "nigg", "neger", "kanake", "bitch", "cunt",
  "arschloch", "hurensohn", "vergewalt", "admin", "moderator",
];

type Entry = { name: string; score: number; mode: string; ts: number };
type Board = { players: Record<string, Entry> };

const CORS = {
  "access-control-allow-origin": "*",
  "access-control-allow-methods": "GET, POST, OPTIONS",
  "access-control-allow-headers": "content-type",
  "cache-control": "no-store",
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...CORS, "content-type": "application/json; charset=utf-8" },
  });
}

function store() {
  // Gleiche Region wie beim Spielstand, sonst landet man im leeren Standard-Speicher
  return getStore({ name: "rangliste", region: "eu-central-1", consistency: "strong" });
}

async function loadBoard(): Promise<Board> {
  const b = (await store().get(KEY, { type: "json" })) as Board | null;
  return b && typeof b.players === "object" ? b : { players: {} };
}

/** Gibt den bereinigten Namen zurück oder null, wenn er nicht erlaubt ist. */
export function cleanName(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const name = raw.normalize("NFC").replace(/\s+/g, " ").trim();
  if (name.length < 2 || name.length > 16) return null;
  if (!/^[\p{L}\p{N} _.\-]+$/u.test(name)) return null;
  const flat = name.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "")
    .replace(/0/g, "o").replace(/1/g, "i").replace(/3/g, "e").replace(/4/g, "a").replace(/5/g, "s");
  if (BLOCKED.some((w) => flat.includes(w))) return null;
  return name;
}

function ranked(board: Board) {
  return Object.entries(board.players)
    .sort(([, a], [, b]) => b.score - a.score || a.ts - b.ts)
    .map(([id, e], i) => ({ id, rank: i + 1, ...e }));
}

function publicView(list: ReturnType<typeof ranked>, me: string | null) {
  const mine = me ? list.find((e) => e.id === me) : undefined;
  // Die IDs der anderen werden nicht herausgegeben
  const strip = (e: (typeof list)[number]) => ({
    rank: e.rank, name: e.name, score: e.score, mode: e.mode, ts: e.ts, me: e.id === me,
  });
  return {
    total: list.length,
    top: list.slice(0, 100).map(strip),
    me: mine ? strip(mine) : null,
    updated: Date.now(),
  };
}

export default async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });

  if (req.method === "GET") {
    const me = new URL(req.url).searchParams.get("id");
    return json(publicView(ranked(await loadBoard()), me));
  }

  if (req.method !== "POST") return json({ error: "Methode nicht erlaubt" }, 405);

  const text = await req.text();
  if (text.length > 1000) return json({ error: "Anfrage zu groß" }, 413);
  let body: { id?: unknown; name?: unknown; score?: unknown; mode?: unknown };
  try {
    body = JSON.parse(text);
  } catch {
    return json({ error: "Ungültiges JSON" }, 400);
  }

  const id = typeof body.id === "string" && /^[a-f0-9]{16,64}$/.test(body.id) ? body.id : null;
  if (!id) return json({ error: "Ungültige Spieler-ID" }, 400);
  const name = cleanName(body.name);
  if (!name) return json({ error: "Name nicht erlaubt (2–16 Zeichen, keine Beleidigungen)" }, 422);
  const score = typeof body.score === "number" ? Math.floor(body.score) : NaN;
  if (!Number.isFinite(score) || score < 0 || score > MAX_SCORE) {
    return json({ error: "Ungültiger Punktestand" }, 400);
  }
  const mode = typeof body.mode === "string" && MODES.has(body.mode) ? body.mode : "mix";

  const board = await loadBoard();
  const old = board.players[id];
  const now = Date.now();
  if (old && now - old.ts < MIN_GAP_MS && score > 0) {
    return json({ error: "Zu viele Einträge, kurz warten" }, 429);
  }

  if (old) {
    old.name = name; // Namensänderung gilt sofort
    if (score > old.score) {
      old.score = score;
      old.mode = mode;
      old.ts = now;
    }
  } else if (score > 0) {
    if (Object.keys(board.players).length >= MAX_PLAYERS) {
      // Platz schaffen: schwächsten Eintrag entfernen
      const weakest = ranked(board).at(-1);
      if (weakest && weakest.score >= score) return json(publicView(ranked(board), null));
      if (weakest) delete board.players[weakest.id];
    }
    board.players[id] = { name, score, mode, ts: now };
  }

  await store().setJSON(KEY, board);
  return json(publicView(ranked(board), id));
};

export const config: Config = { path: "/api/leaderboard" };
