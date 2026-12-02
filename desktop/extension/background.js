// MindGate for Desktop — background service worker.
//
// Layer 1 (declarativeNetRequest): any top-level load of youtube.com / instagram.com is
//   redirected to gate.html BEFORE the page loads, so nothing plays. The rule for a site is
//   removed only while that site has a valid pass ("Yes", for the time the user picked).
// Layer 2 (webNavigation): catches what never hits the network — Back/Forward cache,
//   YouTube's in-page (SPA) navigation after a pass expired, service-worker served pages.
// Expiry: when a pass runs out, tabs still open on that site are sent back to the journal.
// Audio guard: while a journal session is active, every YouTube/Instagram tab is paused
//   (like AVAudioSession interruption on iPhone). Nothing is resumed afterwards.

import {
  RULES, TARGETS, DEFAULT_SETTINGS,
  appForUrl, validPassMinutes, urlPatterns, meaningfulCharCount, noteTitle, noteBody,
} from "./config.js";

const GATE = chrome.runtime.getURL("gate.html");
const HOME = chrome.runtime.getURL("home.html");

// ---------- storage helpers ----------

async function get(key, fallback) {
  const v = (await chrome.storage.local.get(key))[key];
  return v === undefined ? fallback : v;
}
const set = (obj) => chrome.storage.local.set(obj);

async function hasPass(app) {
  const passes = await get("passes", {});
  return (passes[app] ?? 0) > Date.now();
}

function gateUrl(app, returnUrl) {
  return `${GATE}?app=${app}#${returnUrl}`;
}

// ---------- Layer 1: redirect rules ----------

