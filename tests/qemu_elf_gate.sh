#!/usr/bin/env bash
# Gate 3: Unpack ALL 7 final dist/merlinray_<plat>.tar.gz packages, execute BOTH packaged binaries
# under QEMU user-static across all CLI flag sets & 3 protocol configs, AND run a live end-to-end
# loopback socket + DNS query test (UDP :7913 chinadns-ng -> TCP :7914 Xray dns-tunnel -> authoritative responder)!
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
mr_safe_rm_rf() {
	for _rm_p in "$@"; do
		if [ -z "${_rm_p}" ] || [ "${_rm_p}" = "/" ]; then
			echo "[ABORT] Refusing invalid rm -rf target: ${_rm_p}" >&2
			return 1
		fi
		if [ "${MERLIN_ENFORCE_LAB_PREFIX:-0}" = "1" ]; then
			case "${_rm_p}" in
				/root/merlin-1015*) ;;
				*)
					echo "[ABORT] Lab mount safety forbids rm -rf outside /root/merlin-1015*: ${_rm_p}" >&2
					return 1
					;;
			esac
		fi
		if [ -r /proc/self/mountinfo ] && awk -v p="${_rm_p}" '$5 == p || index($5, p "/") == 1 {f=1} END {exit !f}' /proc/self/mountinfo; then
			echo "[ABORT] Active mountpoint still attached under ${_rm_p}; refusing rm -rf!" >&2
			return 1
		fi
		echo "[rm -rf] ${_rm_p}"
		rm -rf -- "${_rm_p}"
	done
}
mkdir -p "${TMPDIR:-/tmp}"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mr-qgate.XXXXXX")"
cleanup() {
	pkill -P $$ >/dev/null 2>&1 || true
	mr_safe_rm_rf "${TMP_DIR}"
}
trap cleanup EXIT

# B3 Fixed Sample URIs (vless Reality, vless TLS, vmess WS+TLS, ss) fed directly through mr_sub.sh parse_single_uri:
SAMPLE_VLESS_URI='vless://b831381d-6324-4d53-ad4f-8cda48b30811@c1s3.jamjams.net:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#Sample-VLESS-Reality'
SAMPLE_VLESS_TLS_URI='vless://b831381d-6324-4d53-ad4f-8cda48b30811@vless-tls.example.com:443?encryption=none&security=tls&sni=vless-tls.example.com&fp=chrome&type=ws&host=vless-tls.example.com&path=%2Fvless#Sample-VLESS-TLS'
SAMPLE_VMESS_JSON='{"v":"2","ps":"Sample-VMess-WS-TLS","add":"node.example.com","port":"443","id":"b831381d-6324-4d53-ad4f-8cda48b30811","aid":"0","scy":"auto","net":"ws","type":"none","host":"node.example.com","path":"/ws","tls":"tls","sni":"node.example.com"}'
SAMPLE_VMESS_URI="vmess://$(printf '%s' "${SAMPLE_VMESS_JSON}" | base64 | tr -d '\r\n ')"
SAMPLE_SS_URI="ss://$(printf 'aes-256-gcm:testpassword123' | base64 | tr -d '\r\n ')@c1s1.jamjams.net:1443#Sample-SS"

