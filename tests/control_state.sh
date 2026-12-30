#!/bin/sh
# Linux, dash or BusyBox ash. No router paths are written and no daemon is started.
set -e
cd "$(dirname "$0")/.."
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
T=$(mktemp -d "${TMPDIR:-/tmp}/mr-ctrl.XXXXXX")
trap 'mr_safe_rm_rf "$T"' EXIT
pkg=plugin/merlinray/scripts
sed '\|/koolshare/scripts/base\.sh|d' "$pkg/mr_base.sh" >"$T/base"
sed -e '\|^\. /koolshare/scripts/mr_base\.sh|d' -e '/^case "\$1" in/,$d' "$pkg/mr_sub.sh" >"$T/sub"
. "$T/base"
. "$T/sub"
fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }

MR_LIVE_STATE="$T/live"
MR_XRAY_PIDFILE="$T/pid"
MR_GEN_HW_FILE="$T/gen.hw"
MR_RESELECT_FILE="$T/reselect"
MR_XRAY_BIN=""
printf '%s\n' "$$" >"$MR_XRAY_PIDFILE"
cfg=$(mr_str_sha256 sample)
fp=$(mr_str_sha256 outbound_b)
label=$(mr_str_sha256 'second alias')
mr_write_live_state "$$" "$cfg" "$fp" "$label" "gfw" "3"
[ "$(stat -c %a "$MR_LIVE_STATE")" = 600 ] || fail permissions
mr_read_live_state "$$" || fail read
[ "$ls_cfg" = "$cfg" ] && [ "$ls_fp" = "$fp" ] && [ "$ls_label" = "$label" ] && [ "$ls_mode" = "gfw" ] && [ "$ls_gen" = "3" ] || fail digests
if mr_read_live_state 0; then fail wrong_pid; fi
(
	mr_get() {
		case "$1" in
			mr_active_state) printf '{"gen":%s,"fp":"%s","name":"%s","host":"198.51.100.2","proto":"vless","rot_fp":"","other_fps":"NONE","row":2}' "$cur_gen" "$cur_fp" "$alias" ;;
			mr_reselect_required) printf '' ;;
		esac
	}
	cur_gen=3
	cur_fp="$fp"
	alias='second alias'
	mr_live_record_matches "$$" "$cfg" || fail correct_alias
	alias='first alias'
	if mr_live_record_matches "$$" "$cfg"; then fail wrong_alias; fi
	mr_live_record_matches "$$" "$cfg" pending_label || fail intentional_rename
	if mr_live_record_matches "$$" "$label" pending_label; then fail changed_config; fi
	alias='second alias'
	cur_gen=2
	if mr_live_record_matches "$$" "$cfg"; then fail monotonic_gen_regression; fi
)
echo 'PASS 7-field S1 live record rejects stale aliases, monotonic gen rollback, and missing receipt'

cp "$MR_LIVE_STATE" "$T/good"
rm -f "$MR_LIVE_STATE"
if mr_live_record_matches "$$" "$cfg"; then fail missing_live_must_fail_I3; fi
awk '{$2=$2+1; print}' "$T/good" >"$MR_LIVE_STATE"
if mr_read_live_state "$$"; then fail reused_pid; fi
printf '%s %s %s invalid\n' "$$" "$(mr_start_ticks "$$")" "$cfg" >"$MR_LIVE_STATE"
if mr_read_live_state "$$"; then fail malformed; fi
rm -f "$MR_LIVE_STATE"
ln -s "$T/good" "$MR_LIVE_STATE"
if mr_read_live_state "$$"; then fail symlink; fi
echo 'PASS permissions, PID reuse, missing receipt fail-closed, malformed and symlink rejection'

# Pure-awk multi-line JSON extraction & canonical key-sorted normalization test (zero python3)
cat >"$T/pretty_xray.json" <<'EOF_JSON'
{
  "log": { "loglevel": "warning" },
  "outbounds": [
    {
      "tag": "direct",
      "protocol": "freedom",
      "settings": {}
    },
    {
      "streamSettings": {
        "tlsSettings": {
          "useSystemCA": true,
          "fingerprint": "chrome",
          "allowInsecure": false,
          "serverName": "cdn.example.com"
        },
        "security": "tls",
        "network": "ws"
      },
      "protocol": "vmess",
      "tag": "proxy",
      "settings": {
        "vnext": [
          {
            "port": 443,
            "address": "198.51.100.12",
            "users": [ { "security": "auto", "alterId": 0, "id": "b831381d-6324-4d53-ad4f-8cda48b30811" } ]
          }
        ]
      }
    }
  ]
}
EOF_JSON
ob_pretty=$(mr_extract_cfg_proxy_outbound "$T/pretty_xray.json") || fail extract_pretty
ob_reordered='{"tag":"proxy","protocol":"vmess","settings":{"vnext":[{"address":"198.51.100.12","port":443,"users":[{"id":"b831381d-6324-4d53-ad4f-8cda48b30811","alterId":0,"security":"auto"}]}]},"streamSettings":{"network":"ws","security":"tls","tlsSettings":{"serverName":"cdn.example.com","fingerprint":"chrome","allowInsecure":false}}}'
ob_single=$(mr_norm_outbound_identity "$ob_reordered") || fail norm_single
[ "$ob_pretty" = "$ob_single" ] || fail canonical_mismatch
echo 'PASS pure-awk multi-line JSON extraction and key-sorted canonical fingerprint parity'

