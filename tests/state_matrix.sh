#!/usr/bin/env bash
# S5 Invariant State Matrix Verifier (Full 7,776-case Cartesian Product & Fast Equivalence-Class Runner)
# Dimensions (3 x 4 x 3 x 3 x 4 x 2 x 9 = 7,776 cases):
#   disk        in {A, B, empty}                (3)
#   dbus        in {A, B, empty, partial}       (4)
#   loaded_hash in {A, B, empty}                (3)
#   live        in {A, B, empty}                (3)
#   tsv         in {AB, A, empty, twin_alias}   (4)
#   proc        in {alive_B, dead}              (2)
#   entry       in {cron, sync-manual, watchdog, nat, apply, reload, hydrate_meta, select-A, select-B} (9)
#
# Asserts on EVERY case inside isolated unshare --mount --net tmpfs-chroot workers with BusyBox-only router PATH (S6):
#   I1 Process Conservation: cron, sync-manual, watchdog, nat, hydrate_meta, and same-mode apply never change Xray PID/start_ticks or drop held TCP streams.
#   I2 Exit Peer Conservation: non-select entrypoints never switch exit peer from PEER_B to PEER_A (nor cold-start an unconfirmed/conflicting peer); explicit select switches iff verified.
#   I3 Truthful Status & UI: status.running == true iff disk, loaded_cfg_hash, atomic DBus state, and process-bound .live all agree; otherwise running == false and 0 rows highlighted.
#   I4 Data-Plane Conservation: nat ensures exactly 1 PREROUTING -> MERLINRAY jump, >=1 REDIRECT rule, and LAN subnet in mr_whitelist whenever proxy daemons are alive (and 0 jumps when unrecoverable dead).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="full"
OUT_DIR=""
JOBS="${JOBS:-0}"

while [ "$#" -gt 0 ]; do
	case "$1" in
		--full) MODE="full"; shift ;;
		--quick) MODE="quick"; shift ;;
		--out-dir) OUT_DIR="$2"; shift 2 ;;
		--jobs) JOBS="$2"; shift 2 ;;
		*) echo "Unknown argument: $1" >&2; exit 2 ;;
	esac
done

if [ "${JOBS}" = "0" ]; then
	NCPU="$(nproc 2>/dev/null || echo 4)"
	if [ "${MODE}" = "full" ]; then
		JOBS=$((NCPU * 3))
		[ "${JOBS}" -lt 8 ] && JOBS=8
		[ "${JOBS}" -gt 16 ] && JOBS=16
	else
		JOBS=8
	fi
fi

XRAY_RAW="${ROOT_DIR}/.build-work/bins/xray_arm64_raw"
CDNS_RAW="${ROOT_DIR}/.build-work/bins/cdns_arm64"
if [ ! -x "${XRAY_RAW}" ] || [ ! -x "${CDNS_RAW}" ]; then
	echo "[FAIL] Missing ${XRAY_RAW} or ${CDNS_RAW}; run scripts/build_packages.sh first." >&2
	exit 1
fi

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

run_root() {
	if [ "$(id -u)" = "0" ]; then
		"$@"
	else
		sudo -E "$@"
	fi
}

mr_root_safe_rm_rf() {
	if [ "$(id -u)" = "0" ]; then
		mr_safe_rm_rf "$@"
	else
		sudo MERLIN_ENFORCE_LAB_PREFIX="${MERLIN_ENFORCE_LAB_PREFIX:-0}" bash -c "$(declare -f mr_safe_rm_rf); mr_safe_rm_rf "\$@"" _ "$@"
	fi
}
mkdir -p "${TMPDIR:-/tmp}"
WORK_BASE="$(mktemp -d "${TMPDIR:-/tmp}/mr-state-matrix.XXXXXX")"
CLEAN_OUT=0
if [ -z "${OUT_DIR}" ]; then
	OUT_DIR="${WORK_BASE}/results"
	CLEAN_OUT=1
fi
mkdir -p "${OUT_DIR}"
trap 'mr_root_safe_rm_rf "${WORK_BASE}"' EXIT

CASES_TSV="${WORK_BASE}/all_cases.tsv"
python3 - "${MODE}" "${CASES_TSV}" <<'PYGEN'
import itertools, sys

mode = sys.argv[1]
out_path = sys.argv[2]

disks = ["A", "B", "empty"]
dbuses = ["A", "B", "empty", "partial"]
loaded_hashes = ["A", "B", "empty"]
lives = ["A", "B", "empty"]
tsvs = ["AB", "A", "empty", "twin_alias"]
procs = ["alive_B", "dead"]
# Order non-disruptive entrypoints first so live Node-B stays warm across all conservation cases before reload/select-A
entries = ["cron", "sync-manual", "watchdog", "nat", "apply", "hydrate_meta", "select-B", "reload", "select-A"]

all_rows = list(itertools.product(procs, entries, lives, tsvs, disks, dbuses, loaded_hashes))
assert len(all_rows) == 7776, f"Expected 7776 cases, got {len(all_rows)}"

if mode == "quick":
    selected = []
    seen = set()
    # Representative pairwise + critical boundary slice (ordered by proc, entry first to minimize redundant cold boots)
    key_states = [
        ("alive_B", "B", "AB", "B", "B", "B"),
        ("alive_B", "B", "AB", "A", "A", "A"),
        ("alive_B", "B", "empty", "A", "empty", "empty"),
        ("alive_B", "B", "twin_alias", "A", "partial", "empty"),
        ("alive_B", "B", "A", "B", "B", "B"),
        ("alive_B", "empty", "AB", "A", "A", "A"),
        ("alive_B", "empty", "empty", "B", "B", "B"),
        ("alive_B", "A", "AB", "A", "A", "A"),
        ("alive_B", "B", "AB", "B", "partial", "B"),
        ("dead", "empty", "AB", "B", "B", "empty"),
        ("dead", "empty", "AB", "A", "B", "empty"),
        ("dead", "empty", "AB", "A", "empty", "empty"),
        ("dead", "empty", "AB", "A", "partial", "empty"),
        ("dead", "empty", "empty", "A", "empty", "empty"),
        ("dead", "empty", "empty", "A", "partial", "B"),
        ("dead", "B", "empty", "empty", "empty", "empty"),
        ("dead", "B", "twin_alias", "B", "B", "B"),
    ]
    for ent in entries:
        for st in key_states:
            proc, live, tsv, disk, dbus, lh = st
            tup = (proc, ent, live, tsv, disk, dbus, lh)
            if tup not in seen:
                seen.add(tup)
                selected.append(tup)
    selected.sort(key=lambda t: (0 if t[0] == "alive_B" else 1, entries.index(t[1])))
    rows = selected
else:
    rows = all_rows

with open(out_path, "w", encoding="utf-8", newline="\n") as f:
    for idx, (proc, ent, live, tsv, disk, dbus, lh) in enumerate(rows, 1):
        f.write(f"{idx}\t{proc}\t{ent}\t{live}\t{tsv}\t{disk}\t{dbus}\t{lh}\n")

print(f">>> Generated {len(rows)} state-matrix cases (mode={mode}).")
PYGEN

TOTAL_CASES="$(wc -l < "${CASES_TSV}" | tr -d ' \t\r\n')"
[ "${JOBS}" -gt "${TOTAL_CASES}" ] && JOBS="${TOTAL_CASES}"

# Split cases evenly across JOBS worker shards (interleaved so alive_B & dead load is balanced across workers)
awk -F '\t' -v jobs="${JOBS}" -v dir="${WORK_BASE}" '
{
	w = (($1 - 1) % jobs)
	out = sprintf("%s/shard_%d.tsv", dir, w)
	print $0 >> out
}' "${CASES_TSV}"

cat > "${WORK_BASE}/worker_driver.py" <<'PYDRIVER'
#!/usr/bin/env python3
"""Per-worker namespace driver (runs via /host_usr_bin/python3 OUTSIDE router PATH).
Router scripts execute strictly under BusyBox ash with poisoned python/python3 in PATH!
"""
import base64
import hashlib
import json
import os
import pathlib
import shutil
import signal
import socket
import struct
import subprocess
import sys
import threading
import time