function escapeRe(s) {
  return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function ruleFor(app) {
  const t = TARGETS[app];
  const hosts = t.hosts.map(escapeRe).join("|");
  return {
    id: t.ruleId,
    priority: 1,
    action: {
      type: "redirect",
      // \0 = the whole original URL, carried in the fragment so it needs no encoding
      redirect: { regexSubstitution: `${GATE}?app=${app}#\\0` },
    },
    condition: {
      regexFilter: `^https?://([^/?#]*\\.)?(${hosts})([/?#].*)?$`,
      resourceTypes: ["main_frame"],
    },
  };
}

/** Rule present ⇔ no valid pass. Also (re)schedules pass-expiry alarms. */
async function syncRules() {
  const passes = await get("passes", {});
  const now = Date.now();
  const addRules = [];
  for (const app of Object.keys(TARGETS)) {
    const until = passes[app] ?? 0;
    if (until > now) {
      chrome.alarms.create(`pass:${app}`, { when: until });
    } else {
      addRules.push(ruleFor(app));
    }
  }
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  await chrome.declarativeNetRequest.updateDynamicRules({
    removeRuleIds: existing.map((r) => r.id),
    addRules,
  });
}

async function grantPass(app, minutes) {
  const passes = await get("passes", {});
  passes[app] = Date.now() + minutes * 60_000;
  await set({ passes });
  await syncRules();
}

chrome.runtime.onInstalled.addListener(async () => {
  const settings = await get("settings", null);
  if (!settings) await set({ settings: DEFAULT_SETTINGS });
  await syncRules();
  // Incognito is only gated once "Allow in Incognito" is on — home shows how to turn it on.
  if (!(await chrome.extension.isAllowedIncognitoAccess())) chrome.tabs.create({ url: HOME });
});
chrome.runtime.onStartup.addListener(async () => {
  await syncRules();
  await enforceOpenTabs();
});
chrome.alarms.create("sync", { periodInMinutes: 1 }); // safety net
// "pass:<app>" fires at expiry → restore the rule and pull open tabs back to the journal
chrome.alarms.onAlarm.addListener(async () => {
  await syncRules();
  await enforceOpenTabs();
});

/** Any tab still showing a target site without a valid pass → journal (even mid-video). */
async function enforceOpenTabs() {
  const tabs = await chrome.tabs.query({ url: urlPatterns() });
  let silenced = false;
  for (const tab of tabs) {
    const app = appForUrl(tab.url ?? "");
    if (!app || (await hasPass(app))) continue;
    if (!silenced) { await silenceTargets(); silenced = true; }
    await chrome.tabs.update(tab.id, { url: gateUrl(app, tab.url) }).catch(() => {});
  }
}

// ---------- Layer 2: navigations that bypass the network ----------

async function interceptIfNeeded(details) {
  if (details.frameId !== 0) return;
  const app = appForUrl(details.url);
  if (!app || (await hasPass(app))) return;
  await silenceTargets();
  chrome.tabs.update(details.tabId, { url: gateUrl(app, details.url) }).catch(() => {});
}

const navFilter = {
  url: Object.values(TARGETS).flatMap((t) => t.hosts.map((h) => ({ hostSuffix: h }))),
};
chrome.webNavigation.onCommitted.addListener(interceptIfNeeded, navFilter);
chrome.webNavigation.onHistoryStateUpdated.addListener(interceptIfNeeded, navFilter);

// ---------- Audio guard ----------

async function silenceTargets() {
  const tabs = await chrome.tabs.query({ url: urlPatterns() });
  await Promise.all(
    tabs.map((tab) =>
      chrome.scripting
        .executeScript({
          target: { tabId: tab.id, allFrames: true },
          func: () => document.querySelectorAll("video, audio").forEach((m) => m.pause()),
        })
        .catch(() => {}) // tab still loading / discarded — ignore
    )
  );
}

// ---------- Saving entries ----------

async function saveNoteFile(entry) {
  const settings = { ...DEFAULT_SETTINGS, ...(await get("settings", {})) };
  if (!settings.saveNoteFiles) return;
  const folder = (settings.notesFolder || DEFAULT_SETTINGS.notesFolder)
    .replace(/[<>:"|?*\\]/g, "").trim() || DEFAULT_SETTINGS.notesFolder;
  const name = noteTitle(entry.date, entry.app).replace(/:/g, "-"); // ':' is illegal on Windows
  const text = "﻿" + noteBody(entry); // BOM so Notepad reads UTF-8 (Korean) correctly
  await chrome.downloads.download({
    url: "data:text/plain;charset=utf-8," + encodeURIComponent(text),
    filename: `${folder}/${name}.txt`,
    conflictAction: "uniquify",
    saveAs: false,
  });
}

/** "Yes" / "No" — mirrors GateStore.confirmOpen() / decline(). */
async function finish(decision, minutes) {
  const session = await get("session", null);
  if (!session) return { ok: false, reason: "no-session" };

  const text = (session.draft ?? "").trim();
  const passMinutes = validPassMinutes(minutes);
  if (decision === "opened") {
    const ok = session.elapsed >= RULES.requiredSeconds &&
      meaningfulCharCount(text) >= RULES.requiredChars;
    if (!ok) return { ok: false, reason: "conditions" };
    if (passMinutes === null) return { ok: false, reason: "duration" };
  }

  const entry = {
    id: crypto.randomUUID(),
    date: Date.now(),
    app: session.app,
    text,
    secondsSpent: session.elapsed,
    decision,
  };

  await chrome.storage.local.remove("session");
  if (text) {
    const journal = await get("journal", []);
    journal.unshift(entry);
    await set({ journal });
  }
  if (decision === "opened") await grantPass(session.app, passMinutes); // rule removed before we reply

  let noteError = null;
  if (text) {
    try {
      await saveNoteFile(entry);
    } catch (e) {
      noteError = String(e?.message ?? e);
    }
  }
  return { ok: true, returnUrl: session.returnUrl, noteError };
}

// ---------- messages from gate.html / home.html ----------

chrome.runtime.onMessage.addListener((msg, _sender, reply) => {
  (async () => {
    switch (msg?.type) {
      case "silence":
        await silenceTargets();
        return { ok: true };
      case "hasPass":
        return { ok: true, pass: await hasPass(msg.app) };
      case "finish":
        return finish(msg.decision, msg.minutes);
      default:
        return { ok: false, reason: "unknown" };
    }
  })().then(reply, (e) => reply({ ok: false, reason: String(e) }));
  return true; // async reply
});

chrome.action.onClicked.addListener(() => chrome.tabs.create({ url: HOME }));
