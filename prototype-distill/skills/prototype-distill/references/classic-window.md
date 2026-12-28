# Classic Window — Shared Reference

Used by every `/prototype` skill when `surface` is `classic` and `build_type` is `local`. It replaces `smart-window-arch.md`, `smartwindow-design-system.md` and `widget-llm-coexistence.md`, which only describe Smart Window.

Paths are from Firefox main in December 2026. Confirm each one in the worktree before you rely on it.

---

## Where things live

| To change | Look in |
|---|---|
| New Tab page | `browser/extensions/newtab/` (React, Redux, SCSS) |
| Sidebar panels | `browser/components/sidebar/` (Lit; `browser-sidebar.js` is the controller) |
| Tab strip, tab groups, tab menus | `browser/components/tabbrowser/content/` |
| Toolbar buttons | `browser/components/customizableui/CustomizableWidgets.sys.mjs` |
| Right-click menu on a page | `browser/base/content/browser-context.inc.xhtml` + `nsContextMenu.sys.mjs` |

There is no chat, no tool registration and no LLM context in the classic window. A spec needs those only if the idea adds them.

## New Tab: how data reaches the page

The page can't read browser data itself. Four parts, in this order:

1. **Feed** (`lib/*Feed.sys.mjs`, parent process) reads the data, watches for changes and dispatches an action.
2. **Action** in `common/Actions.mjs`.
3. **Reducer** in `common/Reducers.sys.mjs` (add the key to `INITIAL_STATE` and to the exported reducers).
4. **Component** in `content-src/components/`, reading with `useSelector`. Import its SCSS in `content-src/styles/activity-stream.scss`.

Register the feed and its prefs in `lib/ActivityStream.sys.mjs`. All prefs there live under `browser.newtabpage.activity-stream.`.

**Copy this one:** `lib/Widgets/RecentSearchesFeed.sys.mjs` with `content-src/components/Widgets/RecentSearches/`. It is a small, complete example that reads local data and stays up to date.

**Read first:** `browser/extensions/newtab/AGENTS.md` in the worktree. Skip its release rules (train-hopping, channel metrics): a prototype never ships.

### New Tab building blocks that already exist

| Need | Use |
|---|---|
| Recent searches | Recent Searches widget. Off by default: set both `widgets.recentSearches.enabled` and `widgets.system.recentSearches.enabled` to true in `ActivityStream.sys.mjs`. Shows the last 3 days, 6 at most, for the default search engine only |
| Recent history | Recent activity section, `feeds.section.highlights`. A page needs a title, description and image, and is skipped if it is already a shortcut |
| Open tabs | `NonPrivateTabs.getAllTabs()` from `resource:///modules/OpenTabs.sys.mjs`; listen for its `TabChange` event. No New Tab code reads open tabs today, so this needs a new feed |
| Grouping tabs or pages by topic | `SmartTabGroupingManager.generateClusters()` in `moz-src:///browser/components/tabbrowser/SmartTabGrouping.sys.mjs`. Runs on the device and downloads its models on first use, so run it once before a demo |
| The user's interests | `lib/InferredPersonalizationFeed.sys.mjs` |
| Different page layouts | `pageLayouts.variant` in `common/PageLayoutVariants.mjs`, such as `spaces-thematic-v1` with `pageLayouts.spacesConfig` |
| A new widget | See "Adding a widget" below |

**Adding a widget.** Every one of these, or it silently doesn't show:

1. An entry in `WIDGET_REGISTRY` in `common/WidgetsRegistry.mjs`. Put it first: widgets show in that order, and Nightly already fills the row, so later ones are hidden behind "Show more widgets".
2. The component in `content-src/components/Widgets/WidgetsComponentRegistry.jsx`.
3. Three prefs in `lib/ActivityStream.sys.mjs`: enabled, system enabled and size. Set both enabled ones to true.
4. The feed's registration in `lib/ActivityStream.sys.mjs`, if it has one.
5. Its SCSS import in `content-src/styles/activity-stream.scss`.
6. Its text in `browser/locales/en-US/browser/newtab/newtab.ftl`.

**Sending open tabs to the page.** Tab objects can't be sent: send an id, title, address and group, and look the tab up again when one is clicked. For icons send `page-icon:<address>`, not `tab.image`, which New Tab may block. The tab strip's group colors aren't available on New Tab.

Set defaults in code, not in the test profile, so the feature is on wherever the build runs.

## Design

- Tokens: `toolkit/themes/shared/design-system/dist/tokens-shared.css` and `tokens-brand.css`. Confirm a token exists in one of them; an undefined token silently drops the whole CSS line.
- Many New Tab styles are scoped under `.nova-enabled` (the current look, always on). Follow whatever the component you copy does: Recent Searches doesn't use it.
- Check New Tab at 1440, 1024 and 700 px wide (`client.set_window_rect(width=1440, height=950)`), in light and dark (pref `ui.systemUsesDarkTheme`, 0 or 1). Sidebar panels are narrow: check 200 and 400 px.
- States still apply: loading, loaded, empty, error. Empty matters most, because a new user has no history.

## Build

`./mach build faster` rebuilds New Tab's bundles by itself (about 10 seconds). Then clear the startup cache, or the old code can still load:

```bash
cd <worktree> && MOZCONFIG=$HOME/.firefox-prototype-mozconfig ./mach build faster && rm -rf profile-default/startupCache
```

Then quit and relaunch. A new tab isn't enough: Firefox keeps running the code it already loaded.

New `moz.build` or `jar.mn` entries need a full `./mach build`. Don't run `./mach newtab bundle` or `watch`: they write bundles into the source tree, and those hide later builds.

## Demo data

A test profile starts with whatever the golden profile holds, which won't tell your story. Write `<artifact_dir>/demo-data.json` with believable, made-up entries that show the feature off, start the prototype in test mode (`run.command --test`), then load it:

```bash
<project_root>/firefox/mach python <project_root>/bin/seed-demo-data.py <worktree> <artifact_dir>/demo-data.json
```

The script's header has the format (`history`, `searches`, `bookmarks`, `tabs`, `start_clean`). If it says "This profile can sync with a real Firefox account", stop and tell the user. Never work around that message: demo data and deletions would reach their real account.

All of it stays in the profile, in normal mode too, and open tabs come back at the next launch. For the empty state, load a file containing only `{"start_clean": true}`: it clears history and searches and closes the other tabs.

## Driving it from Marionette

Launch in test mode and connect as in `launcher-and-profile.md`. Everything below runs in chrome context with `sandbox="system"` unless it says otherwise.

**Confirm the window is classic**

```python
client.execute_script("return !document.documentElement.hasAttribute('ai-window')", sandbox="system")
```

**Open New Tab and get inside the page.** New Tab is preloaded, so find it by address:

```python
client.execute_script("BrowserCommands.openTab()", sandbox="system")
client.set_context(client.CONTEXT_CONTENT)
for handle in client.window_handles:
    client.switch_to_window(handle)
    if client.get_url() == "about:newtab":
        break
# find_element, click and screenshot now work on the page
```

After a pref change, open another new tab: an open one keeps its old state. After a code change, relaunch. Recent activity can take one more new tab to fill.

**Open a sidebar panel**

```python
client.execute_script("return SidebarController.show(arguments[0])", ["viewHistorySidebar"], sandbox="system")
```

**Right-click.** Synthetic `contextmenu` events don't open the menu; use a real pointer action, and listen for `popupshown` on `contentAreaContextMenu` in chrome context first:

```python
from marionette_driver.marionette import ActionSequence
ActionSequence(client, "pointer", "mouse1", {"pointerType": "mouse"}).click(element, button=2).perform()
```
