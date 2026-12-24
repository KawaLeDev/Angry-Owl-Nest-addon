"use strict";
const $ = (id) => document.getElementById(id);
let dirty = false;   // something typed and not saved
let gone = false;

const at = (unix) => new Date(unix * 1000).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" });
const changes = (n) => `${n} ${n === 1 ? "change" : "changes"}`;

function note(text, kind = "") {
  $("note").textContent = text;
  $("note").className = kind;
}

function show(s) {
  const [head, why, kind] =
    s.error ? ["Something is wrong", s.error, "bad"]
    : !s.connected ? ["Not connected yet", "Paste your code below, then click Save.", ""]
    : s.gameError ? ["The game folder has a problem", s.gameError, "bad"]
    : !s.checked ? ["Connecting…", "", ""]
    : ["Everything works", `Last look on Discord at ${at(s.checked)}. You can close this window: the owl stays next to the clock.`, "good"];
  $("headline").textContent = head;
  $("headline").className = `big ${kind}`;
  $("why").textContent = why;
  $("why").hidden = !why;
  $("sub").textContent = s.guild ? `Guild: ${s.guild}` : "Discord sign-ups, in the game";
  $("brought").textContent = s.brought ? `${changes(s.broughtN)} ready since ${at(s.brought)}` : s.connected ? "Nothing new since the app started" : "–";
  $("carried").textContent = s.carried ? `${changes(s.carriedN)} sent at ${at(s.carried)}` : s.connected ? "Sent after your next logout or /reload" : "–";
  $("addon").textContent = !s.addon ? "Not found in this folder" : s.addonNew ? `${s.addon}: too old, ${s.addonNew} is out` : s.addon;
  $("update").hidden = !s.addonNew;
  $("reload").hidden = !s.brought;
  $("codehelp").replaceChildren(...(s.connected
    ? ["A code is saved. Leave this empty to keep it."]
    : ["On Discord, type ", Object.assign(document.createElement("b"), { textContent: "/app connect" }), " and paste the code here."]));
  $("autorow").hidden = !s.canAutorun;
  if (!dirty) {
    $("game").value = s.game;
    $("autostart").checked = s.autostart || (!s.connected && s.canAutorun);
  }
  if (s.appNew && !dirty && !$("note").textContent) note(`A new version of this app is out: ${s.appNew}.`);
}

async function refresh() {
  if (gone) return;
  try {
    const r = await fetch("status");
    if (!r.ok) throw new Error();
    show(await r.json());
  } catch {
    gone = true;
    $("headline").textContent = "The app is closed";
    $("headline").className = "big";
    $("why").textContent = "Start it again to carry the sign-ups.";
    $("why").hidden = false;
    $("save").disabled = $("quit").disabled = true;
  }
}

$("form").addEventListener("input", () => {
  dirty = true;
  $("save").disabled = false;
  note("Not saved yet");
});
$("form").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  if ($("save").disabled) return;
  $("save").disabled = true;
  note("Checking…");
  try {
    const r = await fetch("save", {
      method: "POST",
      body: JSON.stringify({ game: $("game").value, code: $("code").value.trim(), autostart: $("autostart").checked }),
    });
    if (!r.ok) throw new Error((await r.text()).trim());
    dirty = false;
    $("code").value = "";
    note("Saved", "good");
    await refresh();
  } catch (err) {
    note(err.message, "bad");
    $("save").disabled = false;
  }
});
$("quit").addEventListener("click", async () => {
  await fetch("quit", { method: "POST" }).catch(() => {});
  await refresh();
  setTimeout(refresh, 600);
});
refresh();
setInterval(refresh, 3000);
