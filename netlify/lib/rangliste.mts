// Gemeinsame Logik der Rangliste (wird von den drei Functions importiert).
//
// Sicherheitskonzept (Kurzfassung, Details in SECURITY.md):
//  - Spieler-ID ist ein 128-Bit-Zufallswert und wirkt wie ein Passwort.
//    Sie wird nie ausgegeben, öffentlich ist nur ein Hash-Kürzel (tag).
//  - Jeder Lauf braucht ein Einmal-Ticket vom Server (/start). Der Server
//    merkt sich die Startzeit; die Punkte müssen zur echten Laufzeit passen.
//  - Tickets gelten nur einmal und höchstens 45 Minuten.
//  - Plausibilitätsgrenzen aus den Spielregeln (Tempo, Multiplikator, Boni).
//  - Rate-Limits pro IP direkt an der Netlify-Edge (IPs werden nicht gespeichert).
//  - Namen eindeutig, gefiltert, Sperrliste im Repo.
import { getStore } from "@netlify/blobs";
import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { sperrliste } from "./sperrliste.mts";

export const BOARD_KEY = "board-v1";
export const MAX_PLAYERS = 2000;
export const MAX_SCORE = 5_000_000;
export const MODES = new Set(["ap1", "ap2", "mix", "rechnen"]);

// Spielregeln aus lib/game/engine.dart (großzügig aufgerundet):
// Tempo max. 32 m/s, Multiplikator max. (1 + 8·0,25)·2 = 6,
// Streckenpunkte = Strecke · 0,5 · Multiplikator  ->  max. 3 Punkte pro Meter,
// richtige Antwort max. 250 · 6 = 1500, Münze max. 5 · 2 = 10 Punkte,
// eine Frage frühestens alle ~7 s, Countdown 3 s.
export const RULES = {
  maxSpeed: 33,
  pointsPerMeter: 3,
  pointsPerCorrect: 1500,
  pointsPerCoin: 10,
  secondsPerQuestion: 5,
  coinsPerSecond: 10,
  countdown: 3,
  minRunSeconds: 8,
  maxRunSeconds: 45 * 60,
};

const ALLOWED_ORIGINS = new Set([
  "https://fachinformatiker-lernspiel.netlify.app",
  "http://localhost:8080",
]);

const BLOCKED = [
  "nazi", "hitler", "heil", "fick", "fuck", "hure", "nutte", "wichser", "fotze",
  "schwuchtel", "spast", "missgeburt", "nigg", "neger", "kanake", "bitch", "cunt",
  "arschloch", "hurensohn", "vergewalt", "admin", "moderator", "lehrer", "system",
];

export type Entry = { name: string; score: number; mode: string; ts: number };
export type Board = { players: Record<string, Entry> };
export type Run = { ticket: string; mode: string; start: number };

export function headers(req: Request, extra: Record<string, string> = {}) {
  const h: Record<string, string> = {
    "content-type": "application/json; charset=utf-8",
    "x-content-type-options": "nosniff",
    "cache-control": "no-store",
    vary: "Origin",
    ...extra,
  };
  const origin = req.headers.get("origin");
  // Nur die eigene Seite darf aus dem Browser zugreifen. Die installierten
  // Apps senden keinen Origin-Header und sind davon nicht betroffen.
  if (origin && ALLOWED_ORIGINS.has(origin)) {
    h["access-control-allow-origin"] = origin;
    h["access-control-allow-methods"] = "GET, POST, OPTIONS";
    h["access-control-allow-headers"] = "content-type";
    h["access-control-max-age"] = "600";
  }
  return h;
}

/** Antwort auf CORS-Vorabanfragen (ohne Body, sonst wirft Response bei 204). */
export function preflight(req: Request) {
  return new Response(null, { status: 204, headers: headers(req) });
}

export function json(req: Request, data: unknown, status = 200, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(data), { status, headers: headers(req, extra) });
}

/** Fremde Webseiten werden abgewiesen (Schutz gegen Missbrauch über Besucher-Browser). */
export function originBlocked(req: Request) {
  const origin = req.headers.get("origin");
  return origin !== null && !ALLOWED_ORIGINS.has(origin);
}

export function boardStore() {
  return getStore({ name: "rangliste", region: "eu-central-1", consistency: "strong" });
}

