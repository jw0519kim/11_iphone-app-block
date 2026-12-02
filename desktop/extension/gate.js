// Journal screen — mirrors GateView.swift + GateStore.swift.
// - The timer only runs while this tab is visible AND the window is focused.
// - Draft and elapsed time live in chrome.storage.local, so closing the tab, closing the
//   browser or opening YouTube again just resumes the same session.

import { RULES, TARGETS, appForUrl, meaningfulCharCount, validPassMinutes, formatMinutes } from "./config.js";

const $ = (id) => document.getElementById(id);
const send = (msg) => chrome.runtime.sendMessage(msg);

const params = new URLSearchParams(location.search);
const app = params.get("app");
let leaving = false;

if (!TARGETS[app]) {
  location.replace("home.html");
  throw new Error("unknown app");
}

// The original URL arrives in the fragment; only accept URLs of the same site.
const fromHash = decodeURIComponentSafe(location.hash.slice(1));
const returnUrl = appForUrl(fromHash) === app ? fromHash : TARGETS[app].home;

function decodeURIComponentSafe(s) {
  // DNR passes the raw URL; webNavigation passes it raw too. Only decode if it looks encoded.
  if (/^https?%3A/i.test(s)) {
    try { return decodeURIComponent(s); } catch { /* fall through */ }
  }
  return s;
}

let session = null;

// "Open for [h] [min]" — 1 min … 2 h 59 min, 1-minute steps. Nothing is preselected:
// the user must choose every time, and "Yes" stays disabled until a valid time is picked.
function setupDuration() {
  const opt = (v, label) => Object.assign(document.createElement("option"), { value: v, textContent: label });
  $("hours").append(opt("", "– h"));
  $("minutes").append(opt("", "– min"));
  for (let h = 0; h <= Math.floor(RULES.maxPassMinutes / 60); h++) $("hours").append(opt(h, `${h} h`));
  for (let m = 0; m < 60; m++) $("minutes").append(opt(m, `${m} min`));
  $("hours").addEventListener("change", render);
  $("minutes").addEventListener("change", render);
}

/** Chosen minutes, or null while nothing (or 0 h 0 min) is picked. */
function openMinutes() {
  const h = $("hours").value, m = $("minutes").value;
  if (h === "" && m === "") return null;
  return validPassMinutes(Number(h || 0) * 60 + Number(m || 0));
}

async function persist() {
  await chrome.storage.local.set({ session });
}

const isForeground = () => document.visibilityState === "visible" && document.hasFocus();

function render() {
  const chars = meaningfulCharCount(session.draft);
  const timeOk = session.elapsed >= RULES.requiredSeconds;
  const textOk = chars >= RULES.requiredChars;
  const canOpen = timeOk && textOk;

  $("about").textContent = `You were about to open ${TARGETS[session.app].name}`;
  $("timeLabel").textContent = timeOk
    ? "1 minute passed"
    : `${RULES.requiredSeconds - session.elapsed}s left`;
  $("timeBar").style.width = `${Math.min(1, session.elapsed / RULES.requiredSeconds) * 100}%`;
  $("timeCond").classList.toggle("done", timeOk);

  $("textLabel").textContent = `${chars} / ${RULES.requiredChars} characters (excluding spaces)`;
  $("textBar").style.width = `${Math.min(1, chars / RULES.requiredChars) * 100}%`;
  $("textCond").classList.toggle("done", textOk);

  const minutes = openMinutes();
  const canConfirm = canOpen && minutes !== null;
  $("yes").disabled = !canConfirm;
  $("yes").textContent = canConfirm ? `Yes, for ${formatMinutes(minutes)}` : "Yes";
  $("hint").hidden = canOpen;
  $("duration").hidden = !canOpen;
  $("durationHint").hidden = !canOpen || minutes !== null;
  $("paused").hidden = timeOk || isForeground();
  document.title = canOpen ? "MindGate — ready" : `MindGate — ${TARGETS[session.app].name}`;
}

async function start() {
  // Same as the "Check Pass" shortcut step: a valid pass means go straight through.
  const { pass } = await send({ type: "hasPass", app });
  if (pass) {
    leaving = true;
    location.replace(returnUrl);
    return;
  }

  const stored = (await chrome.storage.local.get("session")).session;
  // Resume an unfinished session (keeps draft + elapsed), but retarget it to this site.
  session = stored
    ? { ...stored, app, returnUrl }
    : { app, returnUrl, draft: "", elapsed: 0 };
  await persist();

  setupDuration();

  $("draft").value = session.draft;
  $("draft").focus();
  render();
  send({ type: "silence" });

  $("draft").addEventListener("input", async () => {
    session.draft = $("draft").value;
    render();
    await persist();
  });

  setInterval(async () => {
    if (isForeground() && session.elapsed < RULES.requiredSeconds) {
      session.elapsed += 1;
      await persist();
    }
    render();
  }, 1000);

  // Coming back to the tab → pause anything that started playing again.
  const onBack = () => { if (isForeground()) send({ type: "silence" }); render(); };
  window.addEventListener("focus", onBack);
  document.addEventListener("visibilitychange", onBack);

  // Another gate tab changed / finished the session.
  chrome.storage.onChanged.addListener(async (changes, area) => {
    if (area !== "local" || !("session" in changes) || leaving) return;
    const next = changes.session.newValue;
    if (!next) {
      const r = await send({ type: "hasPass", app });
      leaving = true;
      location.replace(r.pass ? returnUrl : "home.html");
      return;
    }
    if (document.activeElement !== $("draft") || !isForeground()) {
      session = { ...next, app, returnUrl };
      $("draft").value = session.draft;
      render();
    }
  });

  $("yes").addEventListener("click", () => decide("opened"));
  $("no").addEventListener("click", () => decide("resisted"));

  // Mild friction when closing the tab mid-entry (closing never grants a pass anyway).
  window.addEventListener("beforeunload", (e) => {
    if (!leaving && session.draft.trim()) e.preventDefault();
  });
}

async function decide(decision) {
  $("yes").disabled = $("no").disabled = true;
  session.draft = $("draft").value;
  await persist();
  leaving = true;
  const r = await send({ type: "finish", decision, minutes: openMinutes() });
  if (!r?.ok) {
    leaving = false;
    $("no").disabled = false;
    render();
    showError(r?.reason === "conditions"
      ? "Not yet — 1 minute and 50 characters are both required."
      : r?.reason === "duration"
        ? "Choose how long to open it (1 min – 2 h 59 min)."
        : `Something went wrong (${r?.reason ?? "no reply"}).`);
    return;
  }
  if (r.noteError) {
    // The entry is already in MindGate's own journal; tell the user once on the home page.
    await chrome.storage.local.set({ flash: `Couldn't save the note file (${r.noteError}). It's kept inside MindGate.` });
  }
  location.replace(decision === "opened" ? r.returnUrl : "home.html");
}

function showError(text) {
  $("error").textContent = text;
  $("error").hidden = false;
}

start();
