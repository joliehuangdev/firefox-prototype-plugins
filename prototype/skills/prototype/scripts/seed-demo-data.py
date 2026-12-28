#!/usr/bin/env python3
# Installed into <project_root>/bin/ by the prototype plugin's setup.sh.
# Edit the plugin copy (prototype/skills/prototype/scripts/), not the installed one.
"""Fill a running prototype's test profile with made-up browsing data.

A prototype profile starts with almost no history, searches or tabs, so any
feature built on them looks empty. This adds the entries in a JSON file to the
prototype that is running from <code-dir>. It only talks to the port in
<code-dir>/.marionette-port, which launch-prototype.sh and launch-extension.sh
write for the test profiles they start.

Usage (the prototype must be running in test mode: run.command --test):
    <project_root>/firefox/mach python <project_root>/bin/seed-demo-data.py <code-dir> <demo-data.json>

demo-data.json (every key is optional):
    {
      "start_clean": true,
      "history":   [{"url": "...", "title": "...", "hours_ago": 3, "visits": 2,
                     "description": "...", "image": "https://..."}],
      "searches":  [{"query": "...", "hours_ago": 1}],
      "bookmarks": [{"url": "...", "title": "..."}],
      "tabs":      [{"url": "...", "group": "Lisbon trip"}]
    }

"start_clean" first removes the history and searches already in the test profile and
closes every tab but a new one, so only the demo data shows. On its own, it gives
you the empty state.
New Tab's Recent activity only shows history that has a title, description and
image, and skips pages that are already shortcuts (the most visited ones). Recent searches only shows searches from the last 3 days.
It all stays in the profile, and open tabs come back at the next launch.
Running it again does not add the same bookmark, or a tab that is already open. (After
a restart, an address that redirects is added again: use the final address.)
"""

import json
import os
import sys

