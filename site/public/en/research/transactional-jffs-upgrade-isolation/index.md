# TR-2026-03: Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback on JFFS2 Router Storage

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311966](https://doi.org/10.5281/zenodo.25311966) (Concept DOI: 10.5281/zenodo.25311965)
- **PDF (14478 bytes, MD5 7ae5b3454b0e074adaf8abdf934e132b)**: https://merlinv2ray.com/en/research/transactional-jffs-upgrade-isolation/paper.pdf
- **License**: CC BY 4.0

## Abstract

Embedded router plugins written in POSIX shell commonly violate two foundational systems principles: they overwrite shared executables in /koolshare/bin (and terminate processes via global killall), and they perform non-atomic file replacements across tmpfs (/tmp) and flash (/jffs) without checking copy or rename exit codes. During an independent fault-injection audit of v1.0.1, simulating a backup copy failure followed by an installation failure revealed a severe state-machine flaw where the rollback handler fell into its fresh-install cleanup branch and deleted /koolshare/merlinray. This report formalizes the v1.0.2 transactional storage and process-isolation design, combining pre-mutation SHA-256 manifest verification, same-filesystem staging renames, /proc/<pid>/cmdline ownership checks, and non-destructive conflict detection.

**Keywords**: Transactional Recovery, JFFS2 Flash Storage, Atomic Rename, Namespace Isolation, BusyBox Ash, Fault Injection, Rollback Safety

## 1. Write-Ahead Snapshot Verification and Three-Branch Rollback

Classical transaction recovery (Haerder & Reuter, 1983) requires undo logs to be durably written and verified before any in-place pages are mutated. Applying this principle to BusyBox ash on router flash, install.sh in v1.0.2 enumerates every existing file under /koolshare/merlinray plus owned scripts and UI assets, copies each file into BACKUP_DIR, verifies source-to-backup SHA-256 equality, and records the digest in manifest.tsv BEFORE stopping running daemons or modifying /koolshare.

If any backup step fails, abort_pre_mutation terminates immediately with zero changes to running processes or flash files. Once mutation begins, rollback_and_fail strictly partitions recovery into three branches: (A) fresh installation (HAD_PREV_INSTALL=0), where partial files are removed; (B) verified upgrade (HAD_PREV_INSTALL=1 and BACKUP_VERIFIED=1), where backup contents are first staged into /koolshare/.merlinray_restore.$$ on the same filesystem and verified against manifest.tsv prior to atomic directory replacement; and (C) unverified state, where destructive rm -rf is strictly forbidden and emergency snapshots are retained.

## 2. Same-Filesystem Subscription Commits and Least-Common-Mechanism Isolation

Following Saltzer and Schroeder's least-common-mechanism principle (1975), MerlinV2Ray places all executables under /koolshare/merlinray/bin/{xray,chinadns-ng} and tracks processes via PID files cross-checked against /proc/<pid>/cmdline. Even when migrating from legacy v1.0.0 (which lacked PID files and placed binaries in /koolshare/bin), v1.0.2 never invokes the legacy v1.0.0 mr_config.sh stop script; instead, pause_previous_merlinray_daemons scans /proc/<pid>/cmdline strictly for /koolshare/merlinray/ paths, leaving foreign /koolshare/bin/xray daemons untouched.

Similarly, mr_sub.sh stages candidate .nodes.tsv.new.$$ and .xray.json.new.$$ inside /koolshare/merlinray rather than /tmp, ensuring mv executes an intra-filesystem rename(2) and verifying post-commit SHA-256 digests before updating DBus metadata.

## 3. Verification Scope and Non-Claims

All eleven fault-injection scenarios in Table 1 are executed automatically on every commit in CI Gate 4 inside an isolated Linux mount namespace under BusyBox ash, downloading the exact SHA-256-verified v1.0.0 and v1.0.1 release tarballs from GitHub Releases.

Non-claim: While intra-directory rename(2) is atomic at the Linux VFS layer, abrupt physical power loss during raw NAND/NOR JFFS2 garbage-collection erase blocks remains governed by the underlying kernel MTD driver.

## Table 1. Fault-Injection Matrix and Verified Transactional Outcomes in MerlinV2Ray v1.0.2

| Injected Fault | Trigger Stage | v1.0.2 Invariant Enforced | Verified Post-Fault State |
| --- | --- | --- | --- |
| Backup cp failure | Pre-install backup | Abort while BACKUP_VERIFIED=0 | Exit 1; old daemons & nodes.tsv untouched |
| Binary fail on upgrade | Post-copy start | Staged restore from verified manifest | Exit 1; prior version & daemons restored |
| Partial mv fail in sync | Subscription commit | Same-FS staging + SHA-256 commit check | Exit 1; prior nodes.tsv, xray.json & DBus kept |
| Reload fail on IP change | Hot reload | Decouple dataplane teardown from cron | Exit 1; no-resolv cleared; cron heals next tick |
| Foreign /koolshare/bin/xray | v1.0.0 -> v1.0.2 | /proc/<pid>/cmdline path ownership | Foreign PID alive; shared binaries byte-intact |

## Defined Terms & Wikidata Grounding

- **MR-TERM-TX-ROLLBACK (Pre-Mutation Manifest-Verified Staged Rollback)** [Q620558](https://www.wikidata.org/entity/Q620558): A three-branch installer transaction that hashes every existing file into manifest.tsv before pausing daemons, stages rollback directories on the target filesystem, and forbids rm -rf on unverified backups.
- **MR-TERM-IPTABLES-ISOLATION (Non-Destructive Netfilter Chain Coexistence)** [Q284612](https://www.wikidata.org/entity/Q284612): Isolating all transparent proxy rules inside a dedicated MERLINRAY NAT chain and refusing startup when foreign chains occupy PREROUTING without invoking third-party stop scripts.

## Verified References

1. Haerder, Theo, Reuter, Andreas (1983). **Principles of transaction-oriented database recovery**. *ACM Computing Surveys*. https://doi.org/10.1145/289.291
2. Saltzer, J.H., Schroeder, M.D. (1975). **The protection of information in computer systems**. *Proceedings of the IEEE*. https://doi.org/10.1109/PROC.1975.9939
3. Eastlake, D., Hansen, T. (2011). **US Secure Hash Algorithms (SHA and SHA-based HMAC and HKDF)**. *RFC Editor*. https://doi.org/10.17487/RFC6234
4. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
5. Wilson, Greg, Bryan, Jennifer, Cranston, Karen, Kitzes, Justin, Nederbragt, Lex, Teal, Tracy K. (2017). **Good enough practices in scientific computing**. *PLOS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1005510
6. Sandve, Geir Kjetil, Nekrutenko, Anton, Taylor, James, Hovig, Eivind (2013). **Ten Simple Rules for Reproducible Computational Research**. *PLoS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1003285
7. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
8. Sundaresan, Srikanth, de Donato, Walter, Feamster, Nick, Teixeira, Renata, Crawford, Sam, Pescapè, Antonio (2012). **Measuring home broadband performance**. *Communications of the ACM*. https://doi.org/10.1145/2366316.2366337
