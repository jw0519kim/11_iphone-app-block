// Shared rules and helpers (same values as Sources/TargetApp.swift on iPhone).

export const RULES = {
  requiredSeconds: 60, // minimum 1 minute on the journal screen (focused tab only)
  requiredChars: 50,   // minimum 50 characters, whitespace excluded
  // After "Yes" the user picks how long the site stays open (1 min … 2 h 59 min).
  minPassMinutes: 1,
  maxPassMinutes: 179,
  defaultPassMinutes: 10,
};

export function clampPass(minutes) {
  const m = Math.round(Number(minutes));
  if (!Number.isFinite(m)) return RULES.defaultPassMinutes;
  return Math.min(Math.max(m, RULES.minPassMinutes), RULES.maxPassMinutes);
}

/** 75 → "1 h 15 min", 5 → "5 min", 120 → "2 h" (same as iPhone formatMinutes). */
export function formatMinutes(minutes) {
  const h = Math.floor(minutes / 60), m = minutes % 60;
  if (h === 0) return `${m} min`;
  if (m === 0) return `${h} h`;
  return `${h} h ${m} min`;
}

/** Sites to intercept. Add more here (rule ids must be unique). */
export const TARGETS = {
  youtube: {
    name: "YouTube",
    ruleId: 1,
    hosts: ["youtube.com", "youtu.be"],
    home: "https://www.youtube.com/",
  },
  instagram: {
    name: "Instagram",
    ruleId: 2,
    hosts: ["instagram.com"],
    home: "https://www.instagram.com/",
  },
};

export const DEFAULT_SETTINGS = {
  saveNoteFiles: true,                 // write each entry as a .txt file
  notesFolder: "Before Opening Apps",  // sub-folder inside the browser's download folder
};

/** Character count excluding whitespace (prevents padding with spaces). */
export function meaningfulCharCount(text) {
  return [...text.replace(/\s/g, "")].length;
}

/** "https://m.youtube.com/watch?v=..." → "youtube" (or null). */
export function appForUrl(url) {
  let host;
  try {
    host = new URL(url).hostname.toLowerCase();
  } catch {
    return null;
  }
  for (const [key, t] of Object.entries(TARGETS)) {
    if (t.hosts.some((h) => host === h || host.endsWith("." + h))) return key;
  }
  return null;
}

/** Match patterns for chrome.tabs.query / scripting. */
export function urlPatterns() {
  return Object.values(TARGETS).flatMap((t) => t.hosts.map((h) => `*://*.${h}/*`));
}

const pad = (n) => String(n).padStart(2, "0");

/** e.g. "2026-11-28 14:05 YouTube" (same as the iPhone note title). */
export function noteTitle(date, app) {
  const d = new Date(date);
  const stamp = `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
  return `${stamp} ${TARGETS[app]?.name ?? app}`;
}

export function noteBody(entry) {
  const decision = entry.decision === "opened" ? "Opened" : "Did not open";
  return [
    noteTitle(entry.date, entry.app),
    "",
    entry.text,
    "",
    "─────",
    `Decision: ${decision} · Time spent: ${entry.secondsSpent}s`,
    "",
  ].join("\r\n");
}