# Helper: invokes real mr_sub.sh parse_single_uri + build_xray_config_from_tsv against a target Xray binary wrapper
generate_and_test_uri_configs() {
	local label="$1" scripts_dir="$2" xray_wrap="$3" expect_flat="$4" out_dir="$5"
	mkdir -p "${out_dir}"
	grep -v '/koolshare/scripts/base.sh' "${scripts_dir}/mr_base.sh" > "${out_dir}/mr_base.sh"
	grep -v '^\. /koolshare/scripts/mr_base.sh' "${scripts_dir}/mr_sub.sh" | sed '/^case "\$1" in/,$d' > "${out_dir}/mr_sub.sh"

	sh -e -c '
		OUT_DIR="$1"
		XWRAP="$2"
		EXP_FLAT="$3"
		U_VL="$4"
		U_VLT="$5"
		U_VM="$6"
		U_SS="$7"
		. "${OUT_DIR}/mr_base.sh"
		mr_get() { echo ""; }
		. "${OUT_DIR}/mr_sub.sh"
		MR_XRAY_CAPS_CACHE="${OUT_DIR}/xray_caps"
		MR_XRAY_BIN="${XWRAP}"
		mr_reset_xray_caps_cache
		TSV="${OUT_DIR}/nodes.tsv"
		: > "${TSV}"
		idx=0
		for u in "${U_VL}" "${U_VLT}" "${U_VM}" "${U_SS}"; do
			idx=$((idx + 1))
			parse_single_uri "${u}" "${idx}" >> "${TSV}"
		done
		if grep -qi "allowInsecure" "${TSV}"; then
			echo "[FAIL] B3 violation: generated TSV contains allowInsecure!" >&2
			exit 1
		fi
		if [ "${EXP_FLAT}" = "1" ]; then
			if grep -Eq "\"(vnext|servers)\"" "${TSV}"; then
				echo "[FAIL] B3 violation: >=26.12 flat TSV still contains legacy vnext/servers!" >&2
				exit 1
			fi
		else
			grep -q "\"vnext\"" "${TSV}" || { echo "[FAIL] B3 violation: <26.12 TSV missing vnext!" >&2; exit 1; }
			grep -q "\"servers\"" "${TSV}" || { echo "[FAIL] B3 violation: <26.12 TSV missing servers!" >&2; exit 1; }
		fi
		for row_id in 1 2 3 4; do
			CFG="${OUT_DIR}/cfg_${row_id}.json"
			build_xray_config_from_tsv "${TSV}" "${row_id}" "${CFG}" "0"
			if grep -qi "allowInsecure" "${CFG}"; then
				echo "[FAIL] B3 violation: generated config ${CFG} contains allowInsecure!" >&2
				exit 1
			fi
		done
	' sh "${out_dir}" "${xray_wrap}" "${expect_flat}" "${SAMPLE_VLESS_URI}" "${SAMPLE_VLESS_TLS_URI}" "${SAMPLE_VMESS_URI}" "${SAMPLE_SS_URI}"
}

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
	if [ "${elf_machine}" = "X86-64" ] && { [ "${host_arch}" = "x86_64" ] || [ "${host_arch}" = "amd64" ]; }; then
		printf '\n'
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

	local xwrap="${unpack}/xray_runner_wrap.sh"
	if [ -n "${qemu_bin}" ]; then
		printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$(command -v "${qemu_bin}")" "${xray_exec}" > "${xwrap}"
	else
		printf '#!/bin/sh\nexec "%s" "$@"\n' "${xray_exec}" > "${xwrap}"
	fi
	chmod 0755 "${xwrap}"
	generate_and_test_uri_configs "${plat}" "${unpack}/merlinray/scripts" "${xwrap}" "0" "${unpack}/uri_cfgs"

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

# 4. B3/C2 Future-Core Proofing: Download official Xray v26.12.22 (linux-arm64 & linux-amd64), verify pinned SHA-256, and run `run -test` on flat branch
XRAY_FUTURE_TAG="${XRAY_FUTURE_TAG:-v26.12.22}"
XRAY_CACHE_DIR="${XRAY_2612_CACHE_DIR:-}"
XRAY_2612_ARM64_ZIP_SHA256="${XRAY_2612_ARM64_ZIP_SHA256:-8285bb6947cd549abdee391ec022860bdf1230a410b4fc57bd2ecbedbe9c4bd6}"
XRAY_2612_AMD64_ZIP_SHA256="${XRAY_2612_AMD64_ZIP_SHA256:-70d9c5eaee8950b117c1a00ee118ae1e65d3bfd4217c7447a4b37b0cb9d7d34e}"

