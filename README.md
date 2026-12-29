# Firefox Prototype Plugins

Claude Code plugins that turn a Firefox idea into a working prototype you can demo. Start with `/prototype`.

It works for **Smart Window** and for the **classic window**, which is regular Firefox: New Tab, sidebar, tabs, toolbar and menus. It asks which one you want and how to build it:

| | Local Firefox build | Extension |
|---|---|---|
| **Smart Window** | Yes | No |
| **Classic window** | Yes: changes Firefox itself | Yes: adds its own New Tab page, sidebar, toolbar button or menu items |

For the classic window, it recommends one:

- **Local build** if the idea changes Firefox's own New Tab page, menus, toolbar or settings, or uses saved searches or Firefox's on-device tab grouping. An extension can't do those.
- **Extension** if the idea adds its own button, sidebar panel, menu item or tab behavior, or replaces New Tab completely. It is quicker to build and easier to hand to someone.

You end up with a prototype you start by double-clicking `run.command`, and a one-page `PROTOTYPE.md` that says what it does, how to demo it and what it doesn't do.

## What's included

| Plugin | Skill | Role |
| ------ | ----- | ---- |
| `prototype` | `/prototype` | Coordinator: intake, worktree and background build (or extension folder), routing, budget, handover |
| `prototype-spec` | `/prototype-spec` | PM: short spec with a demo script and tagged acceptance criteria |
| `prototype-review` | `/prototype-review` | Adversarial review of spec and design (≤80 lines) |
| `prototype-design` | `/prototype-design` | UX: transcribes your Figma if you have one, otherwise a ≤120-line UI spec |
| `prototype-distill` | `/prototype-distill` | Lifts the code patterns the engineer must copy, from the worktree (local builds only) |
| `prototype-build` | `/prototype-build` | Engineer: builds the prototype, tries the first demo step, writes the handover note |
| `prototype-qa` | `/prototype-qa` | QA: the demo first and live, then ≤5 more cases; live fix loop for build bugs |
| `brainstorm` | `/brainstorm` | Optional, before `/prototype`: ideas for either window |
| `qa-extension` | `/qa-extension` | Optional: tests and fixes an extension you already have (`/prototype` tests its own) |

## Pipeline

```text
Intake (window, build type, scope, demo, inputs, keys, time budget)
  → local build: worktree + first build in the background
    extension:   its own folder, nothing to build
  → [risk probe, new feature with an external dependency]
  → spec → [spec review ‖ design ‖ distill] → design review
  → build (one engineer, kept alive for fixes)
  → QA: smoke → the demo, live → ≤5 more
  → triage by class (spec/design/build/infra) with caps → handover note
```

Extensions skip distill, because there is no Firefox code to copy. Tweaks skip all agents: the coordinator edits, builds and checks the change itself.

### What changes with the window

| | Smart Window | Classic window, local build | Extension |
|---|---|---|---|
| Starts from | `ai/main` | The latest Firefox `main` | An empty folder with its own git repository |
| The demo is | 2–3 prompts you type | 2–3 things you do, and what should appear | Same as classic |
| The spec covers | Tools, artifacts, what the model sees | Where it lives, its data, its UI parts, demo data | Same as classic, plus permissions |
| Designed for | 400 px wide, and still works at 300 | New Tab at 1440, 1024 and 700 px; sidebar at 200 and 400 px | Same as classic; popups up to 800 × 600 px |
| Test profile | Signed in to your account, Sync off | Signed in to your account, Sync off | New and empty, not signed in |

### How it works

- **The demo is the bar.** You give the 2–3 prompts or steps at the start. QA runs them first, live, and the demo isn't marked as passing until they all work. A step that ends on a page test mode can't show, such as Google results, is left for you to check.
- **Questions come first**: keys, demo, existing brief, Figma or branch, and time budget, so it doesn't stop to ask halfway.
- **Made-up demo data.** If the demo needs history, searches, bookmarks or open tabs, it writes believable ones and loads them into the test profile. For the classic window and extensions, QA also checks what a new user with no data sees.
- **Your Figma is copied, not redesigned.** It only makes new Figma frames if you ask.
- **Short documents.** Each spec, design and report has a line limit, because every agent rereads them.
- **Progress after every phase**, and a full stop to ask you when the time budget runs out.

