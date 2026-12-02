// Home screen — mirrors HomeView.swift: past entries, how often you didn't open, settings.

import { TARGETS, DEFAULT_SETTINGS, formatMinutes } from "./config.js";

const $ = (id) => document.getElementById(id);

async function load() {
  const data = await chrome.storage.local.get(["session", "journal", "passes", "settings", "flash"]);

  // An unfinished session always wins: home is not a way out of the journal screen.
  if (data.session) {
    const s = data.session;
    location.replace(`gate.html?app=${s.app}#${s.returnUrl}`);
    return;
  }

  // Incognito tabs are only gated when the user has allowed the extension there.
  $("incognitoWarn").hidden = await chrome.extension.isAllowedIncognitoAccess();

  if (data.flash) {
    $("flash").textContent = data.flash;
    $("flash").hidden = false;
    chrome.storage.local.remove("flash");
  }

  const journal = data.journal ?? [];
  $("total").textContent = journal.length;
  $("resisted").textContent = journal.filter((e) => e.decision === "resisted").length;

  const passes = data.passes ?? {};
  $("passes").replaceChildren(
    ...Object.entries(passes)
      .filter(([, until]) => until > Date.now())
      .map(([app, until]) => {
        const li = document.createElement("li");
        const min = Math.ceil((until - Date.now()) / 60_000);
        const at = new Date(until).toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" });
        li.textContent = `${TARGETS[app]?.name ?? app}: open until ${at} (${formatMinutes(min)} left)`;
        return li;
      })
  );

  $("empty").hidden = journal.length > 0;
  $("entries").replaceChildren(...journal.map(renderEntry));

  const settings = { ...DEFAULT_SETTINGS, ...(data.settings ?? {}) };
  $("saveNoteFiles").checked = settings.saveNoteFiles;
  $("notesFolder").value = settings.notesFolder;
}

function renderEntry(e) {
  const li = document.createElement("li");
  const head = document.createElement("div");
  head.className = "head";

  const app = document.createElement("b");
  app.textContent = TARGETS[e.app]?.name ?? e.app;
  const decision = document.createElement("span");
  decision.className = e.decision === "opened" ? "opened" : "resisted";
  decision.textContent = e.decision === "opened" ? "Opened" : "Did not open";
  const date = document.createElement("time");
  date.textContent = new Date(e.date).toLocaleString(undefined, {
    month: "short", day: "numeric", hour: "2-digit", minute: "2-digit",
  });
  const del = document.createElement("button");
  del.className = "link";
  del.textContent = "Delete";
  del.addEventListener("click", async () => {
    if (!confirm("Delete this entry from MindGate? (Saved .txt files are not touched.)")) return;
    const { journal = [] } = await chrome.storage.local.get("journal");
    await chrome.storage.local.set({ journal: journal.filter((x) => x.id !== e.id) });
    load();
  });

  head.append(app, decision, date, del);
  const body = document.createElement("p");
  body.textContent = e.text;
  li.append(head, body);
  return li;
}

async function saveSettings() {
  await chrome.storage.local.set({
    settings: {
      saveNoteFiles: $("saveNoteFiles").checked,
      notesFolder: $("notesFolder").value.trim() || DEFAULT_SETTINGS.notesFolder,
    },
  });
}
$("saveNoteFiles").addEventListener("change", saveSettings);
$("notesFolder").addEventListener("change", saveSettings);

load();

$("openDetails").addEventListener("click", () =>
  chrome.tabs.create({ url: `chrome://extensions/?id=${chrome.runtime.id}` })
);