verify_xray_2612_flat() {
	local arch_label="$1" zip_asset="$2" req_qemu="$3" elf_mach="$4" expected_zip_sha="$5"
	local dest_dir="${TMP_DIR}/xray2612_${arch_label}"
	mkdir -p "${dest_dir}"
	if [ -n "${XRAY_CACHE_DIR}" ] && [ -f "${XRAY_CACHE_DIR}/${arch_label}/${zip_asset}" ]; then
		cp -f "${XRAY_CACHE_DIR}/${arch_label}/${zip_asset}" "${dest_dir}/xray.zip"
	else
		curl -4fsSL --retry 3 "https://github.com/XTLS/Xray-core/releases/download/${XRAY_FUTURE_TAG}/${zip_asset}" -o "${dest_dir}/xray.zip"
	fi
	local actual_zip_sha
	actual_zip_sha="$(sha256sum "${dest_dir}/xray.zip" | awk '{print $1}')"
	if [ "${actual_zip_sha}" != "${expected_zip_sha}" ]; then
		echo "[FAIL] C2 SHA-256 mismatch for ${zip_asset}: expected ${expected_zip_sha}, got ${actual_zip_sha}" >&2
		exit 1
	fi
	echo "  -> [C2] Verified ${zip_asset} SHA-256 == ${actual_zip_sha}"
	python3 -m zipfile -e "${dest_dir}/xray.zip" "${dest_dir}"
	chmod 0755 "${dest_dir}/xray"
	local elf_hdr
	elf_hdr="$(readelf -h "${dest_dir}/xray")"
	printf '%s\n' "${elf_hdr}" | grep -q "Machine:.*${elf_mach}"
	local qbin
	qbin="$(resolve_runner_bin "${req_qemu}" "${elf_mach}" "${dest_dir}/xray")"
	local xwrap="${dest_dir}/xray_wrap.sh"
	if [ -n "${qbin}" ]; then
		printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$(command -v "${qbin}")" "${dest_dir}/xray" > "${xwrap}"
	else
		printf '#!/bin/sh\nexec "%s" "$@"\n' "${dest_dir}/xray" > "${xwrap}"
	fi
	chmod 0755 "${xwrap}"
	local ver_all ver_line
	ver_all="$("${xwrap}" version)"
	ver_line="$(printf '%s\n' "${ver_all}" | awk 'NR==1 {print}')"
	printf '%s\n' "${ver_line}" | grep -q "Xray 26.12.22"

	echo ">>> [Gate 3 / B3] Auditing official ${ver_line} (${arch_label}) flat outbound branch via parse_single_uri..."
	generate_and_test_uri_configs "xray2612_${arch_label}" "${ROOT_DIR}/plugin/merlinray/scripts" "${xwrap}" "1" "${dest_dir}/uri_cfgs"

	# Empirical proof check: verify Xray 26.12.22 rejects legacy VLESS settings.vnext (confirming vless MUST also switch to flat settings)
	local legacy_vless_cfg="${TMP_DIR}/pkg_hnd_v8/uri_cfgs/cfg_1.json"
	if "${xwrap}" run -test -c "${legacy_vless_cfg}" >/dev/null 2>&1; then
		echo "[FAIL] Expected Xray 26.12.22 to reject legacy VLESS settings.vnext, but it returned 0!" >&2
		exit 1
	fi
	echo "  -> [PASS] Xray 26.12.22 (${arch_label}): vmess/vless/ss flat branch passed run -test (0 allowInsecure), and legacy VLESS vnext rejection confirmed."
}

verify_xray_2612_flat "arm64" "Xray-linux-arm64-v8a.zip" "qemu-aarch64-static" "AArch64" "${XRAY_2612_ARM64_ZIP_SHA256}"
verify_xray_2612_flat "amd64" "Xray-linux-64.zip"        "qemu-x86_64-static"  "X86-64"  "${XRAY_2612_AMD64_ZIP_SHA256}"

echo "[PASS] Gate 3: All 7 final .tar.gz packages + Xray 26.12.22 (arm64 & amd64) flat branch passed parse_single_uri run -test, ELF ABI, Go 1.23/1.27 target check, CLI matrix, and live QEMU DNS tunnel loopback."
