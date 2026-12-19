# Testing and releases

## Automated VM test

```bash
cd Build
./vm-test/vm-test.sh 24.04            # install mode (default)
./vm-test/vm-test.sh 24.04 --mode live
```

- **≥ 24.04:** Ubuntu Desktop installer *autoinstall* from a NoCloud
  `CIDATA` seed ISO (user `ubuntu`/`ubuntu`, SSH on).
- **≤ 22.04:** Ubiquity *preseed* embedded in a test copy of the ISO.
- The shipped ISO is never modified — the test harness `xorriso`-maps
  boot-config kernel parameters into a throwaway copy, boots it in
  QEMU/KVM with a 40 GiB sparse test disk, waits for SSH
  (`127.0.0.1:2222`), and runs `vm-test/smoke-test.sh` in the guest:
  pretty name `Hephabuntu XX`, snapd gone, GRUB timeout, core packages,
  ssh/docker present, compatibility matrix present.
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
images are larger, so `release-split.sh` splits each ISO into 1800 MiB
parts with a reassembled-image SHA256. Downloaders run:

```bash
cat hephabuntu-24.04-desktop-amd64.iso.part* > hephabuntu-24.04-desktop-amd64.iso
sha256sum -c SHA256SUMS.txt
```

Attach the parts, `SHA256SUMS.txt`, `SHA256SUMS-parts.txt`, and the
per-version `hephabuntu-<ver>-compatibility.tsv` (from the build output)
to the Release, with the reassembly instructions in the release notes.
