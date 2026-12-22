# Agents context

This file provides guidance to coding agents (Claude Code, OpenCode, etc.) when
working with code in this repository.

> [!warning] Documentation is WIP
>
> The repo's documentation has not been updated to meet the new guidelines.
>
> The old version of `AGENTS.md` is at `AGENTS.old.md`

## Overview

This is a [**Home Manager**](https://github.com/nix-community/home-manager)
configuration repository for a NixOS system. It manages user-level packages,
dotfiles, and services declaratively as a flake.

- `home.nix`: Imports the Home Manager modules in `modules/`, one per concern.
- `files/`: Static configuration files used by those modules.
- `docs/`: Longer, more detailed docs that do not directly fit elsewhere.
- `private/` holds machine-local configuration tracked as placeholders whose
  real values live only in the working tree.

Some directories have their own `AGENTS.md`, which AI agents are expected to
load automatically into context when working in that directory.

## Build & Apply Commands

- Build-related commands:
  - `nix flake update` to update pinned flake inputs.
  - `hm-build` builds the home-manager config into `./result`
    - A Fish abbreviation for the user.
    - Use `home-manager build --flake .#abclop99` from inside the repo.
    - Per-variant outputs are under `./result/specialisation/{specialization}/`.
  - `hm-switch` builds and switches the current home system.
    - A Fish abbreviation for the user.
    - Use
      `home-manager switch --flake .#abclop99 --specialisation (darkman get)`
      from inside the repo.
    - Selects a specialization with `darkman get`.
      - Replace `(darkman get)` with the specialization (e.g. `light`, `dark`)

## Conventions

- Committing
  - Use atomic commits when possible: each commit is responsible for one thing
    and one thing only.
  - Commit messages use gitmoji format: an emoji prefix plus a scope in
    parentheses, where the scope is the module or area name. Gitmojis are found
    at `gitmoji list`.
- Formatting:
  - Markdown: Use `prettier` with `--prose-wrap always`.
  - Nix: Use `nixfmt`.
  - See the `editor.nix` module and `hx --health [language]` for other languages
  - Prefer using `--` over em dashes (`—`).
- Prefer Fish-compatible commands for the user unless the user is in a
  `nix shell` (which uses `bash` by default).

## Other rules

- Ask before running anything disruptive to the live session. This includes
  `hm-switch`, starting `hyprlock` (even for a `timeout` config audit),
  restarting certain user units such as `eww-daemon` or `hypridle`, and
  `darkman toggle`.
- Do **not** try to get around any restrictions without explicit permission from
  the user.

## Documentation Guidelines

_This document is intended to be portable to different codebases and repos._

Use this document for code reviews, human onboarding, and setting
repository-wide standards. It covers active docs and code comments. Intentional
archives (records kept for history) are out of scope, not banned.

Apply these guidelines whenever writing, editing, or reviewing documentation.
For edits and reviews, apply them only to the changed text or code and anything
it interacts with.

### 1. Core Principles

Follow established language or project conventions where they exist. These
principles are defaults; a good enough reason can override them.

- **Accuracy:** Write only claims that match the system.
  - When a doc and the system disagree, one of them is wrong; fix it, don't
    reword around it.
  - Preventing rot matters little if the source itself is incorrect.
- **Where it goes:**
  - **Single source of truth (SSOT):** Maintain one authoritative place per fact
    and link to it. Restate a fact only when a link cannot be followed, pointing
    back to the source.
  - **Close to the change:** Place documentation next to what it describes—such
    as beside an invariant or inside a documentation comment—so editors see it
    immediately. Use separate docs only when local placement is impossible.
- **Write for the future audience:** Document what future readers will need to
  maintain or modify the system.
  - **Include:** Intent, constraints, trade-offs, non-obvious behavior, and edge
    cases.
  - **Leave out:** What the interface, tool, or listing already states, and
    details relevant only to the immediate change (put those in the commit
    message). This is based on the content, so changing the format does not
    "fix" an anti-pattern.
  - **Open with what it covers:** Let readers immediately determine if the
    document is relevant.
- **Timeless:**
  - **No history:** Active docs and code comments don't record change history,
    dated measurements, or verification runs.
  - **Durable content:** Avoid claims and references that break when unrelated
    things change -- "currently," "the only," "the largest," counts ("three
    modules"), line numbers, and measurements without their conditions.
- **Make it readable:** Formatting allowed content
  - **Wording:** Aim for clarity, not brevity: use plain words, and don't delete
    words the audience needs. Fragments are fine when nothing is missing.
  - **Structure:**
    - Tables and bullets for enumerable facts. Use nested bullets for multiple
      closely related points among less related points.
    - Use a reasonable line width such as 80 characters.
  - **One main point per item:** Lead with the claim; one claim per paragraph or
    bullet. Anything unrelated to the main point goes in a different block.
    Supporting claims are okay.
  - **Terms:** One established word or phrase per concept, and keep using it.
    - If none exists, use a plain English phrase.
    - Coin a term only when nothing else fits. Define it where it is used, or in
      one authoritative place and link to that definition from other uses. _Keep
      coined terms to a minimum._

### 2. Where Information Belongs

- **Files -- Scope**
  - **Top:** State what the file covers so readers can tell if it's relevant.
  - **Focus:** Keep the file focused on one topic.

- **Code and types -- Self-documenting mechanics**
  - **Put here:** Clear variable and function names, strict type signatures,
    assertions, and schema definitions.
  - **Not here:** Comments that only restate what the names or types already
    say, unless required by language convention.

- **Comments -- Context at the file, line, or interface level**
  - **Inline comment:** Local design decisions, workarounds, quirks, regex
    explanations, and invariant assumptions.
  - **Documentation comment:** What users need to know without reading the code.
    Follow the language convention or use regular comments; omit irrelevant
    implementation details.
  - **Not here:** Line-by-line narration, commented-out code, history, or TODOs
    without an issue link.

- **Entry points -- Where to start**
  - **`README.md`**
    - **Overview:** Gives readers the high-level picture of what the project
      provides. Add supporting sections only when there is content to put in
      them.
    - **Getting started:** Human-facing introduction. Explains what the
      repository is, what it requires, and how to set it up and use it; links to
      deeper documentation.
  - **`AGENTS.md` -- Working reference:** Agent-facing context for changing the
    repository. Covers layout, detailed commands and caveats, rules and
    conventions, and documentation guidelines; links to authoritative docs for
    detail.
  - **Shared facts:**
    - **Project summary:** Keep the brief project summary in both entry points.
      Both need immediate orientation, and the summary is concise and stable,
      so the copies are unlikely to drift.
    - **All other facts:** Designate one source as authoritative and link to it;
      keep duplicated surfaces minimal.
  - **Not here:** Prose tutorials, file listings, architectural essays, history,
    or full directory trees. For `AGENTS.md`, avoid duplicating rules from
    shared agent files.

- **Separate docs -- Details that do not fit in a comment or an entry point**
  - **Put here:** Architecture, runbooks, onboarding, and design rationale. Link
    them from supporting code or entry points.
  - **Not here:** Session logs, scratch notes, or file-by-file code trees.

### 3. The Anti-Pattern Blacklist (Auto-Reject in Review)

Reviewers and agents **must reject** diffs that introduce:

- **Changing _formatting_ to dodge _content_ rules:** What to write is based on
  content. Do not write:
  - Directory listings in prose
  - Command output paraphrasing as bullets
- **Directory and module listings:** Do not commit file trees or manual module
  inventories; use file system commands or IDE search instead. Whether something
  counts as listings depends on the contents, not the format.
- **Volatile anchors:** Do not reference line numbers, WIP commit hashes, or
  temporary branch names. Use symbol names or stable file paths.
- **Ephemeral dumps:** Do not commit debug logs, one-off terminal outputs,
  scratchpad notes, or agent thought traces.
- **Changelog narratives:** Do not record past states or recent additions in
  active docs. State only how the system currently behaves.
- **Command output paraphrasing:** Do not summarize CLI or test suite output;
  state the command required to inspect it.
- **Buried points:** Lead each paragraph or bullet with its main claim. A block
  of text with multiple main points is _not allowed_.
- **Unnested related points:** When several related points would otherwise sit
  at the same level as unrelated bullets, nest them under a shared parent
  bullet.

### 4. Maintenance Without Relying on Heroic Diligence

Structure documentation to resist rot automatically:

- **Co-locate docs with code:** Keep module-level invariants at the top of the
  source file so they remain visible during edits.
- **Executable documentation:** Prefer doctests, CI examples, and
  self-documenting task runners (`Makefile`, `package.json`) over static prose
  instructions.
- **Link by symbol:** Reference code via classes, functions, or config keys so
  global search and rename tools update links automatically.
- **Atomic PR rule:** Update canonical documentation in the same commit as
  behavior, flag, or environment changes.
- **Prune aggressively:** Delete outdated or unverifiable documentation rather
  than leaving misleading files.