export function runStore() {
  return getStore({ name: "rangliste-laeufe", region: "eu-central-1", consistency: "strong" });
}

export async function loadBoard(): Promise<Board> {
  const b = (await boardStore().get(BOARD_KEY, { type: "json" })) as Board | null;
  return b && typeof b.players === "object" && b.players !== null ? b : { players: {} };
}

export function validId(v: unknown): string | null {
  return typeof v === "string" && /^[a-f0-9]{32,64}$/.test(v) ? v : null;
}

export function newTicket() {
  return randomBytes(24).toString("hex");
}

export function sameSecret(a: string, b: string) {
  const x = Buffer.from(a), y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}

/** Öffentliches Kürzel der Spieler-ID (nicht umkehrbar). */
export function tagOf(id: string) {
  return createHash("sha256").update(id).digest("hex").slice(0, 12);
}

export function cleanName(raw: unknown): string | null {
  if (typeof raw !== "string" || raw.length > 64) return null;
  const name = raw.normalize("NFC").replace(/\s+/g, " ").trim();
  if (name.length < 2 || name.length > 16) return null;
  if (!/^[\p{L}\p{N} _.\-]+$/u.test(name)) return null;
  const flat = foldName(name)
    .replace(/0/g, "o").replace(/1/g, "i").replace(/3/g, "e").replace(/4/g, "a").replace(/5/g, "s");
  if (BLOCKED.some((w) => flat.includes(w))) return null;
  return name;
}

/** Vergleichsform: klein, ohne Leer- und Sonderzeichen (gegen „K e v“ vs. „Kev“). */
export function foldName(name: string) {
  return name.toLowerCase().normalize("NFKD").replace(/[^\p{L}\p{N}]/gu, "");
}

export function isBanned(id: string, name: string) {
  return sperrliste.tags.includes(tagOf(id)) ||
    sperrliste.names.some((n) => foldName(n) === foldName(name));
}

export function ranked(board: Board) {
  return Object.entries(board.players)
    .filter(([id, e]) => !isBanned(id, e.name))
    .sort(([, a], [, b]) => b.score - a.score || a.ts - b.ts)
    .map(([id, e], i) => ({ id, rank: i + 1, ...e }));
}

export function publicEntry(e: ReturnType<typeof ranked>[number]) {
  return { rank: e.rank, name: e.name, score: e.score, mode: e.mode, ts: e.ts, tag: tagOf(e.id) };
}

type Stats = { distance: number; correct: number; wrong: number; coins: number };

function int(v: unknown, max: number): number | null {
  return typeof v === "number" && Number.isInteger(v) && v >= 0 && v <= max ? v : null;
}

export function parseStats(v: unknown): Stats | null {
  if (typeof v !== "object" || v === null) return null;
  const o = v as Record<string, unknown>;
  const distance = int(o.distance, 200_000);
  const correct = int(o.correct, 2000);
  const wrong = int(o.wrong, 2000);
  const coins = int(o.coins, 100_000);
  if (distance === null || correct === null || wrong === null || coins === null) return null;
  return { distance, correct, wrong, coins };
}

/**
 * Prüft, ob Punkte und Laufdaten zur echten Laufzeit passen.
 * Gibt null zurück, wenn alles plausibel ist, sonst den Grund.
 */
export function implausible(score: number, s: Stats, elapsedMs: number): string | null {
  const t = Math.min(elapsedMs / 1000, RULES.maxRunSeconds) - RULES.countdown;
  if (t < RULES.minRunSeconds) return "Lauf zu kurz";
  if (score > MAX_SCORE) return "Punkte zu hoch";
  if (s.distance > RULES.maxSpeed * t + 50) return "Strecke passt nicht zur Zeit";
  if (s.correct + s.wrong > t / RULES.secondsPerQuestion + 2) return "Zu viele Antworten für die Zeit";
  if (s.coins > RULES.coinsPerSecond * t + 5 * s.correct + 10) return "Zu viele Münzen für die Zeit";
  const max = RULES.pointsPerMeter * s.distance + RULES.pointsPerCorrect * s.correct +
    RULES.pointsPerCoin * s.coins + 50;
  if (score > max) return "Punkte passen nicht zum Lauf";
  return null;
}
