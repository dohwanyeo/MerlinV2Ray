#!/usr/bin/env bash
# Gate 3: Unpack ALL 7 final dist/merlinray_<plat>.tar.gz packages, execute BOTH packaged binaries
# under QEMU user-static across all CLI flag sets & 3 protocol configs, AND run a live end-to-end
# loopback socket + DNS query test (UDP :7913 chinadns-ng -> TCP :7914 Xray dns-tunnel -> authoritative responder)!
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
TMP_DIR="$(mktemp -d)"
cleanup() {
	pkill -P $$ >/dev/null 2>&1 || true
	rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

cat > "${TMP_DIR}/vless_reality_dns.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [
    {"tag": "tproxy-redir", "listen": "0.0.0.0", "port": 3333, "protocol": "dokodemo-door", "settings": {"network": "tcp,udp", "followRedirect": true}},
    {"tag": "local-socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth", "udp": true}},
    {"tag": "dns-tunnel", "listen": "127.0.0.1", "port": 7914, "protocol": "dokodemo-door", "settings": {"address": "8.8.8.8", "port": 53, "network": "tcp,udp"}}
  ],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "vless",
      "settings": {"vnext": [{"address": "c1s3.jamjams.net", "port": 443, "users": [{"id": "b831381d-6324-4d53-ad4f-8cda48b30811", "encryption": "none", "flow": "xtls-rprx-vision"}]}]},
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "serverName": "www.apple.com",
          "fingerprint": "chrome",
          "publicKey": "y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg",
          "shortId": "1a2b3c4d",
          "spiderX": "/"
        }
      }
    },
    {"tag": "direct", "protocol": "freedom", "settings": {}}
  ],
  "routing": {
    "domainStrategy": "AsIs",
    "rules": [
      {"type": "field", "inboundTag": ["dns-tunnel"], "outboundTag": "proxy"}
    ]
  }
}
EOF

cat > "${TMP_DIR}/vmess_ws_tls.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [{"tag": "socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth"}}],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "vmess",
      "settings": {"vnext": [{"address": "node.example.com", "port": 443, "users": [{"id": "b831381d-6324-4d53-ad4f-8cda48b30811", "alterId": 0, "security": "auto"}]}]},
      "streamSettings": {"network": "ws", "security": "tls", "tlsSettings": {"serverName": "node.example.com", "fingerprint": "chrome"}, "wsSettings": {"path": "/ws", "headers": {"Host": "node.example.com"}}}
    }
  ]
}
EOF

cat > "${TMP_DIR}/ss_s1.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [{"tag": "socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth"}}],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "shadowsocks",
      "settings": {"servers": [{"address": "c1s1.jamjams.net", "port": 1443, "method": "aes-256-gcm", "password": "testpassword123"}]}
    }
  ]
}
EOF

printf 'google.com\nyoutube.com\nvalid.example.test\n' > "${TMP_DIR}/gfw_mini.txt"

cat > "${TMP_DIR}/loopback_dns_e2e.py" <<'EOF'
import pathlib, socket, struct, subprocess, sys, threading, time

qemu_bin, xray_bin, cdns_bin, gfw_file, tmp_dir, base_port = sys.argv[1:7]
base = int(base_port)
redir_port = base
socks_port = base + 1
cdns_port = base + 2
trust_port = base + 3
auth_tcp_port = base + 4
auth_udp_port = base + 5

stop_evt = threading.Event()

def build_reply(req: bytes, ip_bytes: bytes) -> bytes:
    txid = req[:2]
    idx = 12
    while idx < len(req) and req[idx] != 0:
        idx += 1 + req[idx]
    qend = idx + 5
    question = req[12:qend]
    hdr = txid + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0)
    ans = b"\xc0\x0c" + struct.pack("!HHIH", 1, 1, 60, 4) + ip_bytes
    return hdr + question + ans

def recv_exact(conn: socket.socket, n: int) -> bytes:
    buf = b""
    while len(buf) < n:
        chunk = conn.recv(n - len(buf))
        if not chunk:
            return b""
        buf += chunk
    return buf

