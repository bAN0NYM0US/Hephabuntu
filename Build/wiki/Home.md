# Hephabuntu Wiki

**Hephabuntu** (Hephaestus Ubuntu) is a Snap-free Ubuntu LTS-based OS
pre-configured for homelab/self-hosting, local AI, and remote gaming —
accessed from macOS, iOS, and iPadOS over Tailscale.

The pretty name the OS reports is `Hephabuntu XX`, where XX is the Ubuntu
major version: **18, 20, 22, 24, 26** (from Ubuntu 18.04, 20.04, 22.04,
24.04, 26.04 LTS). All five builds' files live in **one GitHub Release —
Hephabuntu v1.0** — each version's assets named
`hephabuntu-X.0-desktop-amd64.iso…` (the per-version `.0` is in the ISO
filename only; the OS itself always says just `Hephabuntu XX`).

## Get an ISO (easiest way)

One command downloads every release part, verifies SHA256 checksums, and
assembles the single installable ISO for you — nothing to fetch or join by
hand:

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
```

(`18` → `20`, `22`, `24`, `26` for the other versions — or run it with
**no version** in a terminal and pick from the menu of versions in the
release.) Details, options, and the manual fallback are on
[[Installation]].

## Versions

Each version has its own page with the full change log — everything
branded, removed, added, tweaked, attempted, and skipped:

| Release | Built from | Page | Status |
| :--- | :--- | :--- | :--- |
| Hephabuntu 18.0 | Ubuntu 18.04.6 LTS | [[Hephabuntu-18]] | Build/test in progress |
| Hephabuntu 20.0 | Ubuntu 20.04.6 LTS | [[Hephabuntu-20]] | Queued after 18.0 |
| Hephabuntu 22.0 | Ubuntu 22.04.5 LTS | [[Hephabuntu-22]] | Built; final rebuild + test in sequence |
| Hephabuntu 24.0 | Ubuntu 24.04.5.1 LTS | [[Hephabuntu-24]] | Built, VM smoke-test passed; final rebuild in sequence |
| Hephabuntu 26.0 | Ubuntu 26.04.1 LTS | [[Hephabuntu-26]] | Built, VM smoke-test passed; final rebuild in sequence |

Versions are finished oldest → newest: build, VM test, upload into the
Hephabuntu v1.0 Release, and a verified end-to-end download-script test
for that version, then the next version.

## Start here

- [[Installation]] — the one-command ISO download, flashing, first run
- [[Hephabuntu-18]] … [[Hephabuntu-26]] — per-version change logs
- [[Building-the-ISO]] — build every revision yourself with the script in `Build/`
- [[Manual-Setup]] — the same build step by step, no script (Cubic GUI variant included)
- [[Compatibility-Matrix]] — which apps exist on which revision, and known skips
- [[Testing-and-Releases]] — VM smoke tests, checksums, and how ISOs ship on GitHub (split parts, 2 GiB limit)

The build system itself lives in the repository's [`Build/`](https://github.com/bAN0NYM0US/Hephabuntu/tree/main/Build)
directory. Finished ISOs are attached to
[Releases](https://github.com/bAN0NYM0US/Hephabuntu/releases) — never
committed to git.
