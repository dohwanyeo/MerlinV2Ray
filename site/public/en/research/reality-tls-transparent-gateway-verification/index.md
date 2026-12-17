# TR-2026-04: VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification for Transparent Gateways

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311968](https://doi.org/10.5281/zenodo.25311968) (Concept DOI: 10.5281/zenodo.25311967)
- **PDF (14247 bytes, MD5 061c2fd73b2abc77a4b8f3de19c238cb)**: https://merlinv2ray.com/en/research/reality-tls-transparent-gateway-verification/paper.pdf
- **License**: CC BY 4.0

## Abstract

Modern active probing and passive TLS fingerprinting distinguish naive proxy handshakes from standard browser traffic by inspecting ClientHello cipher suites, extension ordering, and ALPN negotiation (Frolov & Wustrow, 2019). While Xray-core implements VLESS-XTLS-Reality with uTLS browser mimicry, consumer router plugins often fail to parse Reality URI parameters (pbk, sid, spx, fp, flow) cleanly in minimal BusyBox environments or ship hidden telemetry and commercial ad injections inside router admin panels. This report details MerlinV2Ray's zero-dependency POSIX awk multi-protocol parser (supporting VLESS Reality/TLS, VMess WS/gRPC/TLS, and Shadowsocks Base64 subscriptions) and evaluates a five-gate pre-release CI pipeline combining static contract checks, QEMU cross-architecture execution, BusyBox ash fault injection, and structural DOM/telemetry audits.

**Keywords**: TLS 1.3, VLESS Reality, uTLS Fingerprinting, QEMU User-Mode, Reproducible CI Gates, Zero Telemetry, POSIX Awk Parser

## 1. Zero-Dependency POSIX Awk Multi-Protocol URI Translation

Router userlands strip Python, Perl, Node.js, and jq to conserve flash, offering only BusyBox ash, sed, and awk. MerlinV2Ray implements a self-contained RFC 3986 percent-decoder, URL-safe Base64 normalizer, and JSON string escaper in POSIX awk inside mr_sub.sh. It translates vless:// URIs (mapping security=reality, pbk, sid, spx, fp=chrome, flow=xtls-rprx-vision, and transport settings for tcp, ws, grpc, xhttp/splithttp, and httpupgrade), Base64-encoded vmess:// JSON objects, and both SIP002 and legacy Base64 ss:// URIs into tab-separated records (nodes.tsv).

Every candidate configuration generated from nodes.tsv must pass xray run -test -c and mr_verify_xray_schema before replacing the active xray.json, ensuring malformed subscription entries or truncated Reality public keys cannot corrupt a working gateway.

## 2. Five-Gate Software Verification Without Physical Router Testbeds

Testing router firmware plugins solely by manual inspection risks shipping subtle regressions across CPU architectures or upgrade paths. By combining reproducible container environments (Boettiger, 2015; Lamb & Zacchiroli, 2022) with QEMU user-mode syscall translation, MerlinV2Ray executes five deterministic verification gates on every push and tagged release (summarized in Table 1).

Crucially, Gate 5 also enforces zero remote telemetry inside Module_merlinray.asp: every <script> block is scanned to guarantee zero external http:// or https:// calls, eliminating the remote Gist ad-injection vector prevalent in legacy router proxy packages.

## 3. Verification Scope and Non-Claims

What is verified: Deterministic parsing of VLESS-Reality, VMess-WS-TLS, and Shadowsocks URIs validated by real ARM/AArch64 Xray binaries; live loopback UDP-to-TCP DNS forwarding; historical v1.0.0 and v1.0.1 migration safety; and zero external JavaScript network requests in the router admin panel.

What is not claimed: Client-side uTLS fingerprint mimicry reduces passive ClientHello distinguishability (Frolov & Wustrow, 2019) but does not guarantee immunity against volumetric traffic-analysis classifiers or IP-level endpoint blocking.

## Table 1. Five-Gate Pre-Release CI Verification Architecture for MerlinV2Ray v1.0.2

| Gate | Execution Layer | Target Artifacts | Hard Failure Condition |
| --- | --- | --- | --- |
| Gate 1 | Python Static + Tarball Inspector | 7 .tar.gz archives, install.sh, .valid | CRLF bytes, size >=10 MiB, bad .valid tag, missing sentinel |
| Gate 2 | AST / Token Symmetry Checker | mr_config.sh, install.sh, uninstall.sh | Asymmetric NAT/ipset/cron hooks, killall, /koolshare/bin touch |
| Gate 3 | QEMU User-Static + Python DNS | Packaged ARM & AArch64 xray + chinadns-ng | ABI mismatch, Go kernel mismatch, failed 7913->7914 DNS query |
| Gate 4 | Linux unshare + BusyBox ash | Real v1.0.0/v1.0.1 tarballs -> v1.0.2 | Any of 11 fault injections or migrations leaving bad state |
| Gate 5 | DOM / XML / Hygiene Auditor | Module_merlinray.asp, SVGs, docs, site | External JS URLs, secrets, malformed SVG, forbidden punctuation |

## Defined Terms & Wikidata Grounding

- **MR-TERM-UTLS-REALITY (uTLS Browser-Mimicked VLESS-Reality Outbound)** [Q206494](https://www.wikidata.org/entity/Q206494): A TLS 1.3 transport configuration using Chrome uTLS ClientHello fingerprinting, Curve25519 public-key authentication (pbk/sid), and xtls-rprx-vision flow control without exposing a static server certificate.
- **MR-TERM-QEMU-GATE (Cross-Architecture QEMU User-Mode Binary & Loopback Gate)** [Q624699](https://www.wikidata.org/entity/Q624699): Pre-release CI verification executing packaged ARMv7 and AArch64 ELF binaries via qemu-arm-static and qemu-aarch64-static across real Xray protocol tests and live UDP-to-TCP DNS queries.

## Verified References

1. Frolov, Sergey, Wustrow, Eric (2019). **The use of TLS in Censorship Circumvention**. *Proceedings 2019 Network and Distributed System Security Symposium*. https://doi.org/10.14722/ndss.2019.23511
2. Rescorla, E. (2018). **The Transport Layer Security (TLS) Protocol Version 1.3**. *RFC Editor*. https://doi.org/10.17487/RFC8446
3. Srisuresh, P., Egevang, K. (2001). **Traditional IP Network Address Translator (Traditional NAT)**. *RFC Editor*. https://doi.org/10.17487/RFC3022
4. Leech, M., Ganis, M., Lee, Y., Kuris, R., Koblas, D., Jones, L. (1996). **SOCKS Protocol Version 5**. *RFC Editor*. https://doi.org/10.17487/RFC1928
5. Dickinson, J., Dickinson, S., Bellis, R., Mankin, A., Wessels, D. (2016). **DNS Transport over TCP - Implementation Requirements**. *RFC Editor*. https://doi.org/10.17487/RFC7766
6. Lu, Shuaibing, Pang, Jianmin, Pan, Yaomin, Tan, Jie, Dai, Tao (2015). **A MPI-Friendly Efficient Static Binary Translator Based on QEMU**. *2015 International Conference on Computer Science and Mechanical Automation (CSMA)*. https://doi.org/10.1109/csma.2015.14
7. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
8. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
9. Wilkinson, Mark D., Dumontier, Michel, Aalbersberg, IJsbrand Jan, Appleton, Gabrielle, Axton, Myles, Baak, Arie (2016). **The FAIR Guiding Principles for scientific data management and stewardship**. *Scientific Data*. https://doi.org/10.1038/sdata.2016.18
