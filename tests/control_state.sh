#!/bin/sh
# Linux, dash or BusyBox ash. No router paths are written and no daemon is started.
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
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
