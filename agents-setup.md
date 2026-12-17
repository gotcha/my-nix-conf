# Agents setup: poteto-mode, the gt team, and how it is wired into this machine

How this machine's goose agent setup is assembled and kept current. Read this before changing `skills.nix` or the port repo checkout.

## What exists

| Piece | What it is | Where it lives |
|---|---|---|
| poteto-mode (pstack) | goose port of Cursor's pstack plugin — mode, 50+ skills, playbooks, principles | `~/co/poteto-mode-port` (git: buzz relay remote `buzz`, github mirror `origin`) |
| gt team | six specialist goose subrecipes: gt-sleuth, gt-scribe, gt-architect, gt-proto, gt-planner, gt-builder | `agents/gt-*.yaml` in the port repo |
| gt-leader | the one Buzz agent supervising the gt team (persona also mirrored as a skill, see below) | Buzz agent definition; `skills/gt-leader/` in the port repo |
| dr-eggbot | agent factory skill + recipe (owner-reviewed draft flow) | `skills/dr-eggbot/`, `recipes/dr-eggbot.yaml` in the port repo |

## How it is wired (`skills.nix`)

`skills.nix` is a Home Manager module imported from `home.nix` on the Mac and `home/linux.nix` in the Omarchy VM. It does three things on each host:

1. **Skills**: symlinks each listed directory of `~/co/poteto-mode-port/skills/<name>` into `~/.agents/skills/<name>` as an out-of-store symlink. Live checkout = instant edits, but `agent-source-registry.nix` is the registry shared by Home Manager and the Linux validator — a new skill only reaches agents after its name is added there and you switch. Adding a skill: edit the port repo (or sync upstream), add the name to the sorted list in the registry, `darwin-rebuild switch` (needs your sudo).
2. **Goose config**: symlinks `hints/pstack-models.md` → `~/.config/goose/pstack-models.md` and a host-specific rules file → `~/.config/goose/AGENTS.md`. The Mac uses the canonical `AGENTS.md`; Linux uses `AGENTS-OMARCHY.md`.
3. **Recipes/agents**: an activation script COPIES (not symlinks — goose's loader uses `O_NOFOLLOW`, symlinks get `ELOOP`) `poteto-mode.yaml`, `poteto-agent.yaml`, `comment-sicko.yaml`, `dr-eggbot.yaml` and all `gt-*.yaml` from `~/co/poteto-mode-port/{recipes,agents}` into `~/.config/goose/recipes/`. Copies refresh on each switch; recipe edits in the port repo go live at the next switch. The installer preserves existing destinations with numbered backups, replaces destination symlinks rather than writing through them, and rolls back the current invocation if a commit rename fails.

### Source roots on each host

The Mac sets `agentSources.root` to `~/co`. Its existing workflow keeps live skill checkouts there and refreshes copied recipes on the next Darwin switch.

Linux does not assume a username or a checkout location. Set `OMARCHY_SKILLS_ROOT` to an absolute parent containing manually cloned and reviewed `skills` and `poteto-mode-port` directories. Build or apply the configuration with `nix run .#nhswitch -- build` or `nix run .#nhswitch -- switch` as the normal VM user. A null root disables all checkout-backed skill links and recipe copies. No clone or network operation occurs for these optional sources during activation.

Read [the Omarchy application guide](docs/OMARCHY.md), [the source and security boundaries](docs/SECURITY.md), and [the verification guide](docs/TESTING.md) before working in the VM. The Mac's machine rules and Darwin switch commands do not apply there.

## Where the gt-* crowd comes from

The team is goose-native (not upstream pstack). `agents/gt-*.yaml` were generated with the `dr-eggbot` factory skill on 2026-10-02 (port repo commit `452bfea`, built by Honey) from poteto's "Complete Guide to pstack Pt. 2" — one subrecipe per pipeline phase (understand → specify → design → prototype → plan → build/verify). `gt-leader` is the single Buzz agent you talk to; it delegates to the subrecipes (function-call semantics, results return into its context) instead of six chatty bots. The gt-leader persona also ships as `skills/gt-leader/` so plain goose/agentaps sessions can load it. Upstream syncs must NOT overwrite `agents/gt-*.yaml`, `skills/{dr-eggbot,gt-leader}/`, `recipes/` — they are port-local.

## Keeping poteto-mode up to date

The port repo pins upstream in `PORTING.md` (header line: commit + plugin version + sync date) and documents the 6-step sync process in its "Syncing upstream" section:

1. sparse-fetch `github.com/cursor/plugins`, `git diff --name-status <pin> main -- pstack/`
2. classify each file; verbatim-overwrite files identical to the old pin, three-way `git merge-file` the adapted ones (ours, base = old pin, theirs = new)
3. resolve hunks: keep goose adaptations our-side, take upstream prose and retarget (`Task`→`delegate`, model slugs→`inherit-parent`, cursor paths→goose paths)
4. sweep reintroduced cursor-isms (`subagent_type`, `AskQuestion`, `.cursor/rules`, slugs, `/loop`) — only `PORT-GAP:` notes may survive
5. validate: `goose recipe validate` on all yamls, `goose skills list` count, frontmatter `name`+`description` only
6. update the pin in `PORTING.md` + counts in `README.md`; commit on a branch, review, merge

Then on this machine: add/remove names in `agent-source-registry.nix` to match `ls skills/`, `darwin-rebuild build --impure --flake <worktree>` to verify, and hand the owner the switch line. `agents-setup.md` (this file) rides along whenever the mechanism changes.

Current synced pin: see `PORTING.md` in the port repo (source of truth for the number).