printf '1\tss\tfirst alias\t198.51.100.1\t443\t%s\n2\tss\tsecond alias\t198.51.100.1\t443\t%s\n3\tss\tother\t198.51.100.9\t443\t{"tag":"proxy","protocol":"shadowsocks","settings":{"servers":[{"address":"198.51.100.9","port":443,"method":"aes-256-gcm","password":"p"}]}}\n' "$ob_reordered" "$ob_reordered" >"$T/nodes"
fp_shared=$(mr_str_sha256 "$ob_single")
fp_other=$(mr_str_sha256 "$(mr_norm_outbound_identity '{"tag":"proxy","protocol":"shadowsocks","settings":{"servers":[{"address":"198.51.100.9","port":443,"method":"aes-256-gcm","password":"p"}]}}')")
[ "$(mr_find_tsv_row_by_fp "$T/nodes" "$fp_shared" "$label")" = 2 ] || fail fp_label
[ "$(mr_find_tsv_row_by_fp "$T/nodes" "$fp_other")" = 3 ] || fail fp_unique
rc=0
mr_find_tsv_row_by_fp "$T/nodes" "$fp_shared" || rc=$?
[ "$rc" = 2 ] || fail fp_ambiguous
rc=0
mr_find_tsv_row_by_fp "$T/nodes" "$(mr_str_sha256 absent)" || rc=$?
[ "$rc" = 1 ] || fail fp_no_match
sed 's/first alias/second alias/' "$T/nodes" >"$T/twins"
rc=0
mr_find_tsv_row_by_fp "$T/twins" "$fp_shared" "$label" || rc=$?
[ "$rc" = 2 ] || fail fp_exact_twins
echo 'PASS S4 fingerprint-primary row resolution across aliases, duplicates, unique and absent rows'

dbus() {
	case "$1" in
		get) cat "$T/$2" 2>/dev/null || true ;;
		remove) echo remove >>"$T/writes"; return "$remove_rc" ;;
		set) echo set >>"$T/writes"; return 1 ;;
		*) return 1 ;;
	esac
}
printf 'v1:1111222233334444' >"$T/mr_node_list_ver"
printf '[1]' >"$T/mr_node_list"
printf '1' >"$T/mr_node_count"
for remove_rc in 0 1; do
	: >"$T/writes"
	mr_commit_node_table_dbus '[1]' 1 v1:1111222233334444
	[ ! -s "$T/writes" ] || fail unnecessary_write
	for change in list count version; do
		case "$change" in
			list) set -- '[2]' 1 v1:1111222233334444 ;;
			count) set -- '[1]' 2 v1:1111222233334444 ;;
			version) set -- '[1]' 1 v1:aaaabbbbccccdddd ;;
		esac
		if mr_commit_node_table_dbus "$@"; then fail "accepted $change"; fi
		[ "$MR_TBL_COMMIT_STAGE" = ver_stuck ] || fail invalidation
		if grep -qx set "$T/writes"; then fail partial_publication; fi
	done
done
echo 'PASS unchanged snapshot skips all writes, changed snapshots require invalidation'

# B3 & B4 pure-awk splitter, JSON outbound parser (single + outbounds array + trojan/vless/vmess/ss), and Xray version cache check
XCOUNT_FILE="$T/xray_ver_calls"
: >"$XCOUNT_FILE"
cat >"$T/mock_xray_2611" <<EOF_MX1
#!/bin/sh
echo call >>"$XCOUNT_FILE"
echo "Xray 26.11.9 (Xray, Penetrates Everything.)"
EOF_MX1
cat >"$T/mock_xray_2612" <<EOF_MX2
#!/bin/sh
echo call >>"$XCOUNT_FILE"
echo "Xray 26.12.22 (Xray, Penetrates Everything.)"
EOF_MX2
chmod 0755 "$T/mock_xray_2611" "$T/mock_xray_2612"