## Running a prototype

- **Local builds** open in a normal Firefox when you double-click `run.command`. Claude starts its own copy with `run.command --test`, the mode it needs to click around and take screenshots. Quit one before starting the other.
- **Extensions** always open in test mode, because that is how they get loaded. Websites can detect test mode, and Google blocks searches in it. To demo a web search, load the extension by hand from `about:debugging` in an ordinary Firefox.
- **Your real bookmarks, history and searches stay as they are.** Test profiles for local builds stay signed in to your Firefox account, but with Sync turned off. Prototypes made before v3.3 still sync, and warn you when they start.

**Sharing one:** for a local build, `/prototype` offers to push the branch to [Firefox-AI/firefox-prototypes](https://github.com/Firefox-AI/firefox-prototypes) (you need write access). For an extension, it offers to make a zip others can load from `about:debugging`; installing it permanently in regular Firefox needs signing on addons.mozilla.org.

## Installation

Two commands, then restart Claude Code:

```bash
claude plugin marketplace add joliehuangdev/firefox-prototype-plugins
for p in prototype prototype-spec prototype-review prototype-design prototype-distill prototype-build prototype-qa; do claude plugin install $p@firefox-prototype-plugins; done
```

`brainstorm` and `qa-extension` are optional: `claude plugin install brainstorm@firefox-prototype-plugins`, and the same for `qa-extension`.

## Setup (once per machine)

In Claude Code:

```text
/prototype setup
```

It works in `~/FirefoxPrototype` unless you name another folder, and:

- creates `worktrees/`, `_prototype/` and `bin/` (the helper scripts, copied from the plugin),
- clones Firefox into `firefox/` if you say yes (several GB) and adds the `ai` remote ([Firefox-AI/firefox-prototypes](https://github.com/Firefox-AI/firefox-prototypes)), whose `ai/main` is where Smart Window prototypes start (classic window ones start from the latest Firefox `main`),
- writes `~/.firefox-prototype-mozconfig` for artifact builds,
- checks the Mozilla build toolchain, the Marionette Python client and, optionally, the Figma MCP,
- lists what it couldn't do, in order.

Two steps are always yours: `./mach bootstrap` in your own terminal (it asks questions), and signing in to the golden test profile with your own Firefox Account. `seed-golden.sh` starts that profile empty; it never copies an existing one. Local builds need that profile, in both windows.

**Only making extensions?** You still need the Firefox checkout, because QA and the demo data script use its tools. You can skip the first build and the golden profile.

**First build:** the first artifact build takes about 12 minutes (it downloads compiled C++ and Rust from Mozilla CI instead of compiling them). Every local-build prototype gets its own worktree and build; `/prototype` starts that build in the background at intake so it overlaps with the spec.

## Usage

```text
/prototype <idea, or a brief/Figma/branch to start from>
/prototype resume
/prototype setup
```

For example:

```text
/prototype a Smart Window tool that compares the products in my open tabs
/prototype show my open tabs grouped by topic on New Tab
/prototype a sidebar panel that keeps notes for each site, as an extension
```

Standalone: `/prototype-spec`, `/prototype-review`, `/prototype-design`, `/prototype-distill`, `/prototype-build`, `/prototype-qa` each take an `artifact_dir` or a description.

## What it needs

- macOS with the Xcode Command Line Tools (git, python3).
- Disk: about 10 GB for the Firefox checkout, plus about 5 GB per local-build prototype (source, build output and its test profile).
- For local builds: a Firefox Account for the golden profile.
- For extensions: Firefox Nightly, Developer Edition or Firefox in `/Applications`, and `web-ext` if you want the zip (`npm install --global web-ext`).
- Figma MCP only if you want designs read from or written to Figma.

## Developing these plugins

Edit under the marketplace directory, bump `plugin.json` `version`, commit and push, then `claude plugin update <plugin>@<marketplace>` and restart the session. The plugin cache is keyed by version; unbumped edits are not picked up. Past changes are in [CHANGELOG.md](CHANGELOG.md).

## License

MIT