REPO_DIR = pathlib.Path("/repo")
SHARD_FILE = pathlib.Path(sys.argv[1])
RESULT_FILE = pathlib.Path(sys.argv[2])
VIOL_FILE = pathlib.Path(sys.argv[3])
WORKER_ID = int(sys.argv[4])

ROUTER_ENV = {
    "PATH": "/sandbox/mocks:/sandbox/bb_bin",
    "HOME": "/root",
    "MR_START_SETTLE_SEC": "0.08",
    "MR_ENFORCE_PORT_CHECK": "1",
    "MR_LAN_IFACE": "br0",
}

STOP_SERVERS = False


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def sha256_str(s: str) -> str:
    return hashlib.sha256(s.encode("utf-8")).hexdigest()


def sha256_file(p: pathlib.Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def start_peer_and_dns_servers():
    # Single authoritative echo server on 93.184.216.34:9000 identifying exit tunnel by real kernel source IP:
    #   93.184.216.11 (out_a sendThrough) -> PEER_A
    #   93.184.216.12 (out_b sendThrough) -> PEER_B
    #   anything else                     -> DIRECT_LEAK
    def peer_echo_loop():
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind(("93.184.216.34", 9000))
        srv.listen(128)
        srv.settimeout(0.3)

        def handle_conn(conn: socket.socket, src_ip: str):
            tag = "PEER_A" if src_ip == "93.184.216.11" else ("PEER_B" if src_ip == "93.184.216.12" else f"LEAK_{src_ip}")
            with conn:
                conn.settimeout(30.0)
                buf = b""
                while not STOP_SERVERS:
                    try:
                        chunk = conn.recv(1024)
                    except OSError:
                        break
                    if not chunk:
                        break
                    buf += chunk
                    while b"\n" in buf:
                        line, buf = buf.split(b"\n", 1)
                        try:
                            conn.sendall(f"{tag}:{line.decode('utf-8', 'ignore')}\n".encode("utf-8"))
                        except OSError:
                            return

        while not STOP_SERVERS:
            try:
                c, addr = srv.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            threading.Thread(target=handle_conn, args=(c, addr[0]), daemon=True).start()
        srv.close()

    # Local UDP+TCP DNS responder on 0.0.0.0:53 and 127.0.0.1:26053
    def dns_reply_pkt(req: bytes) -> bytes:
        idx = 12
        while idx < len(req) and req[idx] != 0:
            idx += 1 + req[idx]
        qend = idx + 5
        return (
            req[:2]
            + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0)
            + req[12:qend]
            + b"\xc0\x0c"
            + struct.pack("!HHIH", 1, 1, 60, 4)
            + socket.inet_aton("93.184.216.34")
        )

    def udp_dns_loop(bind_ip: str, port: int):
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        s.bind((bind_ip, port))
        s.settimeout(0.3)
        while not STOP_SERVERS:
            try:
                data, addr = s.recvfrom(2048)
            except socket.timeout:
                continue
            except OSError:
                break
            if len(data) >= 17:
                try:
                    s.sendto(dns_reply_pkt(data), addr)
                except OSError:
                    pass
        s.close()

    threading.Thread(target=peer_echo_loop, daemon=True).start()
    threading.Thread(target=udp_dns_loop, args=("0.0.0.0", 53), daemon=True).start()
    threading.Thread(target=udp_dns_loop, args=("127.0.0.1", 26053), daemon=True).start()


