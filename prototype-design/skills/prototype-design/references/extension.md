# Extension Prototypes — Shared Reference

Used by every `/prototype` skill when `build_type` is `extension`. It replaces the Smart Window references and `launcher-and-profile.md`. It doesn't build Firefox: no worktree and no `./mach build`.

---

## What an extension can and can't do

| Can | Can't |
|---|---|
| Replace the whole New Tab page (`chrome_url_overrides.newtab`) | Edit or add to Firefox's own New Tab page |
| Read and group open tabs (`tabs`, `tabGroups`) | Read saved searches: there is no API |
| Read history, bookmarks and top sites (`history`, `bookmarks`, `topSites`) | Change Firefox's own menus, toolbar or settings |
| Add a toolbar button with a popup (`action`) | Use Firefox's on-device tab grouping code |
| Add a sidebar panel (`sidebar_action`) | Open Smart Window or add tools to its chat |
| Add right-click menu items (`menus`) | Show itself in private windows unless the user allows it |

If the idea needs anything on the right, stop and say so: it needs a local build.

## Folder

`<project_root>/prototypes/<name>/extension/`, made by `new-extension.sh`. In `status.yaml` it is `worktree.path`, so wherever a skill says "worktree", it means this folder. It has its own small git repository.

```
manifest.json      run.command       .gitignore        PROTOTYPE.md
background.js      newtab/  sidebar/  popup/            (only what the idea needs)
.test-profile/     .marionette-port                    (made on launch, never committed)
```

Plain HTML, CSS and JavaScript. No bundler and no framework, so there is nothing to build.

## Manifest

```json
{
  "manifest_version": 3,
  "name": "<Feature> prototype",
  "version": "0.1",
  "browser_specific_settings": { "gecko": { "id": "<name>@prototype.example" } },
  "permissions": ["tabs", "tabGroups", "storage"],
  "background": { "scripts": ["background.js"] },
  "chrome_url_overrides": { "newtab": "newtab/index.html" },
  "action": { "default_title": "<Feature>", "default_icon": "icons/icon.svg", "default_area": "navbar" },
  "sidebar_action": {
    "default_title": "<Feature>", "default_icon": "icons/icon.svg",
    "default_panel": "sidebar/panel.html", "open_at_install": false
  }
}
```

Keep only the parts the idea needs.

- `default_area: "navbar"` puts the button on the toolbar. Without it, the button is hidden in the extensions menu.
- `open_at_install: false` stops the sidebar opening by itself before the demo.
- To open the sidebar from the button, call `browser.sidebarAction.open()` first in the click handler, before any `await`.
- Firefox shows `default_title` above the sidebar, so don't repeat it as a heading in the page.
- Firefox uses `background.scripts`, not `service_worker`.
- Set the `id`. Without it, storage and the selectors below change on every load.
- Ask for the fewest permissions that work: people installing it see each one.
- The background script stops when idle. Keep state in `browser.storage`, not in variables.
- Inline scripts are blocked. Load every script from a file.

Extensions can't use Firefox's design tokens. Copy the values you need from `<project_root>/firefox/toolkit/themes/shared/design-system/dist/` into variables at the top of your CSS, for light and dark. Look in both `tokens-shared.css` and `tokens-brand.css`, and use the values in their `browser.nova.enabled` block where there is one: that is Firefox's current look.

## Run and reload

```bash
<extension-dir>/run.command                                        # start a test Firefox with it loaded
<project_root>/bin/launch-extension.sh --reload <extension-dir>    # load your edits into that Firefox
```

It uses an installed Firefox (Nightly first) with its own profile in `.test-profile/`, never the user's own. It is not signed in to anything. The add-on is temporary, so it doesn't need signing and is loaded again at each launch. A reload closes the sidebar and leaves open pages on the old code, so open them again.

An extension always runs in test mode, because that is how the add-on gets loaded. Websites can tell: Google answers every search with its "unusual traffic" page. That is not a bug in the extension. Don't solve the check and don't hide test mode; confirm that the right search address opened. To demo web searches, the user can load the extension by hand in an ordinary Firefox from `about:debugging` (Load Temporary Add-on).

There is no build step to report mistakes: after every load, check the console ("Console tail" in the QA skill) for your extension's id.

## Demo data

The test profile starts empty. Write `<artifact_dir>/demo-data.json` with believable, made-up entries and load it while the extension is running:

```bash
<project_root>/firefox/mach python <project_root>/bin/seed-demo-data.py <extension-dir> <artifact_dir>/demo-data.json
```

The script's header has the format. If it refuses, stop and tell the user. For the empty state, load a file containing only `{"start_clean": true}`: it clears history and searches and closes the other tabs.

## Driving it from Marionette

The port is in `<extension-dir>/.marionette-port`. Connect as in the QA skill. Run Python with `<project_root>/firefox/mach python` when `python3` can't import the client.

An extension id becomes a widget id by lowercasing it and replacing every character that isn't a letter, digit, `_` or `-` with `_`: `tabs@prototype.example` → `tabs_prototype_example`.

| Part | In chrome context |
|---|---|
| Toolbar button | `document.getElementById("<widget-id>-BAP")` |
| Sidebar | `SidebarController.show("<widget-id>-sidebar-action")` |
| New Tab address | `AboutNewTab.newTabURL` (starts with `moz-extension://` when the override is on) |

**Inside the sidebar.** Its page isn't in `window_handles`. Run code in it like this, in chrome context:

```python
PANEL = """
  const [body, resolve] = arguments;
  const panel = SidebarController.browser.contentDocument.getElementById("webext-panels-browser");
  const name = "proto:" + Math.random();
  panel.messageManager.addMessageListener(name, m => resolve(m.data));
  panel.messageManager.loadFrameScript("data:,(" + encodeURIComponent(
    `function() { const document = content.document; sendAsyncMessage(${JSON.stringify(name)}, (() => { ${body} })()); }`
  ) + ")()", false);
"""
client.execute_async_script(PANEL, ["return document.body.innerText"], sandbox="system")
client.execute_async_script(PANEL, ["document.querySelector('#my-button').click(); return true"], sandbox="system")
```

**Light, dark and width.** Set the pref `ui.systemUsesDarkTheme` to 0 or 1. Set the sidebar's width with `SidebarController._box.style.width`.

For the New Tab page, call `BrowserCommands.openTab()`, then switch to content context and to the handle whose address starts with `moz-extension://`. `find_element`, `click` and `screenshot` then work on the page.

## Sharing it

`web-ext build --source-dir <extension-dir> --ignore-files .test-profile .marionette-port run.command PROTOTYPE.md` makes a zip. Regular Firefox only installs signed extensions, so others can either load it from `about:debugging` (Load Temporary Add-on, gone after a restart) or get it signed on addons.mozilla.org. Signing uploads the code to Mozilla's add-on site: that is the user's call and their account.