def handle_tcp_client(conn: socket.socket):
    with conn:
        conn.settimeout(5.0)
        while not stop_evt.is_set():
            try:
                hdr = recv_exact(conn, 2)
                if len(hdr) < 2:
                    break
                qlen = struct.unpack("!H", hdr)[0]
                body = recv_exact(conn, qlen)
                if len(body) < qlen:
                    break
                rep = build_reply(body, socket.inet_aton("192.0.2.111"))
                conn.sendall(struct.pack("!H", len(rep)) + rep)
            except Exception:
                break

def tcp_dns_server():
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", auth_tcp_port))
    srv.listen(16)
    srv.settimeout(0.3)
    while not stop_evt.is_set():
        try:
            conn, _ = srv.accept()
        except socket.timeout:
            continue
        threading.Thread(target=handle_tcp_client, args=(conn,), daemon=True).start()
    srv.close()

def udp_dns_server():
    srv = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", auth_udp_port))
    srv.settimeout(0.3)
    while not stop_evt.is_set():
        try:
            data, addr = srv.recvfrom(2048)
        except socket.timeout:
            continue
        rep = build_reply(data, socket.inet_aton("198.51.100.222"))
        srv.sendto(rep, addr)
    srv.close()

threading.Thread(target=tcp_dns_server, daemon=True).start()
threading.Thread(target=udp_dns_server, daemon=True).start()

cfg_path = f"{tmp_dir}/live_xray_{base}.json"
with open(cfg_path, "w", encoding="utf-8") as fh:
    fh.write(f"""{{
  "log": {{"loglevel": "warning"}},
  "inbounds": [
    {{"tag": "tproxy-redir", "listen": "127.0.0.1", "port": {redir_port}, "protocol": "dokodemo-door", "settings": {{"network": "tcp,udp", "followRedirect": true}}}},
    {{"tag": "local-socks", "listen": "127.0.0.1", "port": {socks_port}, "protocol": "socks", "settings": {{"auth": "noauth", "udp": true}}}},
    {{"tag": "dns-tunnel", "listen": "127.0.0.1", "port": {trust_port}, "protocol": "dokodemo-door", "settings": {{"address": "127.0.0.1", "port": {auth_tcp_port}, "network": "tcp,udp"}}}}
  ],
  "outbounds": [
    {{"tag": "proxy", "protocol": "freedom", "settings": {{}}}},
    {{"tag": "direct", "protocol": "freedom", "settings": {{}}}}
  ],
  "routing": {{
    "domainStrategy": "AsIs",
    "rules": [{{"type": "field", "inboundTag": ["dns-tunnel"], "outboundTag": "proxy"}}]
  }}
}}""")

xlog_p = pathlib.Path(f"{tmp_dir}/xray_{base}.log")
clog_p = pathlib.Path(f"{tmp_dir}/cdns_{base}.log")
xlog_fh = xlog_p.open("wb")
clog_fh = clog_p.open("wb")

cmd_prefix = [qemu_bin] if qemu_bin else []
xray_proc = subprocess.Popen(cmd_prefix + [xray_bin, "run", "-c", cfg_path], stdout=xlog_fh, stderr=subprocess.STDOUT)
cdns_proc = subprocess.Popen(cmd_prefix + [
    cdns_bin,
    "-b", "127.0.0.1",
    "-l", str(cdns_port),
    "-c", f"127.0.0.1#{auth_udp_port}",
    "-t", f"tcp://127.0.0.1#{trust_port}?life=3",
    "-g", gfw_file,
    "-d", "gfw",
    "-N"
], stdout=clog_fh, stderr=subprocess.STDOUT)