def start_upstream_xray_server() -> subprocess.Popen:
    # Real Xray server with two Shadowsocks-AEAD inbounds distinguished by kernel sendThrough IP:
    #   25101 (Node-A) -> sendThrough 127.0.0.11 -> 198.18.0.99:9000 (PEER_A)
    #   25102 (Node-B) -> sendThrough 127.0.0.12 -> 198.18.0.99:9000 (PEER_B)
    srv_cfg = {
        "log": {"loglevel": "none"},
        "inbounds": [
            {
                "tag": "in_a",
                "listen": "127.0.0.1",
                "port": 25101,
                "protocol": "shadowsocks",
                "settings": {"method": "aes-256-gcm", "password": "pass_node_a_matrix_key", "network": "tcp,udp"},
            },
            {
                "tag": "in_b",
                "listen": "127.0.0.1",
                "port": 25102,
                "protocol": "shadowsocks",
                "settings": {"method": "aes-256-gcm", "password": "pass_node_b_matrix_key", "network": "tcp,udp"},
            },
        ],
        "outbounds": [
            {"tag": "out_a", "sendThrough": "93.184.216.11", "protocol": "freedom", "settings": {}},
            {"tag": "out_b", "sendThrough": "93.184.216.12", "protocol": "freedom", "settings": {}},
        ],
        "routing": {
            "domainStrategy": "AsIs",
            "rules": [
                {"type": "field", "inboundTag": ["in_a"], "outboundTag": "out_a"},
                {"type": "field", "inboundTag": ["in_b"], "outboundTag": "out_b"},
            ],
        },
    }
    cfg_path = pathlib.Path("/sandbox/state/upstream_xray_srv.json")
    cfg_path.write_text(json.dumps(srv_cfg), encoding="utf-8")
    p = subprocess.Popen(
        ["/sandbox/bins/xray", "run", "-c", str(cfg_path)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    deadline = time.time() + 5.0
    while time.time() < deadline:
        ok = True
        for port in (25101, 25102):
            try:
                with socket.create_connection(("127.0.0.1", port), timeout=0.2):
                    pass
            except OSError:
                ok = False
                break
        if ok:
            return p
        time.sleep(0.05)
    raise RuntimeError("Upstream Xray server failed to bind 25101/25102")


def open_socks5_stream(socks_port: int = 23456) -> socket.socket:
    s = socket.create_connection(("127.0.0.1", socks_port), timeout=2.5)
    s.settimeout(2.5)
    s.sendall(b"\x05\x01\x00")
    r1 = s.recv(2)
    if r1 != b"\x05\x00":
        s.close()
        raise OSError(f"SOCKS5 greeting failed: {r1!r}")
    req = b"\x05\x01\x00\x01" + socket.inet_aton("93.184.216.34") + struct.pack("!H", 9000)
    s.sendall(req)
    r2 = s.recv(10)
    if len(r2) < 10 or r2[:2] != b"\x05\x00":
        s.close()
        raise OSError(f"SOCKS5 connect failed: {r2!r}")
    return s


def echo_on_stream(s: socket.socket, token: str) -> str:
    s.sendall(f"{token}\n".encode("utf-8"))
    buf = b""
    while b"\n" not in buf:
        chunk = s.recv(256)
        if not chunk:
            raise OSError("EOF on held TCP stream")
        buf += chunk
    line = buf.split(b"\n", 1)[0].decode("utf-8", "replace")
    return line


def probe_fresh_peer() -> str:
    try:
        with open_socks5_stream(23456) as s:
            resp = echo_on_stream(s, "PROBE")
            return resp.split(":", 1)[0]
    except OSError:
        return "NONE"


def proc_start_ticks(pid: int) -> str:
    try:
        raw = pathlib.Path(f"/proc/{pid}/stat").read_text(encoding="utf-8")
        after = raw.rsplit(")", 1)[1].split()
        return after[19]
    except Exception:
        return ""


def read_pidfile_owned(pidfile: pathlib.Path, needle: str) -> int:
    try:
        if not pidfile.is_file():
            return 0
        pid = int(pidfile.read_text(encoding="utf-8").strip().splitlines()[0])
        os.kill(pid, 0)
        st = pathlib.Path(f"/proc/{pid}/stat").read_text(encoding="utf-8").rsplit(")", 1)[1].split()[0]
        if st == "Z":
            return 0
        cmd = pathlib.Path(f"/proc/{pid}/cmdline").read_bytes().replace(b"\x00", b" ").decode("utf-8", "ignore")
        if needle not in cmd and "/merlinray/bin/" not in cmd:
            return 0
        return pid
    except Exception:
        return 0


def run_router_cmd(args, timeout: float = 45.0) -> subprocess.CompletedProcess:
    return subprocess.run(
        args,
        env=ROUTER_ENV,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        timeout=timeout,
    )


def dbus_read_all() -> dict:
    p = pathlib.Path("/sandbox/state/dbus.kv")
    if not p.is_file():
        return {}
    out = {}
    for line in p.read_text(encoding="utf-8").splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            out[k] = v
    return out


def dbus_write_all(kv: dict):
    p = pathlib.Path("/sandbox/state/dbus.kv")
    tmp = pathlib.Path("/sandbox/state/dbus.kv.tmp")
    lines = [f"{k}={v}\n" for k, v in kv.items() if v is not None and v != ""]
    tmp.write_text("".join(lines), encoding="utf-8")
    tmp.replace(p)


def main():
    global STOP_SERVERS
    start_peer_and_dns_servers()
    upstream_srv = start_upstream_xray_server()

    try:
        # Install plugin files cleanly into /koolshare inside worker chroot
        mr_dir = pathlib.Path("/koolshare/merlinray")
        (mr_dir / "bin").mkdir(parents=True, exist_ok=True)
        (mr_dir / "rules").mkdir(parents=True, exist_ok=True)
        pathlib.Path("/koolshare/scripts").mkdir(parents=True, exist_ok=True)
        pathlib.Path("/koolshare/webs").mkdir(parents=True, exist_ok=True)
        pathlib.Path("/koolshare/res").mkdir(parents=True, exist_ok=True)
        pathlib.Path("/tmp/upload").mkdir(parents=True, exist_ok=True)

        shutil.copy2("/sandbox/bins/xray", mr_dir / "bin/xray")
        shutil.copy2("/sandbox/bins/chinadns-ng", mr_dir / "bin/chinadns-ng")
        os.chmod(mr_dir / "bin/xray", 0o755)
        os.chmod(mr_dir / "bin/chinadns-ng", 0o755)
        shutil.copy2(REPO_DIR / "plugin/merlinray/version", mr_dir / "version")
        (mr_dir / ".arch").write_text("hnd_v8\n", encoding="utf-8")
        # Compact deterministic ruleset for fast 7,776-case kernel ipset operations while exercising real CIDR/gfw sets
        (mr_dir / "rules/chnroute.txt").write_text("223.5.5.0/24\n119.29.29.0/24\n", encoding="utf-8")
        (mr_dir / "rules/gfwlist.txt").write_text("google.com\ngithub.io\n0rz.tw\n", encoding="utf-8")
        shutil.copy2(REPO_DIR / "plugin/merlinray/res/release-pubkey.pem", mr_dir / "release-pubkey.pem")

        for sname in ("mr_base.sh", "mr_sub.sh", "mr_config.sh", "mr_status.sh", "mr_update.sh"):
            dst = pathlib.Path("/koolshare/scripts") / sname
            shutil.copy2(REPO_DIR / "plugin/merlinray/scripts" / sname, dst)
            os.chmod(dst, 0o755)

        # Build canonical artifacts for Node-A and Node-B using actual mr_sub.sh parser & builder!
        uri_a = "ss://" + base64.b64encode(b"aes-256-gcm:pass_node_a_matrix_key").decode() + "@127.0.0.1:25101#Node-A"
        uri_b = "ss://" + base64.b64encode(b"aes-256-gcm:pass_node_b_matrix_key").decode() + "@127.0.0.1:25102#Node-B"
        uri_b_twin = "ss://" + base64.b64encode(b"aes-256-gcm:pass_node_b_matrix_key").decode() + "@127.0.0.1:25102#Node-B-Twin"

        sub_ab_file = pathlib.Path("/sandbox/state/sub_ab.b64")
        sub_ab_file.write_text(base64.b64encode(f"{uri_a}\n{uri_b}\n".encode("utf-8")).decode("ascii"), encoding="utf-8")

        dbus_write_all({
            "mr_version": "1.0.15",
            "mr_arch": "hnd_v8",
            "mr_mode": "chn",
            "mr_auto_sync": "1",
            "mr_enable": "0",
            "mr_sub_url": f"file://{sub_ab_file}",
        })

        # Sync AB once to capture exact canonical TSV rows, xray.json files, fingerprints, and DBus snapshots
        r = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "sync"])
        if r.returncode != 0:
            raise RuntimeError(f"Initial canonical AB sync failed: {r.stdout}\n{r.stderr}")

        tsv_ab_lines = (mr_dir / "nodes.tsv").read_text(encoding="utf-8").splitlines()
        assert len(tsv_ab_lines) == 2
        row_a_fields = tsv_ab_lines[0].split("\t")  # 1, ss, Node-A, ...
        row_b_fields = tsv_ab_lines[1].split("\t")  # 2, ss, Node-B, ...

        # Capture Node-A canonical xray.json and DBus active state
        r = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "select", "1"])
        assert r.returncode == 0
        cfg_a_bytes = (mr_dir / "xray.json").read_bytes()
        cfg_a_sha = sha256_bytes(cfg_a_bytes)
        db_after_a = dbus_read_all()
        fp_a = db_after_a["mr_active_fp"]
        rot_a = db_after_a.get("mr_active_rot_fp", "")
        name_a_sha = sha256_str("Node-A")

        # Capture Node-B canonical xray.json and DBus active state
        r = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "select", "2"])
        assert r.returncode == 0
        cfg_b_bytes = (mr_dir / "xray.json").read_bytes()
        cfg_b_sha = sha256_bytes(cfg_b_bytes)
        db_after_b = dbus_read_all()
        fp_b = db_after_b["mr_active_fp"]
        rot_b = db_after_b.get("mr_active_rot_fp", "")
        name_b_sha = sha256_str("Node-B")

        # Capture twin_alias TSV: Row 1 = Node-B-Twin (fp_B), Row 2 = Node-B (fp_B)
        sub_twin_file = pathlib.Path("/sandbox/state/sub_twin.b64")
        sub_twin_file.write_text(base64.b64encode(f"{uri_b_twin}\n{uri_b}\n".encode("utf-8")).decode("ascii"), encoding="utf-8")
        dbus_write_all({**db_after_b, "mr_sub_url": f"file://{sub_twin_file}"})
        r = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "sync"])
        assert r.returncode == 0
        tsv_twin_text = (mr_dir / "nodes.tsv").read_text(encoding="utf-8")
        db_twin = dbus_read_all()

        # Precompute canonical TSV texts & table metadata for {AB, A, empty, twin_alias}
        tsv_texts = {
            "AB": "\n".join(tsv_ab_lines) + "\n",
            "A": tsv_ab_lines[0] + "\n",
            "empty": "",
            "twin_alias": tsv_twin_text,
        }
        tbl_meta = {}
        for tkey, ttxt in tsv_texts.items():
            if ttxt:
                (mr_dir / "nodes.tsv").write_text(ttxt, encoding="utf-8")
            else:
                (mr_dir / "nodes.tsv").unlink(missing_ok=True)
            pathlib.Path("/tmp/.merlinray_table_ver").unlink(missing_ok=True)
            dbus_write_all({"mr_version": "1.0.15", "mr_mode": "chn", "mr_enable": "0"})
            run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "hydrate_meta"])
            d_now = dbus_read_all()
            rows_parsed = json.loads(d_now.get("mr_node_list", "[]") or "[]")
            tbl_meta[tkey] = {
                "list": d_now.get("mr_node_list", "[]"),
                "count": d_now.get("mr_node_count", "0"),
                "ver": d_now.get("mr_node_list_ver", "v1:empty"),
                "rows": rows_parsed,
            }

        pid_dir = pathlib.Path("/var/run") if os.access("/var/run", os.W_OK) else pathlib.Path("/tmp")
        xray_pidfile = pid_dir / "merlinray_xray.pid"
        cdns_pidfile = pid_dir / "merlinray_cdns.pid"
        live_file = pid_dir / "merlinray_xray.live"
        gen_hw_file = pathlib.Path("/tmp/merlinray_active_gen.hw")
        backoff_file = pathlib.Path("/tmp/merlinray_reload_backoff")
        reselect_file = mr_dir / "reselect_required"

        def ensure_live_b_running():
            xpid = read_pidfile_owned(xray_pidfile, "/merlinray/bin/xray")
            cpid = read_pidfile_owned(cdns_pidfile, "/merlinray/bin/chinadns-ng")
            if xpid and cpid and probe_fresh_peer() == "PEER_B":
                return xpid, cpid
            # Tear down any non-B daemon (e.g. from a prior select-A case) and its .live receipt before cold-booting Node-B
            ensure_daemons_dead()
            live_file.unlink(missing_ok=True)
            # Cleanly start Node-B via mr_config.sh start
            (mr_dir / "nodes.tsv").write_text(tsv_texts["AB"], encoding="utf-8")
            (mr_dir / "xray.json").write_bytes(cfg_b_bytes)
            reselect_file.unlink(missing_ok=True)
            backoff_file.unlink(missing_ok=True)
            gen_hw_file.write_text("2\n", encoding="utf-8")
            as_b_boot = json.dumps({
                "gen": 2,
                "fp": fp_b,
                "name": "Node-B",
                "host": "127.0.0.1",
                "proto": "ss",
                "rot_fp": rot_b,
                "other_fps": fp_a,
                "row": 2,
            }, separators=(",", ":"))
            dbus_write_all({
                "mr_version": "1.0.15",
                "mr_arch": "hnd_v8",
                "mr_mode": "chn",
                "mr_auto_sync": "1",
                "mr_enable": "1",
                "mr_sub_url": f"file://{sub_ab_file}",
                "mr_node_list": tbl_meta["AB"]["list"],
                "mr_node_count": tbl_meta["AB"]["count"],
                "mr_node_list_ver": tbl_meta["AB"]["ver"],
                "mr_active_state": as_b_boot,
                "mr_active_node": "2",
                "mr_active_name": "Node-B",
                "mr_active_host": "127.0.0.1",
                "mr_active_fp": fp_b,
                "mr_active_rot_fp": rot_b,
                "mr_prior_other_fps": fp_a,
            })
            rs = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_config.sh", "start"])
            if rs.returncode != 0:
                raise RuntimeError(f"Failed to boot canonical Node-B: {rs.stdout}\n{rs.stderr}")
            xpid = read_pidfile_owned(xray_pidfile, "/merlinray/bin/xray")
            cpid = read_pidfile_owned(cdns_pidfile, "/merlinray/bin/chinadns-ng")
            got_peer = "NONE"
            for _ in range(10):
                got_peer = probe_fresh_peer()
                if got_peer == "PEER_B":
                    break
                time.sleep(0.05)
            if not xpid or not cpid or got_peer != "PEER_B":
                raise RuntimeError(f"Canonical Node-B boot did not reach PEER_B (xpid={xpid}, cpid={cpid}, peer={got_peer})")
            return xpid, cpid

        nat_dirty = True

        def ensure_daemons_dead(force_flush: bool = False):
            nonlocal nat_dirty
            killed_any = False
            for pf, ndl in ((cdns_pidfile, "/merlinray/bin/chinadns-ng"), (xray_pidfile, "/merlinray/bin/xray")):
                p = read_pidfile_owned(pf, ndl)
                if p:
                    killed_any = True
                    try:
                        os.kill(p, signal.SIGKILL)
                    except OSError:
                        pass
                pf.unlink(missing_ok=True)
            if killed_any:
                deadline = time.time() + 2.0
                while time.time() < deadline:
                    busy = False
                    for port in (3333, 23456, 7914):
                        try:
                            with socket.create_connection(("127.0.0.1", port), timeout=0.05):
                                busy = True
                                break
                        except OSError:
                            pass
                    if not busy:
                        break
                    time.sleep(0.02)
            if killed_any or nat_dirty or force_flush:
                subprocess.run(["/sbin/iptables", "-t", "nat", "-F", "PREROUTING"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "nat", "-F", "MERLINRAY"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "nat", "-X", "MERLINRAY"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "nat", "-F", "MR_LAN_DNS"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "nat", "-X", "MR_LAN_DNS"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "filter", "-F", "FORWARD"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "filter", "-F", "MERLINRAY_FWD"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["/sbin/iptables", "-t", "filter", "-X", "MERLINRAY_FWD"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                nat_dirty = False

        def build_dbus_seed(dbus_dim: str, lh_dim: str, tsv_dim: str) -> dict:
            tm = tbl_meta[tsv_dim]
            kv = {
                "mr_version": "1.0.15",
                "mr_arch": "hnd_v8",
                "mr_mode": "chn",
                "mr_auto_sync": "1",
                "mr_enable": "1",
                "mr_sub_url": f"file://{sub_ab_file}",
                "mr_node_list": tm["list"],
                "mr_node_count": tm["count"],
                "mr_node_list_ver": tm["ver"],
            }
            if lh_dim == "A":
                kv["mr_loaded_cfg_hash"] = cfg_a_sha
            elif lh_dim == "B":
                kv["mr_loaded_cfg_hash"] = cfg_b_sha

            if dbus_dim == "A":
                other = fp_b if tsv_dim == "AB" else "NONE"
                kv["mr_active_state"] = json.dumps({
                    "gen": 2, "fp": fp_a, "name": "Node-A", "host": "127.0.0.1",
                    "proto": "ss", "rot_fp": rot_a, "other_fps": other, "row": 1,
                }, separators=(",", ":"))
                kv["mr_active_node"] = "1"
                kv["mr_active_name"] = "Node-A"
                kv["mr_active_host"] = "127.0.0.1"
                kv["mr_active_fp"] = fp_a
                kv["mr_active_rot_fp"] = rot_a
                kv["mr_prior_other_fps"] = other
            elif dbus_dim == "B":
                row_b = 2  # row 2 in both AB and twin_alias!
                other = fp_a if tsv_dim == "AB" else "NONE"
                kv["mr_active_state"] = json.dumps({
                    "gen": 2, "fp": fp_b, "name": "Node-B", "host": "127.0.0.1",
                    "proto": "ss", "rot_fp": rot_b, "other_fps": other, "row": row_b,
                }, separators=(",", ":"))
                kv["mr_active_node"] = str(row_b)
                kv["mr_active_name"] = "Node-B"
                kv["mr_active_host"] = "127.0.0.1"
                kv["mr_active_fp"] = fp_b
                kv["mr_active_rot_fp"] = rot_b
                kv["mr_prior_other_fps"] = other
            elif dbus_dim == "partial":
                # Split/torn DBus write: atomic state claims Node-A (row 1) while legacy mirror keys claim Node-B (row 2)
                kv["mr_active_state"] = json.dumps({
                    "gen": 2, "fp": fp_a, "name": "Node-A", "host": "127.0.0.1",
                    "proto": "ss", "rot_fp": rot_a, "other_fps": fp_b, "row": 1,
                }, separators=(",", ":"))
                kv["mr_active_node"] = "2"
                kv["mr_active_name"] = "Node-B"
                kv["mr_active_host"] = "127.0.0.1"
                kv["mr_active_fp"] = fp_b
            return kv

        def compute_ground_truth_i3(post_db: dict) -> tuple[bool, str, str]:
            xpid = read_pidfile_owned(xray_pidfile, "/merlinray/bin/xray")
            cpid = read_pidfile_owned(cdns_pidfile, "/merlinray/bin/chinadns-ng")
            if not xpid or not cpid:
                return False, "", ""
            if reselect_file.is_file() or post_db.get("mr_reselect_required") == "1":
                return False, "", ""
            cfg_p = mr_dir / "xray.json"
            if not cfg_p.is_file() or cfg_p.stat().st_size == 0:
                return False, "", ""
            disk_txt = cfg_p.read_text(encoding="utf-8", errors="ignore")
            if '"dns-tunnel"' not in disk_txt or '"port": 7914' not in disk_txt:
                return False, "", ""
            disk_sha = sha256_file(cfg_p)
            if post_db.get("mr_loaded_cfg_hash", "") != disk_sha:
                return False, "", ""
            if not live_file.is_file() or live_file.is_symlink():
                return False, "", ""
            lparts = live_file.read_text(encoding="utf-8").strip().split()
            if len(lparts) != 7:
                return False, "", ""
            ls_pid, ls_ticks, ls_cfg, ls_fp, ls_label, ls_mode, ls_gen_s = lparts
            if ls_pid != str(xpid) or ls_ticks != proc_start_ticks(xpid) or ls_cfg != disk_sha:
                return False, "", ""
            if ls_mode not in ("gfw", "chn", "global") or not ls_gen_s.isdigit() or int(ls_gen_s) < 1:
                return False, "", ""
            ls_gen = int(ls_gen_s)
            as_raw = post_db.get("mr_active_state", "")
            if not as_raw:
                return False, "", ""
            try:
                as_obj = json.loads(as_raw)
            except Exception:
                return False, "", ""
            as_gen = int(as_obj.get("gen", 0) or 0)
            hw_gen = 0
            if gen_hw_file.is_file():
                hw_s = gen_hw_file.read_text(encoding="utf-8").strip()
                if hw_s.isdigit():
                    hw_gen = int(hw_s)
            if as_gen < 1 or as_gen < ls_gen or (hw_gen > 0 and as_gen < hw_gen):
                return False, "", ""
            as_fp = str(as_obj.get("fp", ""))
            as_name = str(as_obj.get("name", ""))
            as_host = str(as_obj.get("host", ""))
            as_row = str(as_obj.get("row", ""))
            if not as_row.isdigit() or int(as_row) < 1:
                return False, "", ""
            if as_fp != ls_fp or sha256_str(as_name) != ls_label:
                return False, "", ""
            # Disk outbound fingerprint check
            disk_cfg_obj = json.loads(disk_txt)
            proxy_obs = [o for o in disk_cfg_obj.get("outbounds", []) if o.get("tag") == "proxy"]
            if len(proxy_obs) != 1:
                return False, "", ""
            disk_fp = fp_a if proxy_obs[0]["settings"]["servers"][0]["port"] == 25101 else fp_b
            if as_fp != disk_fp:
                return False, "", ""
            # Legacy mirror check
            if (
                post_db.get("mr_active_node") != as_row
                or post_db.get("mr_active_name") != as_name
                or post_db.get("mr_active_host") != as_host
                or post_db.get("mr_active_fp") != as_fp
            ):
                return False, "", ""
            # TSV row match if nodes.tsv exists and is non-empty
            tsv_p = mr_dir / "nodes.tsv"
            if tsv_p.is_file() and tsv_p.stat().st_size > 0:
                matched_rows = [ln.split("\t") for ln in tsv_p.read_text(encoding="utf-8").splitlines() if ln.split("\t")[0] == as_row]
                if len(matched_rows) != 1:
                    return False, "", ""
                r_id, _r_pr, r_nm, r_ho, r_po, _r_ob = matched_rows[0]
                r_fp = fp_a if r_po == "25101" else fp_b
                if r_nm != as_name or r_ho != as_host or r_fp != as_fp:
                    return False, "", ""
            return True, as_fp, as_name

        def simulate_ui_highlighted_rows(status_obj: dict, post_db: dict) -> list[dict]:
            # Exact UI highlighting contract in Module_merlinray.asp:
            # No row highlighted unless running===true, cfg_synced===true, reselect_required!=="1",
            # and status.table_ver === status.node_list_ver === dbus.mr_node_list_ver !== "v1:empty"
            if not (status_obj.get("running") is True and status_obj.get("cfg_synced") is True):
                return []
            if str(status_obj.get("reselect_required", "0")) == "1":
                return []
            tver = str(status_obj.get("table_ver", ""))
            nver = str(status_obj.get("node_list_ver", ""))
            db_ver = post_db.get("mr_node_list_ver", "")
            if not tver or tver == "v1:empty" or tver != nver or tver != db_ver:
                return []
            try:
                rows = json.loads(post_db.get("mr_node_list", "[]") or "[]")
            except Exception:
                return []
            act_id = str(status_obj.get("active_node", ""))
            act_fp = str(status_obj.get("active_fp", ""))
            act_nm = str(status_obj.get("active_name", ""))
            hits = []
            for r in rows:
                if str(r.get("id", "")) == act_id:
                    if act_fp and r.get("fp") and str(r.get("fp")) != act_fp:
                        continue
                    if act_nm and r.get("name") and str(r.get("name")) != act_nm:
                        continue
                    hits.append(r)
            return hits

        stats = {
            "total": 0,
            "passed": 0,
            "violations": 0,
            "i1_checked": 0,
            "i2_checked": 0,
            "i2_liveness_checked": 0,
            "i3_checked": 0,
            "i4_active_checked": 0,
            "i4_dead_clean_checked": 0,
        }
        violations = []

        with SHARD_FILE.open("r", encoding="utf-8") as sf:
            for raw_line in sf:
                raw_line = raw_line.strip()
                if not raw_line:
                    continue
                cid_s, proc_dim, entry_dim, live_dim, tsv_dim, disk_dim, dbus_dim, lh_dim = raw_line.split("\t")
                cid = int(cid_s)
                case_label = f"#{cid}[proc={proc_dim},entry={entry_dim},live={live_dim},tsv={tsv_dim},disk={disk_dim},dbus={dbus_dim},lh={lh_dim}]"
                stats["total"] += 1

                pre_xpid = 0
                pre_ticks = ""
                held_sock = None
                actual_peer = "NONE"

                try:
                    if proc_dim == "alive_B":
                        pre_xpid, _pre_cpid = ensure_live_b_running()
                        pre_ticks = proc_start_ticks(pre_xpid)
                    else:
                        ensure_daemons_dead()

                    # Seed reselect/backoff/gen_hw clean baseline for this state cell
                    reselect_file.unlink(missing_ok=True)
                    backoff_file.unlink(missing_ok=True)
                    pathlib.Path("/tmp/.merlinray_table_ver").unlink(missing_ok=True)
                    gen_hw_file.write_text("2\n", encoding="utf-8")

                    # Seed TSV
                    ttxt = tsv_texts[tsv_dim]
                    if ttxt:
                        (mr_dir / "nodes.tsv").write_text(ttxt, encoding="utf-8")
                    else:
                        (mr_dir / "nodes.tsv").unlink(missing_ok=True)

                    # Seed disk xray.json
                    if disk_dim == "A":
                        (mr_dir / "xray.json").write_bytes(cfg_a_bytes)
                    elif disk_dim == "B":
                        (mr_dir / "xray.json").write_bytes(cfg_b_bytes)
                    else:
                        (mr_dir / "xray.json").unlink(missing_ok=True)

                    # Seed .live
                    if live_dim == "B":
                        if proc_dim == "alive_B":
                            live_file.write_text(
                                f"{pre_xpid} {pre_ticks} {cfg_b_sha} {fp_b} {name_b_sha} chn 2\n",
                                encoding="utf-8",
                            )
                        else:
                            live_file.write_text(
                                f"999991 12345 {cfg_b_sha} {fp_b} {name_b_sha} chn 2\n",
                                encoding="utf-8",
                            )
                    elif live_dim == "A":
                        # Stale receipt left over from an earlier Node-A process
                        live_file.write_text(
                            f"999990 12344 {cfg_a_sha} {fp_a} {name_a_sha} chn 1\n",
                            encoding="utf-8",
                        )
                    else:
                        live_file.unlink(missing_ok=True)

                    # Seed DBus
                    dbus_kv = build_dbus_seed(dbus_dim, lh_dim, tsv_dim)
                    dbus_write_all(dbus_kv)

                    # For entry == nat on alive_B, detach PREROUTING before running nat so I4 tests real NAT reconstruction!
                    if entry_dim == "nat":
                        subprocess.run(["/sbin/iptables", "-t", "nat", "-F", "PREROUTING"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

                    # Open real persistent TCP connection BEFORE entrypoint for I1 conservation check
                    if proc_dim == "alive_B":
                        held_sock = open_socks5_stream(23456)
                        pre_echo = echo_on_stream(held_sock, "PRE")
                        if pre_echo != "PEER_B:PRE":
                            raise RuntimeError(f"Pre-entrypoint held socket echoed {pre_echo!r} instead of PEER_B:PRE")

                    # Determine cold expected unambiguous peer (if proc == dead)
                    cold_valid_peer = None
                    if proc_dim == "dead":
                        if entry_dim in ("cron", "sync-manual"):
                            # cron & sync-manual fetch fresh [Node-A, Node-B] from mr_sub_url, so non-conflicting atomic DBus A/B resolves against [A, B]!
                            if dbus_dim == "A" and disk_dim in ("A", "empty"):
                                cold_valid_peer = "PEER_A"
                            elif dbus_dim == "B" and disk_dim in ("B", "empty"):
                                cold_valid_peer = "PEER_B"
                        else:
                            if dbus_dim == "A" and disk_dim in ("A", "empty") and tsv_dim in ("AB", "A"):
                                cold_valid_peer = "PEER_A"
                            elif dbus_dim == "B" and disk_dim in ("B", "empty") and tsv_dim in ("AB", "twin_alias"):
                                cold_valid_peer = "PEER_B"
                            elif dbus_dim == "A" and disk_dim == "A" and tsv_dim == "empty":
                                cold_valid_peer = "PEER_A"
                            elif dbus_dim == "B" and disk_dim == "B" and tsv_dim == "empty":
                                cold_valid_peer = "PEER_B"

                    # Execute entrypoint under BusyBox-only router PATH
                    select_target_present = False
                    if entry_dim == "cron":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "cron"])
                    elif entry_dim == "sync-manual":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "sync"])
                    elif entry_dim == "watchdog":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_config.sh", "watchdog"])
                    elif entry_dim == "nat":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_config.sh", "nat"])
                    elif entry_dim == "apply":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_config.sh", "apply"])
                    elif entry_dim == "reload":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_config.sh", "reload"])
                    elif entry_dim == "hydrate_meta":
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "hydrate_meta"])
                    elif entry_dim in ("select-A", "select-B"):
                        want_name = "Node-A" if entry_dim == "select-A" else "Node-B"
                        want_fp = fp_a if entry_dim == "select-A" else fp_b
                        cur_tm = tbl_meta[tsv_dim]
                        hit_rows = [r for r in cur_tm["rows"] if r.get("fp") == want_fp and r.get("name") == want_name]
                        cur_db = dbus_read_all()
                        if len(hit_rows) == 1:
                            select_target_present = True
                            hr = hit_rows[0]
                            cur_db["mr_select_target"] = str(hr["id"])
                            cur_db["mr_select_ver"] = cur_tm["ver"]
                            cur_db["mr_select_uid"] = hr["uid"]
                            cur_db["mr_select_fp"] = hr["fp"]
                        else:
                            select_target_present = False
                            cur_db["mr_select_target"] = "1"
                            cur_db["mr_select_ver"] = "v1:deadbeefdeadbeef"
                            cur_db["mr_select_uid"] = "u1:deadbeefdeadbeef"
                            cur_db["mr_select_fp"] = want_fp
                        dbus_write_all(cur_db)
                        cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_sub.sh", "950", "select"])
                    else:
                        raise RuntimeError(f"Unknown entrypoint {entry_dim}")

                    case_errs = []

                    # --- ASSERT I1: Process & Open-TCP Conservation ---
                    i1_entries = ("cron", "sync-manual", "watchdog", "nat", "hydrate_meta", "apply")
                    if proc_dim == "alive_B" and entry_dim in i1_entries:
                        stats["i1_checked"] += 1
                        post_xpid = read_pidfile_owned(xray_pidfile, "/merlinray/bin/xray")
                        post_ticks = proc_start_ticks(post_xpid) if post_xpid else ""
                        if post_xpid != pre_xpid or post_ticks != pre_ticks:
                            case_errs.append(f"I1_PID_CHANGED(pre={pre_xpid}/{pre_ticks},post={post_xpid}/{post_ticks})")
                        try:
                            post_echo = echo_on_stream(held_sock, "POST")
                            if post_echo != "PEER_B:POST":
                                case_errs.append(f"I1_TCP_ECHO_MISMATCH({post_echo!r})")
                        except Exception as exc:
                            case_errs.append(f"I1_HELD_TCP_DROPPED({exc})")

                    # --- ASSERT I2: Exit Peer Conservation ---
                    stats["i2_checked"] += 1
                    actual_peer = probe_fresh_peer()
                    if proc_dim == "alive_B":
                        if entry_dim in ("cron", "sync-manual", "watchdog", "nat", "hydrate_meta", "apply", "reload"):
                            if actual_peer != "PEER_B":
                                case_errs.append(f"I2_PEER_DRIFT(expected=PEER_B,got={actual_peer})")
                        elif entry_dim == "select-A":
                            exp_p = "PEER_A" if select_target_present else "PEER_B"
                            if actual_peer != exp_p:
                                case_errs.append(f"I2_SELECT_A_PEER(expected={exp_p},got={actual_peer},rc={cp.returncode})")
                        elif entry_dim == "select-B":
                            if actual_peer != "PEER_B":
                                case_errs.append(f"I2_SELECT_B_PEER(expected=PEER_B,got={actual_peer},rc={cp.returncode})")
                    else:
                        # proc == dead
                        if entry_dim == "hydrate_meta":
                            if actual_peer != "NONE":
                                case_errs.append(f"I2_HYDRATE_STARTED_PROC({actual_peer})")
                        elif entry_dim in ("select-A", "select-B"):
                            want_p = "PEER_A" if entry_dim == "select-A" else "PEER_B"
                            exp_p = want_p if select_target_present else "NONE"
                            if actual_peer != exp_p:
                                case_errs.append(f"I2_DEAD_SELECT_PEER(expected={exp_p},got={actual_peer},rc={cp.returncode})")
                        else:
                            if cold_valid_peer is None:
                                # Ambiguous/conflicting/wiped DBus state MUST NOT silently pick a peer!
                                if actual_peer != "NONE":
                                    case_errs.append(f"I2_UNCONFIRMED_COLD_AUTOSTART(got={actual_peer})")
                            else:
                                # A7: Valid cold state MUST actively start cold_valid_peer on watchdog/nat/reload/apply!
                                if entry_dim in ("watchdog", "nat", "reload", "apply"):
                                    stats["i2_liveness_checked"] += 1
                                    if actual_peer == "NONE":
                                        case_errs.append(f"I2_LIVENESS_NOT_STARTED(expected={cold_valid_peer},rc={cp.returncode})")
                                    elif actual_peer != cold_valid_peer:
                                        case_errs.append(f"I2_COLD_WRONG_PEER(expected={cold_valid_peer},got={actual_peer})")
                                else:
                                    if actual_peer not in (cold_valid_peer, "NONE"):
                                        case_errs.append(f"I2_COLD_WRONG_PEER(expected={cold_valid_peer},got={actual_peer})")

                    # --- ASSERT I3: Truthful status.running & UI Row Highlight ---
                    stats["i3_checked"] += 1
                    st_cp = run_router_cmd(["/bin/sh", "/koolshare/scripts/mr_status.sh", "probe", "fast"])
                    if st_cp.returncode != 0:
                        case_errs.append(f"I3_STATUS_EXIT({st_cp.returncode})")
                    else:
                        st_obj = json.loads(st_cp.stdout.strip())
                        post_db = dbus_read_all()
                        exp_running, exp_fp, exp_name = compute_ground_truth_i3(post_db)
                        if bool(st_obj.get("running")) != exp_running:
                            case_errs.append(f"I3_RUNNING_MISMATCH(status.running={st_obj.get('running')},truth={exp_running})")
                        hl_rows = simulate_ui_highlighted_rows(st_obj, post_db)
                        if not exp_running:
                            if len(hl_rows) != 0:
                                case_errs.append(f"I3_FALSE_HIGHLIGHT_WHEN_NOT_RUNNING({hl_rows})")
                        else:
                            if len(hl_rows) > 1:
                                case_errs.append(f"I3_MULTI_ROW_HIGHLIGHT({hl_rows})")
                            elif len(hl_rows) == 1:
                                if hl_rows[0].get("fp") != exp_fp or hl_rows[0].get("name") != exp_name:
                                    case_errs.append(f"I3_WRONG_ROW_HIGHLIGHT(got={hl_rows[0]},exp={exp_name}/{exp_fp})")

                    # --- ASSERT I4: Data-Plane Conservation on nat ---
                    if entry_dim == "nat":
                        pre_rules = subprocess.run(
                            ["/sbin/iptables", "-t", "nat", "-S", "PREROUTING"],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                        ).stdout.splitlines()
                        mr_jumps = [ln for ln in pre_rules if " -j MERLINRAY" in ln]
                        post_x = read_pidfile_owned(xray_pidfile, "/merlinray/bin/xray")
                        post_c = read_pidfile_owned(cdns_pidfile, "/merlinray/bin/chinadns-ng")
                        if post_x and post_c:
                            stats["i4_active_checked"] += 1
                            if len(mr_jumps) != 1:
                                case_errs.append(f"I4_PREROUTING_JUMPS(expected=1,got={len(mr_jumps)})")
                            chain_rules = subprocess.run(
                                ["/sbin/iptables", "-t", "nat", "-S", "MERLINRAY"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                            ).stdout.splitlines()
                            redirs = [ln for ln in chain_rules if "REDIRECT" in ln and "3333" in ln]
                            if len(redirs) < 1:
                                case_errs.append(f"I4_NO_REDIRECT_RULE({chain_rules})")
                            wl_out = subprocess.run(
                                ["/sbin/ipset", "list", "mr_whitelist"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                            ).stdout
                            if "192.168.50.0/24" not in wl_out and "192.168.0.0/16" not in wl_out:
                                case_errs.append("I4_LAN_MISSING_FROM_WHITELIST")
                        else:
                            stats["i4_dead_clean_checked"] += 1
                            if len(mr_jumps) != 0:
                                case_errs.append(f"I4_DEAD_BLACKHOLE_JUMP(got={len(mr_jumps)})")

                    if pathlib.Path("/sandbox/state/python_poison_triggered").exists():
                        case_errs.append("S6_PYTHON_POISON_TRIGGERED")

                    if case_errs:
                        stats["violations"] += 1
                        violations.append(f"{case_label}\t{','.join(case_errs)}")
                    else:
                        stats["passed"] += 1

                finally:
                    if proc_dim == "alive_B" or actual_peer != "NONE" or entry_dim == "nat":
                        nat_dirty = True
                    if held_sock is not None:
                        try:
                            held_sock.close()
                        except OSError:
                            pass

        ensure_daemons_dead()
        RESULT_FILE.write_text(json.dumps(stats, indent=2) + "\n", encoding="utf-8")
        VIOL_FILE.write_text(("\n".join(violations) + ("\n" if violations else "")), encoding="utf-8")
    finally:
        STOP_SERVERS = True
        upstream_srv.terminate()
        try:
            upstream_srv.wait(timeout=2.0)
        except Exception:
            upstream_srv.kill()


if __name__ == "__main__":
    main()
PYDRIVER
chmod 0755 "${WORK_BASE}/worker_driver.py"

run_one_worker() {
	local wid="$1"
	local shard="${WORK_BASE}/shard_${wid}.tsv"
	[ -s "${shard}" ] || return 0
	local wdir="${WORK_BASE}/w_${wid}"
	mkdir -p "${wdir}/rootfs" "${wdir}/work/mocks" "${wdir}/work/state" "${wdir}/work/bins" "${wdir}/work/bb_bin"
	cp -f "${shard}" "${wdir}/work/shard.tsv"
	cp -f "${WORK_BASE}/worker_driver.py" "${wdir}/work/worker_driver.py"

	run_root unshare --mount --net --pid --fork --propagation private bash -s -- "${ROOT_DIR}" "${wdir}" "${wid}" <<'W_EOS'
set -euo pipefail
ROOT_DIR="$1"
WDIR="$2"
WID="$3"
ROOTFS="${WDIR}/rootfs"

# Bring up isolated loopback (with 93.184.216.{11,12,34} public unicast IPs) & dummy br0 LAN interface inside private network namespace
ip link set lo up
ip addr add 93.184.216.11/32 dev lo
ip addr add 93.184.216.12/32 dev lo
ip addr add 93.184.216.34/32 dev lo
ip link add br0 type dummy
ip addr add 192.168.50.1/24 dev br0
ip link set br0 up

mount -t tmpfs -o size=128M,mode=0755 tmpfs "${ROOTFS}"
mkdir -p \
	"${ROOTFS}/proc" "${ROOTFS}/sys" "${ROOTFS}/dev" "${ROOTFS}/etc" \
	"${ROOTFS}/usr/bin" "${ROOTFS}/usr/sbin" "${ROOTFS}/usr/lib" "${ROOTFS}/usr/share" \
	"${ROOTFS}/host_usr_bin" "${ROOTFS}/repo" "${ROOTFS}/sandbox" \
	"${ROOTFS}/tmp" "${ROOTFS}/var/run" "${ROOTFS}/var/lock" "${ROOTFS}/run" \
	"${ROOTFS}/koolshare/scripts" "${ROOTFS}/jffs/scripts" "${ROOTFS}/jffs/configs"
chmod 1777 "${ROOTFS}/tmp"

bind_ro() {
	mount --bind "$1" "$2"
	mount -o remount,ro,bind "$2"
}

setup_ro_dev() {
	local droot="$1"
	mount -t tmpfs -o size=1M,mode=0755 tmpfs "${droot}"
	for _dn in null zero full random urandom; do
		[ -e "/dev/${_dn}" ] || continue
		: > "${droot}/${_dn}"
		mount --bind "/dev/${_dn}" "${droot}/${_dn}"
	done
	ln -s /proc/self/fd "${droot}/fd"
	ln -s /proc/self/fd/0 "${droot}/stdin"
	ln -s /proc/self/fd/1 "${droot}/stdout"
	ln -s /proc/self/fd/2 "${droot}/stderr"
	mount -o remount,ro "${droot}"
}

assert_ro_mounts() {
	local rfs="$1"
	for _mp in "${rfs}/dev" "${rfs}/etc" "${rfs}/usr/lib" "${rfs}/host_usr_bin" "${rfs}/repo"; do
		if ! awk -v m="${_mp}" '$5 == m && ($6 ~ /(^|,)ro(,|$)/ || $NF ~ /(^|,)ro(,|$)/) {ok=1} END {exit !ok}' /proc/self/mountinfo; then
			echo "[FAIL] Sandbox mount ${_mp} is NOT read-only in /proc/self/mountinfo!" >&2
			exit 1
		fi
	done
}

mount -t proc proc "${ROOTFS}/proc"
bind_ro /sys "${ROOTFS}/sys"
setup_ro_dev "${ROOTFS}/dev"
bind_ro /etc "${ROOTFS}/etc"
bind_ro /usr/lib "${ROOTFS}/usr/lib"
bind_ro /usr/sbin "${ROOTFS}/usr/sbin"
bind_ro /usr/share "${ROOTFS}/usr/share"
bind_ro /usr/bin "${ROOTFS}/host_usr_bin"
for ulib in lib32 lib64 libx32 libexec; do
	if [ -L "/usr/${ulib}" ]; then
		ln -s "$(readlink "/usr/${ulib}")" "${ROOTFS}/usr/${ulib}"
	elif [ -d "/usr/${ulib}" ]; then
		mkdir -p "${ROOTFS}/usr/${ulib}"
		bind_ro "/usr/${ulib}" "${ROOTFS}/usr/${ulib}"
	fi
done

for topd in lib lib32 lib64 libx32 sbin; do
	if [ -L "/${topd}" ]; then
		ln -s "$(readlink "/${topd}")" "${ROOTFS}/${topd}"
	elif [ -d "/${topd}" ]; then
		mkdir -p "${ROOTFS}/${topd}"
		bind_ro "/${topd}" "${ROOTFS}/${topd}"
	fi
done

if [ ! -L /bin ] && [ -d /bin ]; then
	mkdir -p "${ROOTFS}/host_bin"
	bind_ro /bin "${ROOTFS}/host_bin"
	for b in /bin/*; do
		[ -e "$b" ] || continue
		bn="$(basename "$b")"
		case "$bn" in python|python2*|python3*|skipd) continue ;; esac
		ln -sfn "/host_bin/${bn}" "${ROOTFS}/usr/bin/${bn}"
	done
fi

for b in /usr/bin/*; do
	[ -e "$b" ] || continue
	bn="$(basename "$b")"
	case "$bn" in python|python2*|python3*|skipd) continue ;; esac
	ln -sfn "/host_usr_bin/${bn}" "${ROOTFS}/usr/bin/${bn}"
done
ln -sfn usr/bin "${ROOTFS}/bin"

bind_ro "${ROOT_DIR}" "${ROOTFS}/repo"
mount --bind "${WDIR}/work" "${ROOTFS}/sandbox"
assert_ro_mounts "${ROOTFS}"

chroot "${ROOTFS}" /bin/bash -s -- "${WID}" <<'CH_EOS'
set -euo pipefail
WID="$1"
cp -f /repo/.build-work/bins/xray_arm64_raw /sandbox/bins/xray
cp -f /repo/.build-work/bins/cdns_arm64 /sandbox/bins/chinadns-ng
chmod 0755 /sandbox/bins/xray /sandbox/bins/chinadns-ng

# Strict BusyBox-only router tool directory (/sandbox/bb_bin) + real kernel iptables/ipset/curl/openssl
BB_BIN="$(command -v busybox)"
for app in sh ash awk sed grep tr df du dd od head tail readlink printf cat cut uname timeout true false netstat sha256sum nslookup mkfifo nc rm rmdir sleep mkdir mv cp chmod chown ln date wc sort uniq basename dirname touch find tar gzip pidof killall base64; do
	ln -sfn "$BB_BIN" "/sandbox/bb_bin/$app"
done
for sysbin in iptables ipset curl openssl flock; do
	sb_path="$(command -v "$sysbin" 2>/dev/null || true)"
	[ -n "$sb_path" ] && ln -sfn "$sb_path" "/sandbox/bb_bin/$sysbin"
done

cat > /koolshare/scripts/base.sh <<'EOF'
#!/bin/sh
http_response() { printf '%s\n' "$1" >/dev/null; }
EOF
chmod 0755 /koolshare/scripts/base.sh

touch /sandbox/mocks/skipd && chmod 0755 /sandbox/mocks/skipd
ln -sfn /sandbox/mocks/skipd /usr/bin/skipd

# S6: Poison python & python3 in router PATH
for pyname in python python3; do
	cat > "/sandbox/mocks/${pyname}" <<'EOF'
#!/bin/sh
touch /sandbox/state/python_poison_triggered
exit 99
EOF
	chmod 0755 "/sandbox/mocks/${pyname}"
done

cat > /sandbox/mocks/dbus <<'EOF'
#!/bin/sh
DB="/sandbox/state/dbus.kv"
touch "$DB"
case "$1" in
	set)
		k="${2%%=*}"; v="${2#*=}"
		grep -v "^${k}=" "$DB" > "${DB}.tmp" 2>/dev/null || true
		printf '%s=%s\n' "$k" "$v" >> "${DB}.tmp"
		mv -f "${DB}.tmp" "$DB"
		;;
	get)
		awk -F '=' -v k="$2" '$1 == k {sub(/^[^=]*=/, "", $0); print $0; exit}' "$DB"
		;;
	list)
		grep "^$2" "$DB" 2>/dev/null || true
		;;
	remove)
		grep -v "^$2=" "$DB" > "${DB}.tmp" 2>/dev/null || true
		mv -f "${DB}.tmp" "$DB"
		;;
esac
EOF

cat > /sandbox/mocks/nvram <<'EOF'
#!/bin/sh
case "$1:$2" in
	get:odmpid|get:productid) echo "GT-AX6000" ;;
	get:sc_skin) echo "ROG" ;;
	get:lan_ipaddr) echo "192.168.50.1" ;;
	get:wan0_dns) echo "127.0.0.1" ;;
	*) echo "" ;;
esac
EOF

cat > /sandbox/mocks/cru <<'EOF'
#!/bin/sh
LOG="/sandbox/state/cron"
touch "$LOG"
case "$1" in
	a) grep -v "^$2:" "$LOG" > "${LOG}.tmp" || true; echo "$2:$3" >> "${LOG}.tmp"; mv -f "${LOG}.tmp" "$LOG" ;;
	d) grep -v "^$2:" "$LOG" > "${LOG}.tmp" || true; mv -f "${LOG}.tmp" "$LOG" ;;
	l) cat "$LOG" ;;
esac
EOF

cat > /sandbox/mocks/service <<'EOF'
#!/bin/sh
exit 0
EOF

chmod 0755 /sandbox/mocks/*

exec /host_usr_bin/python3 /sandbox/worker_driver.py \
	/sandbox/shard.tsv \
	/sandbox/result.json \
	/sandbox/violations.tsv \
	"${WID}"
CH_EOS
W_EOS
}

T_START="$(date +%s)"
echo ">>> Launching ${JOBS} isolated unshare --mount --net workers across ${TOTAL_CASES} cases..."
PIDS=()
for ((w = 0; w < JOBS; w++)); do
	if [ -s "${WORK_BASE}/shard_${w}.tsv" ]; then
		run_one_worker "${w}" &
		PIDS+=("$!")
	fi
done

FAIL_WORKERS=0
for pid in "${PIDS[@]}"; do
	if ! wait "${pid}"; then
		FAIL_WORKERS=$((FAIL_WORKERS + 1))
	fi
done
T_END="$(date +%s)"
ELAPSED=$((T_END - T_START))

if [ "${FAIL_WORKERS}" -ne 0 ]; then
	echo "[FAIL] ${FAIL_WORKERS} worker(s) crashed during state matrix execution!" >&2
	exit 1
fi

python3 - "${WORK_BASE}" "${OUT_DIR}" "${MODE}" "${TOTAL_CASES}" "${JOBS}" "${ELAPSED}" <<'PYAGG'
import json, pathlib, sys

work_base = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])
mode = sys.argv[3]
expected_total = int(sys.argv[4])
jobs = int(sys.argv[5])
elapsed = int(sys.argv[6])

agg = {
    "mode": mode,
    "expected_cases": expected_total,
    "executed_cases": 0,
    "passed_cases": 0,
    "violation_cases": 0,
    "workers": jobs,
    "elapsed_seconds": elapsed,
    "i1_process_and_tcp_checked": 0,
    "i2_exit_peer_checked": 0,
    "i2_liveness_checked": 0,
    "i3_truthful_status_and_ui_checked": 0,
    "i4_active_dataplane_checked": 0,
    "i4_dead_clean_teardown_checked": 0,
}
all_viols = []

for wdir in sorted(work_base.glob("w_*")):
    rf = wdir / "work/result.json"
    vf = wdir / "work/violations.tsv"
    if not rf.is_file():
        raise SystemExit(f"[FAIL] Missing worker result file: {rf}")
    d = json.loads(rf.read_text(encoding="utf-8"))
    agg["executed_cases"] += d["total"]
    agg["passed_cases"] += d["passed"]
    agg["violation_cases"] += d["violations"]
    agg["i1_process_and_tcp_checked"] += d["i1_checked"]
    agg["i2_exit_peer_checked"] += d["i2_checked"]
    agg["i2_liveness_checked"] += d["i2_liveness_checked"]
    agg["i3_truthful_status_and_ui_checked"] += d["i3_checked"]
    agg["i4_active_dataplane_checked"] += d["i4_active_checked"]
    agg["i4_dead_clean_teardown_checked"] += d["i4_dead_clean_checked"]
    if vf.is_file():
        for ln in vf.read_text(encoding="utf-8").splitlines():
            if ln.strip():
                all_viols.append(ln.strip())

summary_path = out_dir / "state_matrix_summary.json"
viols_path = out_dir / "state_matrix_violations.tsv"
summary_path.write_text(json.dumps(agg, indent=2) + "\n", encoding="utf-8")
viols_path.write_text(("\n".join(all_viols) + ("\n" if all_viols else "")), encoding="utf-8")

print(json.dumps(agg, indent=2))
if agg["executed_cases"] != expected_total:
    raise SystemExit(f"[FAIL] Executed {agg['executed_cases']} cases, expected {expected_total}")
if agg["violation_cases"] != 0 or all_viols:
    print("[FAIL] Invariant violations detected:", file=sys.stderr)
    for v in all_viols[:50]:
        print("  ", v, file=sys.stderr)
    raise SystemExit(1)

print(f"[PASS] S5 Invariant State Matrix ({mode}): {agg['passed_cases']}/{expected_total} cases passed with 0 violations in {elapsed}s.")
PYAGG
