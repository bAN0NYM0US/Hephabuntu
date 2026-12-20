# Testing and releases

Versions ship **oldest → newest** (18.0's files, then 20.0's, 22.0's,
24.0's, 26.0's), each only after the previous one is built, VM-tested,
uploaded, and verified through the download script. All files live in
**one GitHub Release — Hephabuntu v1.0** (tag `v1.0`); each version's
assets are named `hephabuntu-X.0-…`, so the per-version `.0` appears
only in ISO/asset filenames — the OS always reports `Hephabuntu XX`.

## Automated VM test

```bash
cd Build
./vm-test/vm-test.sh 24.04            # install mode (default)
./vm-test/vm-test.sh 24.04 --mode live
```

- **≥ 24.04:** Ubuntu Desktop installer *autoinstall* from a NoCloud
  `CIDATA` seed ISO (user `ubuntu`/`ubuntu`, SSH on).
- **≤ 22.04:** Ubiquity *preseed* on a test copy of the ISO, booted with
  the `automatic-ubiquity` kernel token (the harness also strips the
  stock `maybe-ubiquity`/`only-ubiquity` tokens, which would otherwise
  force the Try/Install greeter page back on).
- The shipped ISO is never modified — the harness `xorriso`-maps test
  config into a throwaway copy, boots it in QEMU/KVM with a 40 GiB sparse
  test disk, waits for SSH (`127.0.0.1:2222`), and runs
  `vm-test/smoke-test.sh` in the guest: pretty name `Hephabuntu XX`,
  snapd gone, GRUB timeout, core packages, ssh/docker present,
  compatibility matrix present.
- Logs: `output/vm-test-<ver>-smoke.log`, serial console + test disk kept
  under `vm-test-<major>/` in the work dir for inspection.

A revision is release-ready when its VM test passes; a final manual
exploratory pass by a human is still recommended before publishing.

## How ISOs ship on GitHub (free account)

| Channel | Limit (free) | Verdict for ISOs |
| :--- | :--- | :--- |
| **GitHub Releases** | No total-size or bandwidth limit; ≤1000 assets/release; **each file < 2 GiB** | ✅ Ship split parts here |
| Regular git repo | Files >100 MiB blocked; keep repo ideally <1 GB | ❌ Never commit ISOs |
| Git LFS | 10 GiB storage + 10 GiB bandwidth/**month**, 2 GB/file max | ❌ A few downloads would exhaust it |
| Actions artifacts / Packages | 500 MB each | ❌ Not ISO hosting |

Stock ISOs alone are 2.5 GB (18.04.6) to 6.5 GB (26.04.1) and customized
images are larger, so `Build/release-split.sh` splits each built ISO
into 1800 MiB parts named for the release
(`hephabuntu-18.0-desktop-amd64.iso.part00`, …) with a reassembled-image
SHA256, writes `REASSEMBLE.txt`, and renames the compatibility sheet to
`hephabuntu-18.0-compatibility.tsv`. Publishing (`release-split.sh` prints both commands):

```bash
# first version only — create the unified Release:
gh release create v1.0 --repo bAN0NYM0US/Hephabuntu --title "Hephabuntu v1.0" <notes>
# every version — upload its files into the same Release:
gh release upload v1.0 output/release-parts/hephabuntu-18.0-desktop-amd64.iso/*
```

Users never handle parts manually — the repo-root downloader (the one
downloader for all versions) fetches their chosen version's files from
the v1.0 Release — interactive menu when no version is given — verifies
parts + assembled ISO, and writes the single ISO:

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
```

**Release verification (required before moving to the next version):**
after uploading, run that exact one-liner in a clean directory, confirm
it prints `SHA256 verified: …` matching the Release's
`SHA256SUMS-hephabuntu-X.0-desktop-amd64.iso.txt`, and boot-check the
assembled ISO file itself. Manual reassembly
(`cat hephabuntu-18.0-desktop-amd64.iso.part* > …` +
`sha256sum -c SHA256SUMS.txt`) must agree.