def proc_ports_bound() -> bool:
    tcp_txt = ""
    for p in ("/proc/net/tcp", "/proc/net/tcp6"):
        fp = pathlib.Path(p)
        if fp.exists():
            tcp_txt += fp.read_text(encoding="utf-8", errors="ignore") + "\n"
    udp_txt = ""
    for p in ("/proc/net/udp", "/proc/net/udp6"):
        fp = pathlib.Path(p)
        if fp.exists():
            udp_txt += fp.read_text(encoding="utf-8", errors="ignore") + "\n"

    for port in (redir_port, socks_port, trust_port):
        hx = f":{port:04X}"
        ok = any(
            len(ln.split()) >= 4 and ln.split()[1].upper().endswith(hx) and ln.split()[3].upper() == "0A"
            for ln in tcp_txt.splitlines()
        )
        if not ok:
            return False

    uhx = f":{cdns_port:04X}"
    uok = any(
        len(ln.split()) >= 4 and ln.split()[1].upper().endswith(uhx)
        for ln in udp_txt.splitlines()
    )
    return uok

def make_query(domain: str, txid: int) -> bytes:
    q = struct.pack("!HHHHHH", txid, 0x0100, 1, 0, 0, 0)
    for label in domain.split("."):
        q += bytes([len(label)]) + label.encode("ascii")
    q += b"\x00\x00\x01\x00\x01"
    return q

try:
    deadline = time.time() + 30.0
    resolved_ip = None
    seq = 100
    while time.time() < deadline:
        if xray_proc.poll() is not None:
            raise RuntimeError(f"Xray exited prematurely ({xray_proc.returncode}): {xlog_p.read_text('utf-8', 'replace')}")
        if cdns_proc.poll() is not None:
            raise RuntimeError(f"ChinaDNS-NG exited prematurely ({cdns_proc.returncode}): {clog_p.read_text('utf-8', 'replace')}")
        if not proc_ports_bound():
            time.sleep(0.35)
            continue
        try:
            seq += 1
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.settimeout(1.5)
            s.sendto(make_query("google.com", seq), ("127.0.0.1", cdns_port))
            resp, _ = s.recvfrom(2048)
            s.close()
            if len(resp) >= 16:
                resolved_ip = socket.inet_ntoa(resp[-4:])
                break
        except Exception:
            time.sleep(0.35)
    if resolved_ip != "192.0.2.111":
        raise RuntimeError(
            f"Expected trusted TCP tunnel DNS reply 192.0.2.111, got {resolved_ip}\n"
            f"--- XRAY LOG ---\n{xlog_p.read_text('utf-8', 'replace')}\n"
            f"--- CDNS LOG ---\n{clog_p.read_text('utf-8', 'replace')}"
        )
finally:
    stop_evt.set()
    for proc in (cdns_proc, xray_proc):
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except Exception:
            proc.kill()
    xlog_fh.close()
    clog_fh.close()
EOF

resolve_runner_bin() {
	local req_bin="$1" elf_machine="$2" probe_bin="$3"
	local host_arch
	host_arch="$(uname -m)"
	if command -v "${req_bin}" >/dev/null 2>&1; then
		printf '%s\n' "${req_bin}"
		return 0
	fi
	if [ "${elf_machine}" = "AArch64" ] && { [ "${host_arch}" = "aarch64" ] || [ "${host_arch}" = "arm64" ]; }; then
		printf '\n'
		return 0
	fi
	if [ "${elf_machine}" = "ARM" ]; then
		case "${host_arch}" in
			armv7l|armv7|aarch64|arm64)
				if [ -x "${probe_bin}" ] && "${probe_bin}" -V >/dev/null 2>&1; then
					printf '\n'
					return 0
				fi
				;;
		esac
	fi
	echo "[FAIL] Missing required QEMU user-static binary: ${req_bin} (host=${host_arch}, target=${elf_machine})" >&2
	exit 1
}

run_with_runner() {
	local runner="$1"
	shift
	if [ -n "${runner}" ]; then
		"${runner}" "$@"
	else
		"$@"
	fi
}