SEED = """
const [data, codeDir, resolve] = arguments;
(async () => {
  const profile = Services.dirsvc.get("ProfD", Ci.nsIFile);
  profile.normalize();
  if (!profile.path.startsWith(codeDir + "/")) {
    throw new Error(`Not a prototype test profile: ${profile.path}`);
  }
  // A signed-in profile syncs: added entries reach the real account, and removed
  // searches are deleted from every device on it.
  // launch-prototype.sh turns Sync off in every profile it clones; older clones
  // still have it on.
  const { getFxAccountsSingleton } = ChromeUtils.importESModule(
    "resource://gre/modules/FxAccounts.sys.mjs"
  );
  const syncOff =
    !Services.prefs.getStringPref("services.sync.username", "") &&
    (Services.prefs
      .getStringPref("identity.sync.tokenserver.uri", "")
      .endsWith("/prototype-sync-off") ||
      !(await getFxAccountsSingleton().getSignedInUser()));
  if (!syncOff) {
    throw new Error("This profile can sync with a real Firefox account. Nothing was changed.");
  }
  const { PlacesUtils } = ChromeUtils.importESModule(
    "resource://gre/modules/PlacesUtils.sys.mjs"
  );
  const { FormHistory } = ChromeUtils.importESModule(
    "resource://gre/modules/FormHistory.sys.mjs"
  );
  const { SearchService } = ChromeUtils.importESModule(
    "moz-src:///toolkit/components/search/SearchService.sys.mjs"
  );
  const HOUR = 3600 * 1000;
  const now = Date.now();
  const done = { history: 0, searches: 0, bookmarks: 0, tabs: 0, groups: 0 };

  if (data.start_clean) {
    await PlacesUtils.history.clear();
    await FormHistory.update({ op: "remove", fieldname: "searchbar-history" });
    const { gBrowser } = Services.wm.getMostRecentWindow("navigator:browser");
    const old = [...gBrowser.tabs];
    gBrowser.selectedTab = gBrowser.addTrustedTab("about:newtab");
    for (const tab of old) {
      gBrowser.removeTab(tab, { animate: false, skipPermitUnload: true });
    }
  }

  for (const h of data.history ?? []) {
    const last = now - (h.hours_ago ?? 1) * HOUR;
    const visits = [];
    for (let i = 0; i < (h.visits ?? 1); i++) {
      visits.push({ date: new Date(last - i * 24 * HOUR) });
    }
    await PlacesUtils.history.insert({ url: h.url, title: h.title, visits });
    if (h.description || h.image) {
      await PlacesUtils.history.update({
        url: h.url,
        description: h.description ?? h.title,
        previewImageURL: h.image ?? null,
      });
    }
    done.history++;
  }

  if (data.searches?.length) {
    await SearchService.init();
    const source = SearchService.defaultEngine.name;
    for (const s of data.searches) {
      const used = (now - (s.hours_ago ?? 1) * HOUR) * 1000;
      const entry = { fieldname: "searchbar-history", value: s.query };
      await FormHistory.update([
        { op: "remove", ...entry },
        { op: "add", ...entry, source, timesUsed: 1, firstUsed: used, lastUsed: used },
      ]);
      done.searches++;
    }
  }

  for (const b of data.bookmarks ?? []) {
    if (!(await PlacesUtils.bookmarks.fetch({ url: b.url }))) {
      await PlacesUtils.bookmarks.insert({
        url: b.url,
        title: b.title,
        parentGuid: PlacesUtils.bookmarks.unfiledGuid,
      });
    }
    done.bookmarks++;
  }

  const win = Services.wm.getMostRecentWindow("navigator:browser");
  const groups = new Map();
  const added = [];
  const seen = new Map();
  for (const t of data.tabs ?? []) {
    // The same address twice in the file means two tabs.
    const nth = seen.get(t.url) ?? 0;
    seen.set(t.url, nth + 1);
    let tab = win.gBrowser.tabs.filter(
      x =>
        x.getAttribute("demo-url") === t.url ||
        x.linkedBrowser.currentURI.spec === t.url
    )[nth];
    if (!tab) {
      tab = win.gBrowser.addTab(t.url, {
        triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal(),
        inBackground: true,
      });
      tab.setAttribute("demo-url", t.url);
      added.push(tab);
      done.tabs++;
    }
    if (t.group && !tab.group) {
      groups.set(t.group, [...(groups.get(t.group) ?? []), tab]);
    }
  }
  for (const [label, tabs] of groups) {
    const existing = win.gBrowser.tabGroups.find(g => g.label === label);
    if (existing) {
      existing.addTabs(tabs);
    } else {
      win.gBrowser.addTabGroup(tabs, { label });
      done.groups++;
    }
  }
  // Titles and icons only arrive once a page has loaded.
  const loading = () =>
    added.filter(
      t =>
        t.hasAttribute("busy") ||
        t.linkedBrowser.currentURI.spec === "about:blank"
    ).length;
  for (let i = 0; i < 40 && loading(); i++) {
    await new Promise(r => win.setTimeout(r, 500));
  }
  if (added.length) {
    await new Promise(r => win.setTimeout(r, 1000));
    done["tabs still loading"] = loading();
  }
  return done;
})().then(
  r => resolve({ ok: r }),
  e => resolve({ error: String(e) + "\\n" + (e?.stack ?? "") })
);
"""


def main():
    if len(sys.argv) != 3 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        return 2
    code_dir, data_path = sys.argv[1:]
    port_file = os.path.join(code_dir, ".marionette-port")
    if not os.path.exists(port_file):
        print(
            f"No {port_file}. Quit the prototype if it is open, then start it in test mode: run.command --test",
            file=sys.stderr,
        )
        return 1
    with open(data_path, encoding="utf-8") as f:
        data = json.load(f)
    with open(port_file, encoding="utf-8") as f:
        port = int(f.read().strip())

    from marionette_driver.marionette import Marionette

    client = Marionette(host="127.0.0.1", port=port)
    client.start_session()
    try:
        client.set_context(client.CONTEXT_CHROME)
        client.timeout.script = 60
        result = client.execute_async_script(SEED, script_args=[data, os.path.realpath(code_dir)], sandbox="system")
    finally:
        client.delete_session()
    if "error" in result:
        print(result["error"], file=sys.stderr)
        return 1
    print("Added: " + ", ".join(f"{n} {k}" for k, n in result["ok"].items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