MR_XRAY_CAPS_CACHE="$T/xray_caps"
MR_XRAY_BIN="$T/mock_xray_2611"
mr_reset_xray_caps_cache
u_vless='vless://b831381d-6324-4d53-ad4f-8cda48b30811@node.example.com:443?encryption=none&security=tls&sni=node.example.com&type=ws&path=%2Fws#VL1'
u_vmess="vmess://$(printf '%s' '{"v":"2","ps":"VM1","add":"node.example.com","port":"443","id":"b831381d-6324-4d53-ad4f-8cda48b30811","aid":"0","scy":"auto","net":"ws","host":"node.example.com","path":"/ws","tls":"tls","sni":"node.example.com"}' | base64 | tr -d '\r\n ')"
u_ss="ss://$(printf 'aes-256-gcm:pw123' | base64 | tr -d '\r\n ')@198.51.100.8:8388#SS1"
r1=$(parse_single_uri "$u_vless" 1)
r2=$(parse_single_uri "$u_vmess" 2)
r3=$(parse_single_uri "$u_ss" 3)
[ "$(wc -l <"$XCOUNT_FILE" | tr -d ' ')" = "1" ] || fail xray_ver_queried_more_than_once
printf '%s\n%s\n%s\n' "$r1" "$r2" "$r3" | grep -qi 'allowInsecure' && fail allow_insecure_emitted_2611
printf '%s\n' "$r1" | grep -q '"vnext"' || fail vless_2611_missing_vnext
printf '%s\n' "$r2" | grep -q '"vnext"' || fail vmess_2611_missing_vnext

: >"$XCOUNT_FILE"
MR_XRAY_BIN="$T/mock_xray_2612"
f1=$(parse_single_uri "$u_vless" 1)
f2=$(parse_single_uri "$u_vmess" 2)
f3=$(parse_single_uri "$u_ss" 3)
[ "$(wc -l <"$XCOUNT_FILE" | tr -d ' ')" = "1" ] || fail xray_ver_2612_queried_more_than_once
printf '%s\n%s\n%s\n' "$f1" "$f2" "$f3" | grep -Eqi 'allowInsecure|"vnext"|"servers"' && fail flat_2612_contains_legacy_fields
echo 'PASS B3 single-query Xray version switch (26.11 vnext vs 26.12 flat) and 0 allowInsecure'

MIX_TXT='https://sub1.example.com/a
vless://b831381d-6324-4d53-ad4f-8cda48b30811@198.51.100.2:443?security=reality#N1
{
  "outbounds": [
    {"tag": "HK-Trojan", "protocol": "trojan", "settings": {"servers": [{"address": "hk.example.com", "port": 443, "password": "sec"}]}},
    {"tag": "direct", "protocol": "freedom", "settings": {}}
  ]
}
unrecognized_plain_line'
SPLIT_OUT=$(printf '%s\n' "$MIX_TXT" | mr_split_sources_awk)
printf '%s\n' "$SPLIT_OUT" | grep -q '^SUB	1	https://sub1.example.com/a$' || fail b4_split_sub
printf '%s\n' "$SPLIT_OUT" | grep -q '^URI	2	vless://' || fail b4_split_uri
printf '%s\n' "$SPLIT_OUT" | grep -q '^JSON	3-8	{' || fail b4_split_json
printf '%s\n' "$SPLIT_OUT" | grep -q '^UNKNOWN	9	unrecognized_plain_line$' || fail b4_split_unknown

JLINE=$(printf '%s\n' "$SPLIT_OUT" | awk -F '\t' '$1 == "JSON" {print $3}')
JPARSED=$(printf '%s\n' "$JLINE" | mr_parse_json_outbounds_awk)
printf '%s\n' "$JPARSED" | grep -q '^NODE	trojan	HK-Trojan	hk.example.com	443	{"tag":"proxy"' || fail b4_json_trojan_node
printf '%s\n' "$JPARSED" | grep -q '^WARN	outbounds\[2\]' || fail b4_json_freedom_warn
BAD_JPARSED=$(printf '%s\n' '{"tag":"no_proto","settings":{}}' | mr_parse_json_outbounds_awk)
printf '%s\n' "$BAD_JPARSED" | grep -q '^ERR	' || fail b4_json_missing_proto_err
echo 'PASS B4 multi-source splitter and pure-awk JSON outbound parser (outbounds array + single + error reporting)'