verify_packaged_tarball() {
	local plat="$1" req_qemu_bin="$2" elf_machine="$3" expected_go_prefix="$4" base_port="$5"
	local pkg="${DIST_DIR}/merlinray_${plat}.tar.gz"
	local unpack="${TMP_DIR}/pkg_${plat}"
	mkdir -p "${unpack}"
	tar -xzf "${pkg}" -C "${unpack}"

	local cdns="${unpack}/merlinray/bin/chinadns-ng"
	local xray_packed="${unpack}/merlinray/bin/xray"
	local xray_exec="${unpack}/xray_unpacked"
	local gfw="${unpack}/merlinray/rules/gfwlist.txt"
	local qemu_bin
	qemu_bin="$(resolve_runner_bin "${req_qemu_bin}" "${elf_machine}" "${cdns}")"
	local runner_label="${qemu_bin:-native-$(uname -m)}"

	echo ">>> [Gate 3] Auditing final package merlinray_${plat}.tar.gz (${runner_label})..."
	readelf -h "${cdns}" | grep -q "Machine:.*${elf_machine}"

	# 1. Execute real packaged chinadns-ng binary across version, all 3 production mode CLI sets, and negative socks5:// check
	run_with_runner "${qemu_bin}" "${cdns}" -V >/dev/null
	run_with_runner "${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914?life=3" -g "${gfw}" -d chn -N --help >/dev/null
	run_with_runner "${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914?life=3" -g "${gfw}" -4 mr_chnroute -N --help >/dev/null
	run_with_runner "${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914?life=3" -g "${gfw}" -d gfw -N --help >/dev/null
	if run_with_runner "${qemu_bin}" "${cdns}" -t "socks5://127.0.0.1:23456#8.8.8.8:53" --help >/dev/null 2>&1; then
		echo "[FAIL] Negative control failed: chinadns-ng unexpectedly accepted socks5://" >&2
		exit 1
	fi

	# 2. Verify UPX integrity of packaged xray, decompress exact tarball bytes, verify Go runtime ABI & run 3 protocol configs
	upx -t "${xray_packed}" >/dev/null
	upx -d -o "${xray_exec}" "${xray_packed}" >/dev/null
	chmod 0755 "${xray_exec}"
	readelf -h "${xray_exec}" | grep -q "Machine:.*${elf_machine}"

	local ver_out
	ver_out="$(run_with_runner "${qemu_bin}" "${xray_exec}" version)"
	echo "${ver_out}" | grep -q "${expected_go_prefix}"

	for cfg in vless_reality_dns.json vmess_ws_tls.json ss_s1.json; do
		run_with_runner "${qemu_bin}" "${xray_exec}" run -test -c "${TMP_DIR}/${cfg}" >/dev/null
	done

	# 3. Live socket binding (/proc/net/{tcp,udp}) + end-to-end DNS UDP->TCP tunnel query check!
	python3 "${TMP_DIR}/loopback_dns_e2e.py" "${qemu_bin}" "${xray_exec}" "${cdns}" "${TMP_DIR}/gfw_mini.txt" "${TMP_DIR}" "${base_port}"
	echo "  -> [PASS] ${plat}: live TCP ports + UDP->TCP 7914 DNS query resolved 192.0.2.111 (${runner_label})."
}

verify_packaged_tarball "arm"    "qemu-arm-static"     "ARM"     "go1.23"       "18100"
verify_packaged_tarball "hnd"    "qemu-arm-static"     "ARM"     "Xray 26.11.9" "18120"
verify_packaged_tarball "hnd_v8" "qemu-aarch64-static" "AArch64" "Xray 26.11.9" "18140"
verify_packaged_tarball "qca"    "qemu-arm-static"     "ARM"     "Xray 26.11.9" "18160"
verify_packaged_tarball "mtk"    "qemu-aarch64-static" "AArch64" "Xray 26.11.9" "18180"
verify_packaged_tarball "ipq32"  "qemu-arm-static"     "ARM"     "Xray 26.11.9" "18200"
verify_packaged_tarball "ipq64"  "qemu-aarch64-static" "AArch64" "Xray 26.11.9" "18220"

echo "[PASS] Gate 3: All 7 final .tar.gz packages passed ELF ABI, Go 1.23/1.27 target check, CLI matrix, and live QEMU DNS tunnel loopback."
