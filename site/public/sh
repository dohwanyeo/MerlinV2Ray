#!/bin/sh
# MerlinV2Ray one-line SSH auto-detector, RSA-2048 signed installer, subscription importer & rollback tool
# Usage on Asuswrt-Merlin / KoolCenter router SSH:
#   curl -4fsSL https://merlinv2ray.com/sh | sh
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://..." --mode gfw
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor

set -e

DL_BASE="${MERLINV2RAY_DL_BASE:-${MERLINV2RAY_BASE_URL:-https://merlinv2ray.com/dl}}"
ACTION="install"
TARGET_VER="latest"
IS_ROLLBACK="0"
SUB_URL=""
NODE_URI=""
PROXY_MODE=""

log() {
	printf '[MerlinV2Ray] %s\n' "$*"
}

MR_OPT_REPORT="0"
MR_OPT_NO_REPORT="0"
MR_FAIL_STEP_CODE="INSTALL_ABORT"
MR_FAIL_REASON_RAW=""

mr_step_self_help() {
	case "$1" in
		JFFS_SPACE_LOW) printf '%s\n' "请清理 /jffs 分区冗余日志或旧残留包，确保剩余空间不少于 15 MiB 后重试。" ;;
		PLATFORM_ABI_MISMATCH) printf '%s\n' "请对照路由器 CPU 架构与内核版本选择匹配的七平台离线安装包。" ;;
		NO_KOOLSHARE_ENV) printf '%s\n' "请确认路由器已刷入带 /koolshare 软件中心与 skipd 的改版固件。" ;;
		SIGNATURE_OR_SHA_FAIL) printf '%s\n' "请核对下载源连通性与离线包 SHA-256 摘要完整性后重试。" ;;
		*) printf '%s\n' "可在路由器 SSH 运行 --doctor 查看脱敏自检状态。" ;;
	esac
}

mr_sanitize_err_norm() {
	printf '%s' "$1" | tr '\r\n\t"\\' '     ' | sed -E \
		-e 's#(vmess|vless|ss|trojan|hysteria2?)://[^ ]+#<URI>#gi' \
		-e 's#Bearer[[:space:]]+[A-Za-z0-9._~+/=-]+#<TOKEN>#gi' \
		-e 's#[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}#<UUID>#g' \
		-e 's#https?://[^ ]+#<URL>#gi' \
		-e 's#([0-9]{1,3}\.){3}[0-9]{1,3}#<IPV4>#g' \
		-e 's#([0-9a-fA-F]{0,4}:){2,}[0-9a-fA-F:]+#<IPV6>#g' \
		-e 's#[A-Za-z0-9._-]+\.(com|net|org|io|ai|now|dev|top|xyz|cn|uk|jp|de|us|info|biz|me|sh|app|store|cloud|edu|gov)#<DOMAIN>#gi' \
		| cut -c1-150
}

mr_maybe_report_failure() {
	mr_sc="$1"
	mr_ec="$2"
	mr_raw="$3"
	mr_ver="$4"
	mr_plat="$5"
	[ "${MR_OPT_NO_REPORT:-0}" = "1" ] && return 0
	[ -n "${V2RAY_DOMAIN:-}" ] && return 0
	[ "${MR_NONINTERACTIVE:-0}" = "1" ] && return 0
	if [ "${MV2R_NO_REPORT:-0}" = "1" ] && [ "${MR_OPT_REPORT:-0}" != "1" ]; then
		return 0
	fi

	if [ -n "${MR_TEST_TTY_IN:-}" ] && [ -n "${MR_TEST_TTY_OUT:-}" ]; then
		[ "${MR_TEST_ISATTY:-1}" = "1" ] || return 0
		mr_tty_in="${MR_TEST_TTY_IN}"
		mr_tty_out="${MR_TEST_TTY_OUT}"
	else
		[ -t 0 ] && [ -t 1 ] || return 0
		( : </dev/tty ) 2>/dev/null && ( : >/dev/tty ) 2>/dev/null || return 0
		mr_tty_in="/dev/tty"
		mr_tty_out="/dev/tty"
	fi

	mr_arch_now=$(uname -m 2>/dev/null || echo unknown)
	[ -n "$mr_plat" ] || mr_plat="router"
	[ -n "$mr_ver" ] || mr_ver="1.0.15"
	mr_norm=$(mr_sanitize_err_norm "$mr_raw")
	[ -n "$mr_norm" ] || mr_norm="ERR_INSTALL_ABORT"

	mr_payload=$(printf '{"schema_version":"1.0","project":"merlinv2ray","version":"%s","platform_or_distro":"%s","arch":"%s","step_code":"%s","error_class":"%s","error_line_normalized":"%s"}' \
		"$mr_ver" "$mr_plat" "$mr_arch_now" "$mr_sc" "$mr_ec" "$mr_norm")

	{
		printf '\n[本地自救提示] %s\n' "$(mr_step_self_help "$mr_sc")"
		printf '[待上报 8 字段脱敏 JSON 原文]\n%s\n' "$mr_payload"
		printf '是否匿名上报上述 8 字段错误码以协助改进兼容性？(默认 N) [y/N]: '
	} >>"$mr_tty_out" 2>/dev/null || return 0

	mr_tmo="${MR_REPORT_TIMEOUT_SEC:-20}"
	mr_ans="N"
	if ( printf '\n' | read -r -t 1 _mr_p ) 2>/dev/null; then
		IFS= read -r -t "$mr_tmo" mr_ans <"$mr_tty_in" 2>/dev/null || mr_ans="N"
	elif command -v timeout >/dev/null 2>&1; then
		mr_ans=$(timeout "$mr_tmo" sh -c 'IFS= read -r a && printf "%s" "$a"' <"$mr_tty_in" 2>/dev/null || printf 'N')
	else
		IFS= read -r mr_ans <"$mr_tty_in" 2>/dev/null || mr_ans="N"
	fi
	case "$mr_ans" in
		y|Y)
			mr_ep="${MERLINV2RAY_REPORT_URL:-https://merlinv2ray.com/api/report}"
			if command -v curl >/dev/null 2>&1; then
				curl -4fsSL --connect-timeout 4 --max-time 5 -X POST \
					-H "Content-Type: application/json" \
					--data-binary "$mr_payload" \
					"$mr_ep" >/dev/null 2>&1 || true
			fi
			;;
	esac
	return 0
}

die() {
	printf '[MerlinV2Ray][ERROR] %s\n' "$*" >&2
	mr_maybe_report_failure "${MR_FAIL_STEP_CODE:-SSH_INSTALL_ABORT}" "SSH_INSTALL_ERROR" "$*" "$(current_ua_version 2>/dev/null || echo 1.0.15)" "${PLAT:-router}"
	exit 1
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--install) ACTION="install"; IS_ROLLBACK="0"; shift ;;
		--rollback)
			[ "$#" -ge 2 ] || die "缺少目标版本号参数（示例：--rollback 1.0.1）"
			ACTION="install"
			IS_ROLLBACK="1"
			TARGET_VER="${2#v}"
			shift 2
			;;
		--version)
			[ "$#" -ge 2 ] || die "缺少目标版本号参数"
			ACTION="install"
			IS_ROLLBACK="0"
			TARGET_VER="${2#v}"
			shift 2
			;;
		--sub)
			[ "$#" -ge 2 ] || die "缺少订阅地址参数"
			SUB_URL="$2"
			shift 2
			;;
		--uri)
			[ "$#" -ge 2 ] || die "缺少节点链接参数"
			NODE_URI="$2"
			shift 2
			;;
		--mode)
			[ "$#" -ge 2 ] || die "缺少分流模式参数（gfw | chn | global）"
			PROXY_MODE="$2"
			shift 2
			;;
		--report) MR_OPT_REPORT="1"; shift ;;
		--no-report) MR_OPT_NO_REPORT="1"; shift ;;
		--doctor|--status) ACTION="doctor"; shift ;;
		--uninstall) ACTION="uninstall"; shift ;;
		*) die "未知参数：$1" ;;
	esac
done

detect_router_platform() {
	[ -d /koolshare ] && [ -x /usr/bin/skipd ] || die "当前路由器未检测到 KoolCenter / KoolShare 软件中心环境（缺少 /koolshare 或 /usr/bin/skipd）。"

	ODMPID=$(nvram get odmpid 2>/dev/null || true)
	PRODUCTID=$(nvram get productid 2>/dev/null || true)
	MODEL="${ODMPID:-$PRODUCTID}"
	UNAME_M=$(uname -m 2>/dev/null || true)
	KVER=$(uname -r 2>/dev/null | awk -F '.' '{print $1"."$2}')
	SC_PLAT=""
	if [ -x /koolshare/bin/sc-endpoint ]; then
		SC_PLAT=$(/koolshare/bin/sc-endpoint platform 2>/dev/null || true)
	fi

	case "$SC_PLAT" in
		mtksoft)   PLAT="mtk"; return 0 ;;
		qcasoft)   PLAT="qca"; return 0 ;;
		ipq32soft) PLAT="ipq32"; return 0 ;;
		ipq64soft) PLAT="ipq64"; return 0 ;;
	esac

	case "${KVER}:${UNAME_M}" in
		2.6:armv7l) PLAT="arm" ;;
		4.1:aarch64|4.19:aarch64) PLAT="hnd_v8" ;;
		4.1:armv7l|4.19:armv7l)   PLAT="hnd" ;;
		4.4:armv7l)               PLAT="qca" ;;
		5.4:armv7l)               PLAT="ipq32" ;;
		5.4:aarch64)
			case "$MODEL" in
				*BE6500*|*6500*|IPQ*|ipq*) PLAT="ipq64" ;;
				*) PLAT="mtk" ;;
			esac
			;;
		*)
			die "暂不支持当前架构与内核组合（MODEL=${MODEL}, ARCH=${UNAME_M}, KERNEL=${KVER}）。"
			;;
	esac
}

current_ua_version() {
	uav=""
	if [ -r /koolshare/merlinray/version ]; then
		uav=$(sed -n '1p' /koolshare/merlinray/version 2>/dev/null | tr -d '\r\n ')
	fi
	[ -n "$uav" ] || uav=$(dbus get mr_version 2>/dev/null | tr -d '\r\n ' || true)
	[ -n "$uav" ] || uav="1.0.15"
	printf '%s\n' "$uav"
}

cmp_dotted_ver() {
	awk -v a="$1" -v b="$2" '
	BEGIN {
		if (a !~ /^[0-9]+(\.[0-9]+)*$/ || b !~ /^[0-9]+(\.[0-9]+)*$/) { print "invalid"; exit 0 }
		na = split(a, pa, "."); nb = split(b, pb, ".")
		n = (na > nb ? na : nb)
		for (i = 1; i <= n; i++) {
			va = (i <= na ? pa[i] + 0 : 0)
			vb = (i <= nb ? pb[i] + 0 : 0)
			if (va > vb) { print "1"; exit 0 }
			if (va < vb) { print "-1"; exit 0 }
		}
		print "0"
	}'
}

pinned_legacy_manifest_sha() {
	case "$1" in
		1.0.0)  printf '%s\n' "ade4e65deff822e19031e346c7630ae4e0125a5d68e4571f076986deafd9214c" ;;
		1.0.1)  printf '%s\n' "03b3b87d8e90ee95a0261e7aad838464b547549e3b96501bc1308aa058970225" ;;
		1.0.2)  printf '%s\n' "e7de84c1139e48662252d2b54f4cc661522a18cf4be0d1082a5c1486552df82b" ;;
		1.0.3)  printf '%s\n' "b2280b7b8e968a0f839f9cf33cdf2df1443498b37b784b1469fe4e41e5932cf0" ;;
		1.0.4)  printf '%s\n' "4e3db61be68fdc34199b76ce1d424f50ef8c18d61592551888d0167e49adbd61" ;;
		1.0.5)  printf '%s\n' "de5e3ef9a8bc3a257355eeb4f99756e142f2fd8d35e6d5cbe6533b02329e748e" ;;
		1.0.6)  printf '%s\n' "e5f19c014ab60d0274c042b9ccee1976f91d87029579ab153c536dcb6592b2ea" ;;
		1.0.7)  printf '%s\n' "3d4c4693e5f23f961d646c5bcc95ec2f5b1b45c8c576a578127afae27b8a5251" ;;
		1.0.8)  printf '%s\n' "3ba9f891c82251cd424715357f10bbb3de70eed50d4e09058fa588c570ddb083" ;;
		1.0.9)  printf '%s\n' "332c9913a5e03d9a93e6498e2e04e13bef75211e51a49f59e279f1df0d24b420" ;;
		1.0.10) printf '%s\n' "7587d8b2bc437957e3910caa8af8f16e9627c889bc92ab511c163cd1aad7f95c" ;;
		1.0.11) printf '%s\n' "449f36bc6264f0adcd32b57e739467fab31ad0e89fc2a53433e00fddcae5e843" ;;
		1.0.12) printf '%s\n' "26155d2494e439501a4828c42a9ac2f0e2e509d9e52824c1d0d3f4725aeccc0d" ;;
		1.0.13) printf '%s\n' "cd9b48a0ea9c6af331b98922c7711087b3ece24d88f33cb955192c5c20625702" ;;
		*)      printf '%s\n' "" ;;
	esac
}

# A3: Manifest & signature fetches strictly use CA-verified curl (zero wget fallback)
fetch_manifest() {
	url="$1"
	dest="$2"
	ua_v=$(current_ua_version)
	curl_bin=$(command -v curl 2>/dev/null || true)
	[ -z "$curl_bin" ] && [ -x /usr/sbin/curl ] && curl_bin="/usr/sbin/curl"
	[ -z "$curl_bin" ] && [ -x /koolshare/bin/curl ] && curl_bin="/koolshare/bin/curl"
	[ -n "$curl_bin" ] || return 1
	set -- -4fsSL --connect-timeout 10 --max-time 60 -A "MerlinV2Ray/${ua_v}"
	for ca in /etc/ssl/certs/ca-certificates.crt /rom/etc/ssl/certs/ca-certificates.crt; do
		if [ -s "$ca" ]; then
			set -- "$@" --cacert "$ca"
			break
		fi
	done
	"$curl_bin" "$@" -o "$dest" "$url" 2>/dev/null && return 0
	return 1
}

fetch_file() {
	url="$1"
	dest="$2"
	ua_v=$(current_ua_version)
	if command -v curl >/dev/null 2>&1; then
		set -- -4fsSL --connect-timeout 10 --max-time 60 -A "MerlinV2Ray/${ua_v}"
		for ca in /etc/ssl/certs/ca-certificates.crt /rom/etc/ssl/certs/ca-certificates.crt; do
			if [ -s "$ca" ]; then
				set -- "$@" --cacert "$ca"
				break
			fi
		done
		curl "$@" -o "$dest" "$url" 2>/dev/null && return 0
	fi
	if command -v wget >/dev/null 2>&1; then
		wget -q -T 45 -U "MerlinV2Ray/${ua_v}" -O "$dest" "$url" 2>/dev/null && return 0
	fi
	return 1
}

write_release_pubkey() {
	cat >"$1" <<'EOF_PUB'
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwX2hIOAt+41sYpqTU7cB
vefhdGk6IfUBVLZ14ewL0Vc8C+8rQAZwQA9QXwWSsQZB1uV+lSP7ruHyjJFg5j7J
impQJYEuGUMK/SaERvvWismz9lDm/4HmPx9M9jYgR+Cffi4zKTW0DuiFKiji7yqZ
4U/U1qUGNwjs6R6usU+S3FQ2edWwhkzlXqSXgMI3uptXuT/gWepVS7qqPHdwG9oi
UnNyT6RRUslKZRUXkNSna22R3zaJnENA5UhswHobZSi4r6KJ8+3otPGQSAr4ajLE
3AuO5yqgzV4DPRGWek7mvF+Ny6Qd+enrk8J6S76k0d3iyCeC/iOVFWO8WnRa2pNg
QwIDAQAB
-----END PUBLIC KEY-----
EOF_PUB
}

decode_b64_sh() {
	awk '{
		gsub(/[ \t\r\n]/, "", $0)
		gsub(/-/, "+", $0)
		gsub(/_/, "/", $0)
		rem = length($0) % 4
		if (rem == 2) $0 = $0 "=="
		else if (rem == 3) $0 = $0 "="
		print $0
	}' | {
		if base64 -d >/dev/null 2>&1 </dev/null; then
			base64 -d 2>/dev/null
		elif openssl enc -d -base64 >/dev/null 2>&1 </dev/null; then
			openssl enc -d -base64 -A 2>/dev/null
		else
			base64 -D 2>/dev/null
		fi
	}
}

verify_release_signature() {
	vrs_data="$1"
	vrs_sig_url="$2"
	vrs_ver="$3"
	vrs_is_rb="$4"
	vrs_work="$5"
	vrs_label="${6:-sha256sum.txt}"

	vrs_pinned=""
	if [ "$vrs_is_rb" = "1" ]; then
		vrs_pinned=$(pinned_legacy_manifest_sha "$vrs_ver")
	fi
	if [ -n "$vrs_pinned" ]; then
		vrs_act_sha=$(calc_sha256 "$vrs_data")
		[ "$vrs_act_sha" = "$vrs_pinned" ] || \
			die "历史版本 v${vrs_ver} 的 ${vrs_label} SHA-256 与内置固定常量不匹配（期望 ${vrs_pinned}，实际 ${vrs_act_sha}），已拒绝回滚"
		log "历史版本 v${vrs_ver}（签名启用前发布）${vrs_label} 已通过内置固定 SHA-256 常量核验（${vrs_act_sha}）"
		return 0
	fi

	vrs_sig_b64="${vrs_work}/${vrs_label}.sig"
	vrs_sig_bin="${vrs_work}/${vrs_label}.sig.bin"
	vrs_pub="${vrs_work}/release-pubkey.pem"
	if [ -s "${MERLINV2RAY_PUBKEY_OVERRIDE:-}" ]; then
		cp -f "$MERLINV2RAY_PUBKEY_OVERRIDE" "$vrs_pub"
	else
		write_release_pubkey "$vrs_pub"
	fi

	if ! fetch_manifest "$vrs_sig_url" "$vrs_sig_b64" || [ ! -s "$vrs_sig_b64" ]; then
		die "无法经 CA 校验的 curl 获取官方数字签名 ${vrs_sig_url}，已拒绝信任未签名的校验清单"
	fi

	osl_bin=$(command -v openssl 2>/dev/null || true)
	[ -z "$osl_bin" ] && [ -x /usr/sbin/openssl ] && osl_bin="/usr/sbin/openssl"
	[ -z "$osl_bin" ] && [ -x /usr/bin/openssl ] && osl_bin="/usr/bin/openssl"
	[ -z "$osl_bin" ] && [ -x /koolshare/bin/openssl ] && osl_bin="/koolshare/bin/openssl"
	[ -n "$osl_bin" ] || die "路由器缺少 openssl 工具，无法核验安装包数字签名"

	decode_b64_sh <"$vrs_sig_b64" >"$vrs_sig_bin" || die "数字签名文件解码失败"
	[ -s "$vrs_sig_bin" ] || die "数字签名文件为空"
	"$osl_bin" dgst -sha256 -verify "$vrs_pub" -signature "$vrs_sig_bin" "$vrs_data" >/dev/null 2>&1 || \
		die "${vrs_label} RSA-2048 官方数字签名校验未通过，校验清单疑似被篡改，已中止安装"
	log "${vrs_label} RSA-2048 官方数字签名校验通过"
}

calc_sha256() {
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum "$@" | awk '{print $1}'
	elif command -v openssl >/dev/null 2>&1; then
		openssl dgst -sha256 "$@" | awk '{print $NF}'
	else
		die "路由器缺少 sha256sum 与 openssl，无法校验安装包完整性。"
	fi
}

is_elf_binary() {
	b="$1"
	[ -r "$b" ] || return 1
	if command -v od >/dev/null 2>&1; then
		m=$(dd if="$b" bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
		[ "$m" = "7f454c46" ] && return 0
		return 1
	fi
	head -c 4 "$b" 2>/dev/null | grep -q "ELF"
}

tcp_port_up() {
	port="$1"
	hex=$(printf '%04X' "$port" 2>/dev/null)
	for pf in /proc/net/tcp /proc/net/tcp6; do
		if [ -r "$pf" ]; then
			awk -v p=":${hex}" 'NR > 1 && toupper($2) ~ (p "$") && toupper($4) == "0A" {found=1; exit} END {exit(found ? 0 : 1)}' "$pf" 2>/dev/null && return 0
		fi
	done
	netstat -tln 2>/dev/null | grep -Eq "[:.]${port}[ \t]" && return 0
	return 1
}

udp_port_up() {
	port="$1"
	hex=$(printf '%04X' "$port" 2>/dev/null)
	for pf in /proc/net/udp /proc/net/udp6; do
		if [ -r "$pf" ]; then
			awk -v p=":${hex}" 'NR > 1 && toupper($2) ~ (p "$") {found=1; exit} END {exit(found ? 0 : 1)}' "$pf" 2>/dev/null && return 0
		fi
	done
	netstat -uln 2>/dev/null | grep -Eq "[:.]${port}[ \t]" && return 0
	return 1
}

run_short_timeout() {
	if command -v timeout >/dev/null 2>&1 && timeout 1 true >/dev/null 2>&1; then
		timeout 3 "$@"
		return $?
	fi
	"$@"
}

v6only_inodes_sh() {
	ss_bin=$(command -v ss 2>/dev/null || true)
	[ -z "$ss_bin" ] && [ -x /usr/sbin/ss ] && ss_bin="/usr/sbin/ss"
	[ -z "$ss_bin" ] && [ -x /sbin/ss ] && ss_bin="/sbin/ss"
	[ -z "$ss_bin" ] && [ -x /bin/ss ] && ss_bin="/bin/ss"
	[ -z "$ss_bin" ] && [ -x /usr/bin/ss ] && ss_bin="/usr/bin/ss"
	[ -n "$ss_bin" ] || return 1
	ss_rc=0
	ss_out=$("$ss_bin" -ulne 2>/dev/null) || ss_rc=$?
	[ "$ss_rc" -eq 0 ] || return 1
	printf '%s\n' "$ss_out" | grep -q 'ino:[0-9]' || return 1
	printf '%s\n' "$ss_out" | awk '
	/ino:[0-9]+/ && /v6only:1/ {
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^ino:[0-9]+$/) {
				sub(/^ino:/, "", $i)
				printf "%s ", $i
			}
		}
	}'
	return 0
}

v6wild_covers_ipv4_sh() {
	vw_port="$1"
	vw_host="${2:-127.0.0.1}"
	vw_hex=$(printf '%04X' "$vw_port" 2>/dev/null || true)
	[ -n "$vw_hex" ] || { printf '0\n'; return 0; }
	if [ -r /proc/net/udp ]; then
		if awk -v p=":${vw_hex}" 'NR > 1 && toupper($2) == ("00000000" p) {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp 2>/dev/null; then
			printf '0\n'
			return 0
		fi
		if awk -v h="$vw_host" -v p=":${vw_hex}" '
		BEGIN {
			n = split(h, o, ".")
			hle = (n == 4) ? sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0) : ""
			hbe = (n == 4) ? sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0) : ""
		}
		NR > 1 {
			u = toupper($2)
			if (hle != "" && (u == (hle p) || u == (hbe p))) { found=1; exit }
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp 2>/dev/null; then
			printf '0\n'
			return 0
		fi
	fi
	if command -v dig >/dev/null 2>&1; then
		vw_out=$(run_short_timeout dig +time=1 +tries=1 -p "$vw_port" "@${vw_host}" "www.qq.com" A 2>&1 || true)
		if printf '%s\n' "$vw_out" | grep -Eqi 'connection refused'; then
			printf '0\n'
			return 0
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi '(status:|connection timed out)'; then
			printf '1\n'
			return 0
		fi
	fi
	if command -v nslookup >/dev/null 2>&1; then
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			vw_out=$(run_short_timeout nslookup "www.qq.com" "${vw_host}:${vw_port}" 2>&1 || true)
		else
			vw_out=$(run_short_timeout nslookup "-port=${vw_port}" -timeout=1 -retry=1 "www.qq.com" "$vw_host" 2>&1 || true)
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi 'connection refused'; then
			printf '0\n'
			return 0
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi '(^Server:|timed out|can'\''t resolve|can'\''t find|SERVFAIL|NXDOMAIN|REFUSED)'; then
			printf '1\n'
			return 0
		fi
	fi
	printf '0\n'
}

udp_host_port_up() {
	uh_host="$1"
	uh_port="$2"
	hex=$(printf '%04X' "$uh_port" 2>/dev/null)
	if [ -r /proc/net/udp ]; then
		awk -v h="$uh_host" -v p=":${hex}" '
		BEGIN {
			n = split(h, o, ".")
			if (n == 4) {
				hle = sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0)
				hbe = sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0)
			} else { hle = ""; hbe = "" }
		}
		NR > 1 {
			u = toupper($2)
			if (u == ("00000000" p) || (hle != "" && (u == (hle p) || u == (hbe p)))) {
				found=1; exit
			}
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp 2>/dev/null && return 0
	fi
	if [ -r /proc/net/udp6 ]; then
		awk -v h="$uh_host" -v p=":${hex}" '
		BEGIN {
			n = split(h, o, ".")
			if (n == 4) {
				hle = sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0)
				hbe = sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0)
			} else { hle = ""; hbe = "" }
		}
		NR > 1 {
			u = toupper($2)
			if (hle != "" && (u == ("0000000000000000FFFF0000" hle p) || u == ("00000000000000000000FFFF" hbe p))) {
				found=1; exit
			}
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null && return 0
		if awk -v p=":${hex}" 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6o_list=$(v6only_inodes_sh 2>/dev/null || true)
			if awk -v p=":${hex}" -v v6o=" ${v6o_list} " '
				NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {
					if (index(v6o, " " $10 " ") == 0) { found=1; exit }
				}
				END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null; then
				def_v6o="0"
				if [ -r /proc/sys/net/ipv6/bindv6only ]; then
					[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
				fi
				if [ "$def_v6o" != "1" ] && [ "$(v6wild_covers_ipv4_sh "$uh_port" "$uh_host" | tr -d '\r\n ')" = "1" ]; then
					return 0
				fi
			fi
		fi
	fi
	if [ ! -r /proc/net/udp ]; then
		netstat -uln 2>/dev/null | grep -Eq "(0\.0\.0\.0|${uh_host})[:.]${uh_port}[ \t]" && return 0
	fi
	return 1
}

fresh_nonce() {
	n_hex=""
	if [ -r /dev/urandom ] && command -v od >/dev/null 2>&1; then
		n_hex=$(dd if=/dev/urandom bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
	fi
	[ -n "$n_hex" ] || n_hex="$$$(date +%S 2>/dev/null || echo 0)"
	printf '%s\n' "$n_hex"
}

read_pidfile_alive() {
	pf="$1"
	expected="$2"
	[ -f "$pf" ] || return 1
	p=$(sed -n '1p' "$pf" 2>/dev/null | tr -d '\r\n ')
	case "$p" in ''|*[!0-9]*) return 1 ;; esac
	kill -0 "$p" 2>/dev/null || return 1
	if [ -r "/proc/$p/stat" ]; then
		st=$(sed 's/^.*)//' "/proc/$p/stat" 2>/dev/null | awk '{print $1}')
		[ "$st" = "Z" ] && return 1
	fi
	if [ -n "$expected" ] && [ -r "/proc/$p/cmdline" ]; then
		cmd=$(tr '\000' ' ' <"/proc/$p/cmdline" 2>/dev/null || true)
		if [ -n "$cmd" ]; then
			case "$cmd" in
				*"$expected"*|*"/merlinray/bin/"*) ;;
				*) return 1 ;;
			esac
		fi
	fi
	printf '%s\n' "$p"
}

# Pure POSIX awk multi-line JSON parser & key-sorted canonical serializer (zero python3)
json_canon_awk_sh() {
	jca_mode="$1"
	shift
	awk -v MODE="$jca_mode" '
	function skip_ws(   c) {
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (c == " " || c == "\t" || c == "\r" || c == "\n") POS++
			else break
		}
	}
	function parse_str(   start, c, esc) {
		if (substr(SRC, POS, 1) != "\"") { ERR = 1; return "" }
		start = POS; POS++; esc = 0
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (esc) { esc = 0; POS++ }
			else if (c == "\\") { esc = 1; POS++ }
			else if (c == "\"") { POS++; return substr(SRC, start, POS - start) }
			else POS++
		}
		ERR = 1; return ""
	}
	function parse_prim(   start, c, tok) {
		start = POS
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (c == "," || c == "}" || c == "]" || c == " " || c == "\t" || c == "\r" || c == "\n") break
			POS++
		}
		tok = substr(SRC, start, POS - start)
		if (tok == "true" || tok == "false" || tok == "null" || tok ~ /^-?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$/) return tok
		ERR = 1; return ""
	}
	function parse_arr(depth, is_outbounds,   out, first, elem) {
		POS++; skip_ws()
		if (substr(SRC, POS, 1) == "]") { POS++; return "[]" }
		out = "["; first = 1
		while (POS <= LEN && !ERR) {
			LAST_OBJ_TAG = ""
			elem = parse_val(depth + 1, 0)
			if (ERR) return ""
			if (is_outbounds && PROXY_FOUND == "" && LAST_OBJ_TAG == "\"proxy\"") PROXY_FOUND = elem
			out = out (first ? "" : ",") elem
			first = 0; skip_ws()
			if (substr(SRC, POS, 1) == ",") { POS++; skip_ws() }
			else if (substr(SRC, POS, 1) == "]") { POS++; return out "]" }
			else { ERR = 1; return "" }
		}
		ERR = 1; return ""
	}
	function parse_obj(depth,   id, cnt, k, v, my_tag, i, j, tk, tv, out) {
		POS++; skip_ws()
		if (substr(SRC, POS, 1) == "}") { POS++; LAST_OBJ_TAG = ""; return "{}" }
		OBJ_SEQ++; id = OBJ_SEQ; cnt = 0; my_tag = ""
		while (POS <= LEN && !ERR) {
			skip_ws(); k = parse_str(); if (ERR) return ""
			skip_ws(); if (substr(SRC, POS, 1) != ":") { ERR = 1; return "" }
			POS++; skip_ws()
			v = parse_val(depth + 1, (depth == 0 && k == "\"outbounds\"") ? 1 : 0)
			if (ERR) return ""
			if (k == "\"tag\"") my_tag = v
			if (k != "\"useSystemCA\"") { cnt++; OK[id, cnt] = k; OV[id, cnt] = v }
			skip_ws()
			if (substr(SRC, POS, 1) == ",") { POS++; skip_ws() }
			else if (substr(SRC, POS, 1) == "}") {
				POS++
				for (i = 2; i <= cnt; i++) {
					tk = OK[id, i]; tv = OV[id, i]; j = i - 1
					while (j >= 1 && OK[id, j] > tk) { OK[id, j + 1] = OK[id, j]; OV[id, j + 1] = OV[id, j]; j-- }
					OK[id, j + 1] = tk; OV[id, j + 1] = tv
				}
				out = "{"
				for (i = 1; i <= cnt; i++) {
					out = out (i > 1 ? "," : "") OK[id, i] ":" OV[id, i]
					delete OK[id, i]; delete OV[id, i]
				}
				LAST_OBJ_TAG = my_tag
				return out "}"
			} else { ERR = 1; return "" }
		}
		ERR = 1; return ""
	}
	function parse_val(depth, is_outbounds,   c) {
		skip_ws()
		if (POS > LEN) { ERR = 1; return "" }
		c = substr(SRC, POS, 1)
		if (c == "{") return parse_obj(depth)
		if (c == "[") return parse_arr(depth, is_outbounds)
		if (c == "\"") return parse_str()
		return parse_prim()
	}
	BEGIN { SRC = ""; ERR = 0; OBJ_SEQ = 0; PROXY_FOUND = "" }
	{ SRC = SRC (NR > 1 ? "\n" : "") $0 }
	END {
		LEN = length(SRC); POS = 1
		res = parse_val(0, 0); skip_ws()
		if (ERR || POS <= LEN) exit 1
		if (MODE == "extract_proxy") {
			if (PROXY_FOUND == "") exit 1
			printf "%s", PROXY_FOUND; exit 0
		}
		printf "%s", res; exit 0
	}' "$@" 2>/dev/null
}

parse_nslookup_answer() {
	pna_out="$1"
	pna_host="$2"
	pna_port="$3"
	pna_rc="$4"
	if printf '%s\n' "$pna_out" | grep -Eqi '(invalid option|unrecognized option|unknown option|illegal option|^usage:)'; then
		printf 'unverified\n'
		return 0
	fi
	printf '%s\n' "$pna_out" | awk -v h="$pna_host" -v p="$pna_port" -v rc="$pna_rc" '
	BEGIN { saw_srv=0; port_ok=(p == "53" ? 1 : 0); in_ans=0; saw_ip=0 }
	/^Server:[ \t]*/ { saw_srv=1 }
	!in_ans && (index($0, h ":" p) > 0 || index($0, h "#" p) > 0) { port_ok=1 }
	/^Name:[ \t]*/ { in_ans=1; next }
	in_ans && /^Address([ \t]+[0-9]+)?[ \t]*:[ \t]*/ {
		line = $0
		sub(/^Address([ \t]+[0-9]+)?[ \t]*:[ \t]*/, "", line)
		sub(/[ \t\r\n].*$/, "", line)
		if (line ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && line != "0.0.0.0") {
			n = split(line, oct, ".")
			if (n == 4 && oct[1]+0 <= 255 && oct[2]+0 <= 255 && oct[3]+0 <= 255 && oct[4]+0 <= 255) {
				saw_ip=1
			}
		} else if (line ~ /^[0-9a-fA-F:]+$/ && index(line, ":") > 0 && line != "::" && line != h ":" p) {
			saw_ip=1
		}
	}
	END {
		if (rc + 0 != 0) print "0"
		else if (!saw_srv || !port_ok) print "unverified"
		else if (saw_ip) print "1"
		else print "0"
	}'
}

dns_probe_host_port() {
	dp_host="$1"
	dp_port="$2"
	dp_qname="$3"
	LAST_DNS_PROBE="unverified"
	if command -v dig >/dev/null 2>&1; then
		dp_ans=$(run_short_timeout dig +time=2 +tries=1 +short -p "$dp_port" "@${dp_host}" "$dp_qname" A 2>/dev/null || true)
		if printf '%s\n' "$dp_ans" | awk '
			/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $0 != "0.0.0.0" { ok=1 }
			/^[0-9a-fA-F:]+$/ && index($0, ":") > 0 && $0 != "::" { ok=1 }
			END { exit(ok ? 0 : 1) }'; then
			LAST_DNS_PROBE="1"
		else
			LAST_DNS_PROBE="0"
		fi
		return 0
	fi
	if command -v nslookup >/dev/null 2>&1; then
		dp_rc=0
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			if nslookup --help 2>&1 | grep -Fq -- '-type='; then
				dp_out=$(run_short_timeout nslookup -type=a "$dp_qname" "${dp_host}:${dp_port}" 2>&1) || dp_rc=$?
			else
				dp_out=$(run_short_timeout nslookup "$dp_qname" "${dp_host}:${dp_port}" 2>&1) || dp_rc=$?
			fi
		else
			dp_out=$(run_short_timeout nslookup "-port=${dp_port}" -timeout=2 -retry=1 "$dp_qname" "$dp_host" 2>&1) || dp_rc=$?
		fi
		LAST_DNS_PROBE=$(parse_nslookup_answer "$dp_out" "$dp_host" "$dp_port" "$dp_rc" | tr -d '\r\n ')
		[ -z "$LAST_DNS_PROBE" ] && LAST_DNS_PROBE="unverified"
		return 0
	fi
	LAST_DNS_PROBE="unverified"
	return 0
}

# Pure BusyBox/POSIX SOCKS5 TCP DNS probe (127.0.0.1:socks_port -> target_ip:target_port for www.google.com A).
# Uses lockstep FIFO + nc + dd + od + awk (zero python3) so both real Xray and offline test harnesses work identically.
socks5_tcp_dns_probe_sh() {
	s5_socks_port="$1"
	s5_up_ip="$2"
	s5_up_port="$3"
	s5_bb=""
	if command -v busybox >/dev/null 2>&1; then
		s5_bb_apps=$(busybox --list 2>/dev/null || true)
		if printf '%s\n' "$s5_bb_apps" | grep -qx 'nc' &&
		   printf '%s\n' "$s5_bb_apps" | grep -qx 'mkfifo' &&
		   printf '%s\n' "$s5_bb_apps" | grep -qx 'dd' &&
		   printf '%s\n' "$s5_bb_apps" | grep -qx 'od'; then
			s5_bb="busybox"
		fi
	fi
	if [ -z "$s5_bb" ]; then
		for s5_t in nc mkfifo dd od; do
			s5_tp=$(command -v "$s5_t" 2>/dev/null || true)
			if [ -z "$s5_tp" ] || [ ! -x "$s5_tp" ]; then
				printf 'unverified\n'
				return 0
			fi
		done
	fi
	s5_req_oct=$(awk -v ip="$s5_up_ip" -v port="$s5_up_port" -v seed="$$" '
	BEGIN {
		n = split(ip, o, ".")
		if (n != 4) exit 1
		p = port + 0
		if (p < 1 || p > 65535) exit 1
		tx1 = (seed % 251) + 1
		tx2 = ((seed / 7) % 251) + 1
		# CONNECT: 05 01 00 01 <4B IP> <2B port>
		conn = sprintf("\\005\\001\\000\\001\\%03o\\%03o\\%03o\\%03o\\%03o\\%03o", o[1]+0, o[2]+0, o[3]+0, o[4]+0, int(p/256), p%256)
		# TCP DNS query for www.google.com IN A (32 bytes body, 2-byte length 0x0020):
		# Header (12B): tx1 tx2 01 00 00 01 00 00 00 00 00 00
		# QNAME (16B): 03 "www" 06 "google" 03 "com" 00
		# QTYPE/QCLASS (4B): 00 01 00 01
		dns = sprintf("\\000\\040\\%03o\\%03o\\001\\000\\000\\001\\000\\000\\000\\000\\000\\000\\003www\\006google\\003com\\000\\000\\001\\000\\001", tx1, tx2)
		tx_hex = sprintf("%02x%02x", tx1, tx2)
		printf "%s|%s|%s\n", conn, dns, tx_hex
	}' 2>/dev/null || true)
	[ -n "$s5_req_oct" ] || { printf '0\n'; return 0; }
	s5_conn_oct=${s5_req_oct%%|*}
	s5_rest=${s5_req_oct#*|}
	s5_dns_oct=${s5_rest%%|*}
	s5_tx_hex=${s5_rest#*|}

	s5_dir="/tmp/.mr_s5.$$"
	rm -rf "$s5_dir" >/dev/null 2>&1 || true
	mkdir -p "$s5_dir" || { printf 'unverified\n'; return 0; }
	if [ -n "$s5_bb" ]; then
		busybox mkfifo "$s5_dir/in" "$s5_dir/out" 2>/dev/null || { rm -rf "$s5_dir"; printf 'unverified\n'; return 0; }
	else
		mkfifo "$s5_dir/in" "$s5_dir/out" 2>/dev/null || { rm -rf "$s5_dir"; printf 'unverified\n'; return 0; }
	fi

	s5_res=$(
		(
			if [ -n "$s5_bb" ]; then
				run_short_timeout busybox nc 127.0.0.1 "$s5_socks_port" <"$s5_dir/in" >"$s5_dir/out" 2>/dev/null &
			else
				run_short_timeout nc 127.0.0.1 "$s5_socks_port" <"$s5_dir/in" >"$s5_dir/out" 2>/dev/null &
			fi
			nc_pid=$!
			exec 6>"$s5_dir/in" 7<"$s5_dir/out"
			printf '\005\001\000' >&6 2>/dev/null || { kill "$nc_pid" 2>/dev/null || true; printf '0\n'; exit 0; }
			if [ -n "$s5_bb" ]; then
				g_hex=$(busybox dd bs=1 count=2 <&7 2>/dev/null | busybox od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			else
				g_hex=$(dd bs=1 count=2 <&7 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			fi
			if [ "$g_hex" != "0500" ]; then
				exec 6>&- 7<&-
				kill "$nc_pid" 2>/dev/null || true
				printf '0\n'
				exit 0
			fi
			printf '%b' "$s5_conn_oct" >&6 2>/dev/null || { kill "$nc_pid" 2>/dev/null || true; printf '0\n'; exit 0; }
			if [ -n "$s5_bb" ]; then
				c_hex=$(busybox dd bs=1 count=10 <&7 2>/dev/null | busybox od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			else
				c_hex=$(dd bs=1 count=10 <&7 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			fi
			case "$c_hex" in
				0500????????????*) ;;
				*)
					exec 6>&- 7<&-
					kill "$nc_pid" 2>/dev/null || true
					printf '0\n'
					exit 0
					;;
			esac
			printf '%b' "$s5_dns_oct" >&6 2>/dev/null || { kill "$nc_pid" 2>/dev/null || true; printf '0\n'; exit 0; }
			if [ -n "$s5_bb" ]; then
				len_hex=$(busybox dd bs=1 count=2 <&7 2>/dev/null | busybox od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			else
				len_hex=$(dd bs=1 count=2 <&7 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			fi
			body_len=$(awk -v h="$len_hex" '
			function h2d(s,   i, c, v, d) {
				if (length(s) != 4) return 0
				v = 0
				for (i = 1; i <= 4; i++) {
					c = toupper(substr(s, i, 1))
					d = index("0123456789ABCDEF", c) - 1
					if (d < 0) return 0
					v = v * 16 + d
				}
				return v
			}
			BEGIN { printf "%d\n", h2d(h) }')
			if [ "${body_len:-0}" -lt 28 ] || [ "${body_len:-0}" -gt 2048 ]; then
				exec 6>&- 7<&-
				kill "$nc_pid" 2>/dev/null || true
				printf '0\n'
				exit 0
			fi
			if [ -n "$s5_bb" ]; then
				pkt_hex=$(busybox dd bs=1 count="$body_len" <&7 2>/dev/null | busybox od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			else
				pkt_hex=$(dd bs=1 count="$body_len" <&7 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
			fi
			exec 6>&- 7<&-
			kill "$nc_pid" 2>/dev/null || true
			wait "$nc_pid" 2>/dev/null || true
			awk -v hex="$pkt_hex" -v tx="$s5_tx_hex" '
			function b_at(idx,   s, i, c, v, d) {
				if (idx * 2 + 2 > length(HEX)) return -1
				s = substr(HEX, idx * 2 + 1, 2)
				v = 0
				for (i = 1; i <= 2; i++) {
					c = substr(s, i, 1)
					d = index("0123456789ABCDEF", c) - 1
					if (d < 0) return -1
					v = v * 16 + d
				}
				return v
			}
			function u16(idx,   hi, lo) {
				hi = b_at(idx); lo = b_at(idx + 1)
				if (hi < 0 || lo < 0) return -1
				return hi * 256 + lo
			}
			function skip_name(off,   ln) {
				while (off < BLEN) {
					ln = b_at(off)
					if (ln < 0) return -1
					if (ln == 0) return off + 1
					if (int(ln / 64) == 3) return (off + 1 < BLEN) ? (off + 2) : -1
					if (int(ln / 64) != 0) return -1
					off += 1 + ln
				}
				return -1
			}
			BEGIN {
				HEX = toupper(hex)
				TX = toupper(tx)
				BLEN = int(length(HEX) / 2)
				if (BLEN < 28 || substr(HEX, 1, 4) != TX) { print "0"; exit 0 }
				f_hi = b_at(2); f_lo = b_at(3)
				if (f_hi < 128 || (f_lo % 16) != 0) { print "0"; exit 0 }
				qdc = u16(4); anc = u16(6)
				if (qdc < 1 || anc < 1) { print "0"; exit 0 }
				off = 12
				for (qi = 0; qi < qdc; qi++) {
					off = skip_name(off)
					if (off < 0 || off + 4 > BLEN) { print "0"; exit 0 }
					off += 4
				}
				ok = 0
				for (ai = 0; ai < anc; ai++) {
					off = skip_name(off)
					if (off < 0 || off + 10 > BLEN) break
					rt = u16(off); rc = u16(off + 2); rdlen = u16(off + 8)
					off += 10
					if (rdlen < 0 || off + rdlen > BLEN) break
					rhex = substr(HEX, off * 2 + 1, rdlen * 2)
					off += rdlen
					if (rc == 1) {
						if (rt == 1 && rdlen == 4 && rhex != "00000000") { ok = 1; break }
						if (rt == 28 && rdlen == 16 && rhex != "00000000000000000000000000000000") { ok = 1; break }
					}
				}
				print (ok ? "1" : "0")
			}'
		) 2>/dev/null || printf '0\n'
	)
	rm -rf "$s5_dir" >/dev/null 2>&1 || true
	s5_res=$(printf '%s' "$s5_res" | tr -d '\r\n ')
	printf '%s\n' "${s5_res:-0}"
}

list_udp_port_owners_sh() {
	lupo_port="$1"
	lupo_hex=$(printf '%04X' "$lupo_port" 2>/dev/null || true)
	[ -n "$lupo_hex" ] || return 0
	lupo_rows=""
	if [ -r /proc/net/udp ]; then
		lr4=$(awk -v p=":${lupo_hex}" '
		function h2d(s,   i, c, v, d) {
			v = 0
			for (i = 1; i <= length(s); i++) {
				c = toupper(substr(s, i, 1))
				d = index("0123456789ABCDEF", c) - 1
				if (d < 0) return 0
				v = v * 16 + d
			}
			return v
		}
		NR > 1 && toupper($2) ~ (p "$") && $10 != "0" {
			a = substr($2, 1, 8)
			ip = h2d(substr(a,7,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,1,2))
			print "inet4|" ip "|" $10
		}' /proc/net/udp 2>/dev/null || true)
		[ -n "$lr4" ] && lupo_rows="${lupo_rows} ${lr4}"
	fi
	if [ -r /proc/net/udp6 ]; then
		v6o_list=$(v6only_inodes_sh 2>/dev/null || true)
		def_v6o="0"
		v6w_dual="0"
		if [ -r /proc/sys/net/ipv6/bindv6only ]; then
			[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
		fi
		if [ "$def_v6o" != "1" ] && awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" && index(v6o, " " $10 " ") == 0 {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6w_dual=$(v6wild_covers_ipv4_sh "$lupo_port" "127.0.0.1" | tr -d '\r\n ')
		fi
		lr6=$(awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " -v def_v6o="$def_v6o" -v v6w_dual="$v6w_dual" '
		function h2d(s,   i, c, v, d) {
			v = 0
			for (i = 1; i <= length(s); i++) {
				c = toupper(substr(s, i, 1))
				d = index("0123456789ABCDEF", c) - 1
				if (d < 0) return 0
				v = v * 16 + d
			}
			return v
		}
		NR > 1 && toupper($2) ~ (p "$") && $10 != "0" {
			u = toupper(substr($2, 1, 32))
			ino = $10
			if (u == "00000000000000000000000000000000") {
				if (index(v6o, " " ino " ") > 0 || def_v6o == "1" || v6w_dual != "1") {
					print "inet6_only|::|" ino
				} else {
					print "inet6_dual|::|" ino
				}
			} else if (u == "00000000000000000000000001000000" || u == "00000000000000000000000000000001") {
				print "inet6_only|::1|" ino
			} else if (substr(u, 1, 24) == "0000000000000000FFFF0000") {
				a = substr(u, 25, 8)
				ip = h2d(substr(a,7,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,1,2))
				print "inet6_mapped|" ip "|" ino
			} else if (substr(u, 1, 24) == "00000000000000000000FFFF") {
				a = substr(u, 25, 8)
				ip = h2d(substr(a,1,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,7,2))
				print "inet6_mapped|" ip "|" ino
			} else {
				print "inet6_only|v6|" ino
			}
		}' /proc/net/udp6 2>/dev/null || true)
		[ -n "$lr6" ] && lupo_rows="${lupo_rows} ${lr6}"
	fi
	[ -n "$lupo_rows" ] || return 0
	for srow in $lupo_rows; do
		sfam=${srow%%|*}
		srest=${srow#*|}
		sip=${srest%%|*}
		sino=${srest#*|}
		for fd in /proc/[0-9]*/fd/*; do
			[ -L "$fd" ] || continue
			if [ "$(readlink "$fd" 2>/dev/null || true)" = "socket:[${sino}]" ]; then
				opdir=${fd%/fd/*}
				opid=${opdir#/proc/}
				ocomm=$(tr -d '\r\n ' <"$opdir/comm" 2>/dev/null || true)
				ost=$(sed 's/^.*)//' "$opdir/stat" 2>/dev/null | awk '{if ($1 != "Z") print $20}')
				[ -n "$ocomm" ] && [ -n "$ost" ] || break
				ocmd=$(tr '\000' ' ' <"$opdir/cmdline" 2>/dev/null || true)
				side_dns="0"
				if [ "$ocomm" = "dnsmasq" ]; then
					case "$ocmd" in
						*"/state/dnsmasq"*|*"--conf-file=/dev/null"*) side_dns="1" ;;
					esac
				fi
				printf '%s|%s|%s|%s|%s|%s\n' "$sfam" "$sip" "$opid" "$ocomm" "$ost" "$side_dns"
				break
			fi
		done
	done
}

endpoint_owner_for_host_sh() {
	eof_host="$1"
	eof_rows="$2"
	printf '%s\n' "$eof_rows" | awk -F '|' -v h="$eof_host" '
	NF >= 6 {
		fam = $1; addr = $2
		if (fam == "inet4" && addr == h) { if (p1 == "") p1 = $0 }
		else if (fam == "inet6_mapped" && addr == h) { if (p2 == "") p2 = $0 }
		else if (fam == "inet4" && addr == "0.0.0.0") { if (p3 == "") p3 = $0 }
		else if (fam == "inet6_dual" && addr == "::") { if (p4 == "") p4 = $0 }
	}
	END {
		if (p1 != "") print p1
		else if (p2 != "") print p2
		else if (p3 != "") print p3
		else if (p4 != "") print p4
	}'
}

detect_dns_frontend() {
	FRONT_HOST="127.0.0.1"
	FRONT_HOSTS="127.0.0.1"
	MANAGED_FRONT_HOSTS=""
	CUSTOM_FRONT_HOSTS=""
	FRONT_PORT=""
	FRONT_CUSTOM="0"
	FRONT_OWNER="firmware"

	found_hosts=""
	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! is_elf_binary "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shosts=$(awk '{
			line = $0
			while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
				print substr(line, RSTART + 17, RLENGTH - 17)
				line = substr(line, RSTART + RLENGTH)
			}
		}' "$svc_bin" 2>/dev/null || true)
		[ -n "$sp" ] && FRONT_PORT="$sp"
		[ -n "$shosts" ] && found_hosts="$shosts"
	fi

	extra_cfgs=""
	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/comm" ] || continue
		[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
		pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
		case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
		if [ -z "$FRONT_PORT" ]; then
			pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
			[ -n "$pp" ] && FRONT_PORT="$pp"
		fi
		cfp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--conf-file=\([^ ]*\).*/\1/p' | tail -n 1)
		if [ -n "$cfp" ] && [ "$cfp" != "/dev/null" ] && [ -r "$cfp" ]; then
			extra_cfgs="${extra_cfgs} ${cfp}"
		fi
	done

	cfg_port=""
	cfg_hosts=""
	for dcf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf /jffs/configs/dnsmasq.conf.add $extra_cfgs; do
		[ -r "$dcf" ] || continue
		cp_val=$(sed -n 's/^[ \t]*port[ \t]*=[ \t]*\([0-9][0-9]*\).*/\1/p' "$dcf" 2>/dev/null | tail -n 1)
		[ -n "$cp_val" ] && cfg_port="$cp_val"
		ch_val=$(awk '{
			sub(/#.*$/, "")
			if ($0 ~ /^[ \t]*listen-address[ \t]*=/) {
				sub(/^[ \t]*listen-address[ \t]*=[ \t]*/, "")
				sub(/[ \t\r\n]+$/, "")
				n = split($0, a, ",")
				for (i = 1; i <= n; i++) {
					gsub(/[ \t]/, "", a[i])
					if (a[i] ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && a[i] != "127.0.0.53" && a[i] != "127.0.0.54") print a[i]
				}
			}
		}' "$dcf" 2>/dev/null || true)
		[ -n "$ch_val" ] && cfg_hosts="${cfg_hosts} ${ch_val}"
	done

	if [ -z "$FRONT_PORT" ]; then
		if [ "$cfg_port" = "0" ]; then
			FRONT_PORT="0"
			FRONT_CUSTOM="1"
		elif [ -n "$cfg_port" ]; then
			FRONT_PORT="$cfg_port"
		else
			FRONT_PORT="53"
		fi
	fi
	[ -z "$found_hosts" ] && [ -n "$cfg_hosts" ] && found_hosts="$cfg_hosts"
	if [ -z "$found_hosts" ]; then
		for pdir in /proc/[0-9]*; do
			[ -r "$pdir/comm" ] || continue
			[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
			pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
			case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
			ch_cmd=$(printf '%s\n' "$pcmd" | awk '{
				line = $0
				while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
					ip = substr(line, RSTART + 17, RLENGTH - 17)
					if (ip != "127.0.0.53" && ip != "127.0.0.54") print ip
					line = substr(line, RSTART + RLENGTH)
				}
			}')
			[ -n "$ch_cmd" ] && found_hosts="${found_hosts} ${ch_cmd}"
		done
	fi

	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && FRONT_PORT="$MR_PROBE_FRONT_PORT"
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null | awk '{print $1}' || true)
	bound_dnsmasq_hosts=""
	wildcard_bound="0"
	owner_rows=""

	if [ "$FRONT_PORT" = "0" ]; then
		FRONT_CUSTOM="1"
	else
		owner_rows=$(list_udp_port_owners_sh "$FRONT_PORT" || true)
		if [ -n "$owner_rows" ]; then
			while IFS='|' read -r sfam sip _opid ocomm _ost side_dns; do
				[ -n "$sip" ] || continue
				if [ "$ocomm" = "dnsmasq" ] && [ "$side_dns" = "0" ]; then
					if { [ "$sfam" = "inet4" ] && [ "$sip" = "0.0.0.0" ]; } || { [ "$sfam" = "inet6_dual" ] && [ "$sip" = "::" ]; }; then
						wildcard_bound="1"
					elif { [ "$sfam" = "inet4" ] || [ "$sfam" = "inet6_mapped" ]; } && [ "$sip" != "127.0.0.53" ] && [ "$sip" != "127.0.0.54" ] && [ "$sip" != "223.5.5.5" ] && [ "$sip" != "119.29.29.29" ]; then
						bound_dnsmasq_hosts="${bound_dnsmasq_hosts} ${sip}"
					fi
				fi
			done <<EOF_SOWN
$owner_rows
EOF_SOWN
		fi
	fi

	if [ -n "${MR_PROBE_FRONT_HOST:-}" ]; then
		FRONT_HOST="$MR_PROBE_FRONT_HOST"
		FRONT_HOSTS="$MR_PROBE_FRONT_HOST"
	else
		cand_src=""
		if [ -n "$found_hosts" ]; then
			cand_src="$found_hosts"
		elif [ -n "$bound_dnsmasq_hosts" ] && [ "$wildcard_bound" != "1" ]; then
			cand_src="$bound_dnsmasq_hosts"
		elif [ -n "$lan_ip" ] && [ "$wildcard_bound" = "1" ]; then
			cand_src="$lan_ip 127.0.0.1"
		fi
		dedup_hosts=""
		primary_host=""
		for ch in $cand_src; do
			[ "$ch" = "0.0.0.0" ] && continue
			case " $dedup_hosts " in *" $ch "*) continue ;; esac
			dedup_hosts="${dedup_hosts:+$dedup_hosts }$ch"
			if [ -z "$primary_host" ] || { [ "$primary_host" = "127.0.0.1" ] && [ "$ch" != "127.0.0.1" ]; }; then
				primary_host="$ch"
			fi
		done
		if [ -n "$dedup_hosts" ]; then
			FRONT_HOSTS="$dedup_hosts"
			FRONT_HOST="${primary_host:-127.0.0.1}"
		else
			FRONT_HOST="127.0.0.1"
			FRONT_HOSTS="127.0.0.1"
		fi
	fi

	if [ "$FRONT_PORT" != "0" ]; then
		for fh in $FRONT_HOSTS; do
			mrow=$(endpoint_owner_for_host_sh "$fh" "$owner_rows")
			if [ -z "$mrow" ]; then
				MANAGED_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:+$MANAGED_FRONT_HOSTS }$fh"
			else
				m_comm=$(printf '%s' "$mrow" | cut -d '|' -f 4)
				if [ "$m_comm" = "dnsmasq" ]; then
					MANAGED_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:+$MANAGED_FRONT_HOSTS }$fh"
				else
					CUSTOM_FRONT_HOSTS="${CUSTOM_FRONT_HOSTS:+$CUSTOM_FRONT_HOSTS }$fh"
				fi
			fi
		done
		if [ -z "$MANAGED_FRONT_HOSTS" ] && [ -n "$CUSTOM_FRONT_HOSTS" ]; then
			FRONT_CUSTOM="1"
		else
			FRONT_CUSTOM="0"
			for mfh in $MANAGED_FRONT_HOSTS; do
				FRONT_HOST="$mfh"
				break
			done
		fi
	fi

	if [ "$FRONT_CUSTOM" = "1" ]; then
		FRONT_OWNER="custom"
	elif [ -s /jffs/configs/dnsmasq.d/merlinray.conf ] && { grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null || grep -q "conf-dir=/jffs/configs/dnsmasq.d" /etc/dnsmasq.conf 2>/dev/null; }; then
		FRONT_OWNER="plugin"
	else
		FRONT_OWNER="firmware"
	fi
}

run_doctor() {
	detect_router_platform
	JFFS_KB=$(df -k /jffs 2>/dev/null | awk 'NR==2 {print $4}')
	INST_VER=$(dbus get mr_version 2>/dev/null || true)
	ENABLE=$(dbus get mr_enable 2>/dev/null || echo "0")
	ROUTING_MODE=$(dbus get mr_mode 2>/dev/null | tr -d '\r\n ')
	[ -z "$ROUTING_MODE" ] && ROUTING_MODE="gfw"
	NODES=$(dbus get mr_node_count 2>/dev/null || echo "0")
	XRAY_BIN_OK="0"
	CDNS_BIN_OK="0"
	[ -x /koolshare/merlinray/bin/xray ] && XRAY_BIN_OK="1"
	[ -x /koolshare/merlinray/bin/chinadns-ng ] && CDNS_BIN_OK="1"

	XRAY_PID=$(read_pidfile_alive /var/run/merlinray_xray.pid /koolshare/merlinray/bin/xray || read_pidfile_alive /tmp/merlinray_xray.pid /koolshare/merlinray/bin/xray || true)
	CDNS_PID=$(read_pidfile_alive /var/run/merlinray_cdns.pid /koolshare/merlinray/bin/chinadns-ng || read_pidfile_alive /tmp/merlinray_cdns.pid /koolshare/merlinray/bin/chinadns-ng || true)

	DISK_CFG_HAS_7914="0"
	if [ -s /koolshare/merlinray/xray.json ] && \
	   grep -q '"dns-tunnel"' /koolshare/merlinray/xray.json 2>/dev/null && \
	   grep -Eq '"port"[ \t]*:[ \t]*7914([^0-9]|$)' /koolshare/merlinray/xray.json 2>/dev/null && \
	   grep -Eq '"outboundTag"[ \t]*:[ \t]*"proxy"' /koolshare/merlinray/xray.json 2>/dev/null && \
	   ! grep -Eqi '"(allowInsecure|insecure|skip-cert-verify|skipCertVerify|tlsAllowInsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")' /koolshare/merlinray/xray.json 2>/dev/null; then
		DISK_CFG_HAS_7914="1"
	fi

	CFG_OK="0"
	if [ "$XRAY_BIN_OK" = "1" ] && [ "$DISK_CFG_HAS_7914" = "1" ]; then
		if /koolshare/merlinray/bin/xray run -test -c /koolshare/merlinray/xray.json >/dev/null 2>&1; then
			CFG_OK="1"
		fi
	fi

	ROLLBACK_REASON=$(dbus get mr_rollback_reason 2>/dev/null | tr -d '\r\n ')
	LEGACY_LAYOUT="0"
	if [ "$XRAY_BIN_OK" != "1" ] && [ "$CDNS_BIN_OK" != "1" ] && [ -f /koolshare/scripts/mr_config.sh ]; then
		case "${INST_VER:-}" in
			1.0.0|1.0.1) LEGACY_LAYOUT="1" ;;
			*)
				case "$ROLLBACK_REASON" in legacy_*|*:1.0.0*|*:1.0.1*) LEGACY_LAYOUT="1" ;; esac
				;;
		esac
	fi

	LOADED_CFG_MATCH="0"
	DISK_SHA=""
	LOAD_SHA=$(dbus get mr_loaded_cfg_hash 2>/dev/null | tr -d '\r\n ')
	if [ -s /koolshare/merlinray/xray.json ]; then
		DISK_SHA=$(calc_sha256 /koolshare/merlinray/xray.json 2>/dev/null || true)
		if [ -n "$DISK_SHA" ] && [ "$DISK_SHA" = "$LOAD_SHA" ]; then
			LOADED_CFG_MATCH="1"
		fi
	fi
	HAS_S1_STATE="1"
	case "${INST_VER:-}" in
		1.0.[0-9]|1.0.1[0-3]) HAS_S1_STATE="0" ;;
	esac
	DOC_LIVE_OK="0"
	DOC_LIVE_FP=""
	DOC_LIVE_LABEL=""
	DOC_LIVE_GEN="0"
	if [ "$HAS_S1_STATE" = "1" ] && [ -n "$XRAY_PID" ]; then
		for doc_live in /var/run/merlinray_xray.live /tmp/merlinray_xray.live; do
			[ -f "$doc_live" ] && [ ! -L "$doc_live" ] || continue
			doc_pid=""; doc_ticks=""; doc_sha=""; doc_fp=""; doc_label=""; doc_mode=""; doc_gen=""; doc_tail=""
			read -r doc_pid doc_ticks doc_sha doc_fp doc_label doc_mode doc_gen doc_tail <"$doc_live" || continue
			[ "$doc_pid" = "$XRAY_PID" ] && [ -n "$doc_ticks" ] && [ -z "$doc_tail" ] || continue
			case "${doc_sha}${doc_fp}${doc_label}" in *[!0-9a-f]*) continue ;; esac
			[ "${#doc_sha}" = 64 ] && [ "${#doc_fp}" = 64 ] && [ "${#doc_label}" = 64 ] || continue
			case "$doc_mode" in gfw|chn|global) ;; *) continue ;; esac
			case "$doc_gen" in ''|0|*[!0-9]*) continue ;; esac
			[ "$doc_ticks" = "$(awk '{sub(/^.*\) /,"");print $20}' "/proc/$XRAY_PID/stat" 2>/dev/null)" ] || continue
			[ "$doc_sha" = "$LOAD_SHA" ] || LOADED_CFG_MATCH="0"
			DOC_LIVE_OK="1"
			DOC_LIVE_FP="$doc_fp"
			DOC_LIVE_LABEL="$doc_label"
			DOC_LIVE_GEN="$doc_gen"
			break
		done
		[ "$DOC_LIVE_OK" = "1" ] || LOADED_CFG_MATCH="0"
	fi

	ACTIVE_NODE_MATCH="1"
	DOC_REQ_FLAG=$(dbus get mr_reselect_required 2>/dev/null | tr -d '\r\n ')
	if [ "$DOC_REQ_FLAG" = "1" ] || [ -f /koolshare/merlinray/reselect_required ]; then
		ACTIVE_NODE_MATCH="0"
	elif [ -s /koolshare/merlinray/xray.json ]; then
		DOC_NORM_CFG=$(json_canon_awk_sh extract_proxy /koolshare/merlinray/xray.json || true)
		DOC_CFG_FP=""
		[ -n "$DOC_NORM_CFG" ] && DOC_CFG_FP=$(printf '%s' "$DOC_NORM_CFG" | calc_sha256 2>/dev/null || true)
		[ -n "$DOC_CFG_FP" ] || ACTIVE_NODE_MATCH="0"

		DOC_ACT_ID=$(dbus get mr_active_node 2>/dev/null | tr -d '\r\n ')
		DOC_ACT_NAME=$(dbus get mr_active_name 2>/dev/null | tr -d '\r\n')
		DOC_ACT_HOST=$(dbus get mr_active_host 2>/dev/null | tr -d '\r\n ')
		DOC_ACT_FP=$(dbus get mr_active_fp 2>/dev/null | tr -d '\r\n ')
		DOC_AS_RAW=$(dbus get mr_active_state 2>/dev/null | tr -d '\r\n')

		if [ "$HAS_S1_STATE" != "1" ]; then
			if [ -n "$DOC_ACT_FP" ] && [ "$DOC_ACT_FP" != "$DOC_CFG_FP" ]; then
				ACTIVE_NODE_MATCH="0"
			fi
		elif [ -z "$DOC_AS_RAW" ]; then
			ACTIVE_NODE_MATCH="0"
		else
			DOC_AS_PARSED=$(printf '%s' "$DOC_AS_RAW" | awk '
			function unesc(s,   out, i, c) {
				out = ""; i = 1
				while (i <= length(s)) {
					c = substr(s, i, 1)
					if (c == "\\" && i < length(s)) { i++; out = out substr(s, i, 1) }
					else out = out c
					i++
				}
				return out
			}
			function jstr(src, key,   pat, rest, i, c, esc) {
				pat = "\"" key "\"[ \t]*:[ \t]*\""
				if (!match(src, pat)) return ""
				rest = substr(src, RSTART + RLENGTH); esc = 0
				for (i = 1; i <= length(rest); i++) {
					c = substr(rest, i, 1)
					if (esc) esc = 0
					else if (c == "\\") esc = 1
					else if (c == "\"") return unesc(substr(rest, 1, i - 1))
				}
				return ""
			}
			function jint(src, key,   pat, rest) {
				pat = "\"" key "\"[ \t]*:[ \t]*"
				if (!match(src, pat)) return ""
				rest = substr(src, RSTART + RLENGTH)
				if (match(rest, /^[0-9]+/)) return substr(rest, RSTART, RLENGTH)
				return ""
			}
			{
				gen = jint($0, "gen"); row = jint($0, "row")
				fp = jstr($0, "fp"); nm = jstr($0, "name"); ho = jstr($0, "host")
				if (gen == "" || gen + 0 < 1 || fp !~ /^[0-9a-f]{64}$/ || nm == "" || ho == "" || row == "") exit 1
				printf "%s\n%s\n%s\n%s\n%s\n", gen, fp, nm, ho, row
			}' 2>/dev/null || true)
			if [ -z "$DOC_AS_PARSED" ]; then
				ACTIVE_NODE_MATCH="0"
			else
				DOC_AS_GEN=$(printf '%s\n' "$DOC_AS_PARSED" | sed -n '1p')
				DOC_AS_FP=$(printf '%s\n' "$DOC_AS_PARSED" | sed -n '2p')
				DOC_AS_NM=$(printf '%s\n' "$DOC_AS_PARSED" | sed -n '3p')
				DOC_AS_HO=$(printf '%s\n' "$DOC_AS_PARSED" | sed -n '4p')
				DOC_AS_ROW=$(printf '%s\n' "$DOC_AS_PARSED" | sed -n '5p')
				if [ "$DOC_AS_FP" != "$DOC_CFG_FP" ] ||
				   [ "$DOC_ACT_ID" != "$DOC_AS_ROW" ] ||
				   [ "$DOC_ACT_FP" != "$DOC_AS_FP" ] ||
				   [ "$DOC_ACT_NAME" != "$DOC_AS_NM" ] ||
				   [ "$DOC_ACT_HOST" != "$DOC_AS_HO" ]; then
					ACTIVE_NODE_MATCH="0"
				fi
				if [ "$DOC_LIVE_OK" = "1" ]; then
					[ "$DOC_AS_FP" = "$DOC_LIVE_FP" ] || ACTIVE_NODE_MATCH="0"
					[ "$DOC_AS_GEN" -ge "$DOC_LIVE_GEN" ] 2>/dev/null || ACTIVE_NODE_MATCH="0"
				fi
			fi
		fi

		if [ -n "$DOC_LIVE_LABEL" ]; then
			DOC_NAME_SHA=$(printf '%s' "$DOC_ACT_NAME" | calc_sha256 2>/dev/null || true)
			[ "$DOC_LIVE_LABEL" = "$DOC_NAME_SHA" ] || ACTIVE_NODE_MATCH="0"
		fi

		if [ -s /koolshare/merlinray/nodes.tsv ]; then
			if [ -z "$DOC_ACT_ID" ]; then
				ACTIVE_NODE_MATCH="0"
			else
				DOC_ROW=$(awk -F '\t' -v id="$DOC_ACT_ID" '$1 == id {print; found=1; exit} END {if (!found) exit 1}' /koolshare/merlinray/nodes.tsv 2>/dev/null || true)
				if [ -z "$DOC_ROW" ]; then
					ACTIVE_NODE_MATCH="0"
				else
					DOC_ROW_NAME=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $3}')
					DOC_ROW_HOST=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $4}')
					DOC_ROW_OB=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $6}')
					DOC_NORM_ROW=$(printf '%s' "$DOC_ROW_OB" | json_canon_awk_sh norm || true)
					if [ -z "$DOC_NORM_ROW" ] || [ "$DOC_NORM_CFG" != "$DOC_NORM_ROW" ] ||
					   [ "$DOC_ACT_NAME" != "$DOC_ROW_NAME" ] || [ "$DOC_ACT_HOST" != "$DOC_ROW_HOST" ]; then
						ACTIVE_NODE_MATCH="0"
					fi
				fi
			fi
		fi
	elif [ "$ENABLE" = "1" ]; then
		ACTIVE_NODE_MATCH="0"
	fi

	PORTS_LISTENING="1"
	if [ "$ENABLE" = "1" ]; then
		if is_elf_binary /koolshare/merlinray/bin/xray || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
			if ! tcp_port_up 3333 || ! tcp_port_up 23456 || ! tcp_port_up 7914; then
				PORTS_LISTENING="0"
			fi
		fi
		if is_elf_binary /koolshare/merlinray/bin/chinadns-ng || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
			if ! udp_port_up 7913; then
				PORTS_LISTENING="0"
			fi
		fi
	fi

	LOCAL_HEALTHY="1"
	if [ "$ENABLE" = "1" ]; then
		if [ -z "$XRAY_PID" ] || [ -z "$CDNS_PID" ] || [ "$CFG_OK" != "1" ] || [ "$DISK_CFG_HAS_7914" != "1" ] || [ "$LOADED_CFG_MATCH" != "1" ] || [ "$ACTIVE_NODE_MATCH" != "1" ] || [ "$PORTS_LISTENING" != "1" ]; then
			LOCAL_HEALTHY="0"
		fi
	else
		if [ "$XRAY_BIN_OK" != "1" ] || [ "$CDNS_BIN_OK" != "1" ]; then
			LOCAL_HEALTHY="0"
		fi
	fi

	detect_dns_frontend
	DNS_FRONT_OK="skip"
	DNS_DIRECT_OK="skip"
	DNS_TRUST_OK="skip"
	UPSTREAM_OK="skip"
	DO_NET_PROBE="0"
	if is_elf_binary /koolshare/merlinray/bin/xray || is_elf_binary /koolshare/merlinray/bin/chinadns-ng || is_elf_binary /koolshare/bin/xray || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		DO_NET_PROBE="1"
	fi

	WAN_DNS=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}' || true)
	case "$WAN_DNS" in ''|127.*|0.0.0.0) WAN_DNS="223.5.5.5" ;; esac
	P_DIRECT_HOST="${MR_PROBE_DIRECT_HOST:-$WAN_DNS}"
	P_DIRECT_PORT="${MR_PROBE_DIRECT_PORT:-53}"

	if [ "$DO_NET_PROBE" = "1" ]; then
		STALE_CFG="0"
		if [ "$ENABLE" != "1" ] && [ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]; then
			for active_cf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf; do
				if [ -r "$active_cf" ] && grep -Eq '(merlinray\.conf|127\.0\.0\.1#7913)' "$active_cf" 2>/dev/null; then
					STALE_CFG="1"
				fi
			done
		fi
		PROBE_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:-$FRONT_HOSTS}"
		if [ "$FRONT_PORT" = "0" ]; then
			DNS_FRONT_OK="unverified"
		elif [ "$FRONT_OWNER" = "custom" ] && [ "$ENABLE" = "1" ]; then
			DNS_FRONT_OK="unverified"
		elif [ "$STALE_CFG" = "1" ] || ! udp_host_port_up "$FRONT_HOST" "$FRONT_PORT"; then
			DNS_FRONT_OK="0"
		else
			NC_SH=$(fresh_nonce)
			DNS_FRONT_OK="1"
			for fh in $PROBE_FRONT_HOSTS; do
				if ! udp_host_port_up "$fh" "$FRONT_PORT"; then
					DNS_FRONT_OK="0"
					break
				fi
				if [ "$ENABLE" = "1" ]; then
					fh_ok="0"
					f_any_unver="0"
					for fqd in "www.qq.com" "inside${NC_SH}.example.test" "www.google.com" "mrprobe-${NC_SH}.github.io"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$fqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_ok="1"
							break
						elif [ "$LAST_DNS_PROBE" = "unverified" ]; then
							f_any_unver="1"
						fi
					done
					if [ "$fh_ok" != "1" ]; then
						if [ "$f_any_unver" = "1" ]; then
							DNS_FRONT_OK="unverified"
						else
							DNS_FRONT_OK="0"
						fi
						break
					fi
				else
					fh_plain="0"
					f_any_unver="0"
					for fqd in "inside${NC_SH}.example.test" "www.qq.com" "www.baidu.com"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$fqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_plain="1"
							break
						elif [ "$LAST_DNS_PROBE" = "unverified" ]; then
							f_any_unver="1"
						fi
					done
					if [ "$fh_plain" != "1" ]; then
						if [ "$f_any_unver" = "1" ]; then
							DNS_FRONT_OK="unverified"
						else
							DNS_FRONT_OK="0"
						fi
						break
					fi
					fh_split="0"
					for sqd in "listed${NC_SH}.0rz.tw" "mrprobe-${NC_SH}.github.io"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$sqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_split="1"
							break
						fi
					done
					if [ "$fh_split" != "1" ]; then
						for sqd in "listed${NC_SH}.0rz.tw" "mrprobe-${NC_SH}.github.io"; do
							dns_probe_host_port "$P_DIRECT_HOST" "$P_DIRECT_PORT" "$sqd"
							if [ "$LAST_DNS_PROBE" = "1" ]; then
								DNS_FRONT_OK="0"
								break
							fi
						done
						[ "$DNS_FRONT_OK" = "0" ] && break
					fi
				fi
			done
		fi
		if [ "$ENABLE" = "1" ] && [ "$FRONT_OWNER" = "custom" ] && [ "$DNS_FRONT_OK" = "1" ]; then
			DNS_FRONT_OK="unverified"
		fi
		if [ "$DNS_FRONT_OK" = "1" ]; then
			dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
			dbus remove mr_wd_front_cooldown >/dev/null 2>&1 || true
			rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
			case "$ROLLBACK_REASON" in
				*:dns_restore_failed)
					ROLLBACK_REASON="${ROLLBACK_REASON%:dns_restore_failed}"
					dbus set mr_rollback_reason="$ROLLBACK_REASON" >/dev/null 2>&1 || true
					;;
			esac
		fi
	fi

	if [ "$ENABLE" = "1" ] && [ "$DO_NET_PROBE" = "1" ]; then
		P_CDNS_PORT="${MR_PROBE_CDNS_PORT:-7913}"
		P_SOCKS_PORT="${MR_PROBE_SOCKS_PORT:-23456}"
		P_UP_HOST="${MR_PROBE_UPSTREAM_HOST:-8.8.8.8}"
		P_UP_PORT="${MR_PROBE_UPSTREAM_PORT:-53}"

		dns_probe_host_port "$P_DIRECT_HOST" "$P_DIRECT_PORT" "www.qq.com"
		DNS_DIRECT_OK="$LAST_DNS_PROBE"
		if [ "$LOCAL_HEALTHY" = "1" ]; then
			DNS_TRUST_OK="0"
			t_any_unver="0"
			for tdom in "www.google.com" "www.google.com.hk" "www.google.co.jp"; do
				dns_probe_host_port "127.0.0.1" "$P_CDNS_PORT" "$tdom"
				if [ "$LAST_DNS_PROBE" = "1" ]; then
					DNS_TRUST_OK="1"
					break
				elif [ "$LAST_DNS_PROBE" = "unverified" ]; then
					t_any_unver="1"
				fi
			done
			[ "$DNS_TRUST_OK" != "1" ] && [ "$t_any_unver" = "1" ] && DNS_TRUST_OK="unverified"

			UPSTREAM_OK=$(socks5_tcp_dns_probe_sh "$P_SOCKS_PORT" "$P_UP_HOST" "$P_UP_PORT")
			if [ "$UPSTREAM_OK" = "unverified" ]; then
				if command -v curl >/dev/null 2>&1; then
					if curl -4fsSI --connect-timeout 3 --max-time 5 -x "socks5h://127.0.0.1:${P_SOCKS_PORT}" "https://cp.cloudflare.com/generate_204" >/dev/null 2>&1 || \
					   curl -4fsSI --connect-timeout 3 --max-time 5 -x "socks5h://127.0.0.1:${P_SOCKS_PORT}" "https://www.google.com/generate_204" >/dev/null 2>&1; then
						UPSTREAM_OK="1"
					else
						UPSTREAM_OK="0"
					fi
				fi
			fi
		else
			DNS_TRUST_OK="0"
			UPSTREAM_OK="0"
		fi
	fi

	if [ "$ENABLE" = "1" ]; then
		if [ "$LOCAL_HEALTHY" != "1" ]; then
			HEALTH_STATE="local_fault"
			HEALTHY="0"
		elif [ "$DNS_TRUST_OK" = "0" ] || [ "$UPSTREAM_OK" = "0" ]; then
			HEALTH_STATE="degraded_upstream"
			HEALTHY="0"
		elif [ "$DNS_DIRECT_OK" = "0" ] && [ "$ROUTING_MODE" != "global" ]; then
			HEALTH_STATE="degraded_direct_dns"
			HEALTHY="0"
		elif [ "$DNS_FRONT_OK" = "0" ]; then
			HEALTH_STATE="degraded_dns_frontend"
			HEALTHY="0"
		elif [ "$DNS_TRUST_OK" = "unverified" ] || [ "$UPSTREAM_OK" = "unverified" ] || [ "$DNS_FRONT_OK" = "unverified" ] || { [ "$DNS_DIRECT_OK" = "unverified" ] && [ "$ROUTING_MODE" != "global" ]; }; then
			HEALTH_STATE="unverified_probe"
			HEALTHY="0"
		else
			HEALTH_STATE="healthy"
			HEALTHY="1"
		fi
	else
		RESTORE_FAIL_FLAG=$(dbus get mr_dns_restore_failed 2>/dev/null | tr -d '\r\n ')
		if [ "$DNS_FRONT_OK" = "1" ] && [ "$RESTORE_FAIL_FLAG" = "1" ]; then
			dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
			RESTORE_FAIL_FLAG=""
		fi
		if [ "$DNS_FRONT_OK" = "0" ] || [ "$RESTORE_FAIL_FLAG" = "1" ]; then
			HEALTH_STATE="dns_restore_failed"
			HEALTHY="0"
		elif [ "$LOCAL_HEALTHY" != "1" ]; then
			if [ "$LEGACY_LAYOUT" = "1" ]; then
				if [ "$DNS_FRONT_OK" = "1" ]; then
					HEALTH_STATE="legacy_disabled_dns_ok"
				else
					HEALTH_STATE="unverified_probe"
				fi
			else
				HEALTH_STATE="local_fault"
			fi
			HEALTHY="0"
		elif [ "$DNS_FRONT_OK" = "unverified" ] && [ "$FRONT_PORT" != "0" ]; then
			HEALTH_STATE="unverified_probe"
			HEALTHY="0"
		else
			HEALTH_STATE="disabled"
			HEALTHY="1"
		fi
	fi

	printf 'MODEL=%s\nARCH=%s\nKERNEL=%s\nPLATFORM=%s\nJFFS_FREE_KB=%s\nINSTALLED_VERSION=%s\nENABLED=%s\nROUTING_MODE=%s\nNODE_COUNT=%s\nXRAY_BIN_OK=%s\nCDNS_BIN_OK=%s\nLEGACY_LAYOUT=%s\nXRAY_PID=%s\nCDNS_PID=%s\nDISK_CFG_HAS_7914=%s\nLOADED_CFG_MATCH=%s\nACTIVE_NODE_MATCH=%s\nPORTS_LISTENING=%s\nCONFIG_VALID=%s\nLOCAL_HEALTHY=%s\nDNS_FRONT_PORT=%s\nDNS_FRONT_OWNER=%s\nDNS_FRONT_OK=%s\nDNS_DIRECT_OK=%s\nDNS_TRUST_OK=%s\nUPSTREAM_OK=%s\nHEALTH_STATE=%s\nHEALTHY=%s\n' \
		"${MODEL:-unknown}" "$UNAME_M" "$KVER" "$PLAT" "${JFFS_KB:-unknown}" "${INST_VER:-none}" "$ENABLE" "$ROUTING_MODE" "$NODES" \
		"$XRAY_BIN_OK" "$CDNS_BIN_OK" "$LEGACY_LAYOUT" "${XRAY_PID:-none}" "${CDNS_PID:-none}" "$DISK_CFG_HAS_7914" "$LOADED_CFG_MATCH" "$ACTIVE_NODE_MATCH" "$PORTS_LISTENING" "$CFG_OK" \
		"$LOCAL_HEALTHY" "$FRONT_PORT" "$FRONT_OWNER" "$DNS_FRONT_OK" "$DNS_DIRECT_OK" "$DNS_TRUST_OK" "$UPSTREAM_OK" "$HEALTH_STATE" "$HEALTHY"

	[ "$HEALTHY" = "1" ] || return 1
}

if [ "$ACTION" = "doctor" ]; then
	run_doctor
	exit $?
fi

if [ "$ACTION" = "uninstall" ]; then
	[ -x /koolshare/scripts/uninstall_merlinray.sh ] || die "未检测到已安装的 MerlinV2Ray。"
	/bin/sh /koolshare/scripts/uninstall_merlinray.sh
	exit 0
fi

detect_router_platform
PKG_FILE="merlinray_${PLAT}.tar.gz"
WORK="/tmp/merlinray_ssh.$$"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT INT TERM

ONLINE_VER=""
if [ "$TARGET_VER" = "latest" ]; then
	IS_ROLLBACK="0"
	fetch_manifest "${DL_BASE}/version.json" "${WORK}/version.json" || die "无法经 CA 校验的 curl 获取版本清单 ${DL_BASE}/version.json"
	verify_release_signature "${WORK}/version.json" "${DL_BASE}/version.json.sig" "latest" "0" "${WORK}" "version.json"
	ONLINE_VER=$(awk -F '"' '/"version"/ {print $4; exit}' "${WORK}/version.json")
	case "$ONLINE_VER" in *[!0-9.]*|'') die "版本清单中的版本号格式无效：${ONLINE_VER}" ;; esac
	REF_PATH="latest"
else
	case "$TARGET_VER" in *[!0-9.]*|'') die "非法版本号：${TARGET_VER}" ;; esac
	ONLINE_VER="$TARGET_VER"
	REF_PATH="v${TARGET_VER}"
fi

# A1: Anti-rollback dotted-numeric version check when router already has MerlinV2Ray installed
CUR_INST_VER=$(dbus get mr_version 2>/dev/null | tr -d '\r\n ' || true)
if [ -z "$CUR_INST_VER" ] && [ -r /koolshare/merlinray/version ]; then
	CUR_INST_VER=$(sed -n '1p' /koolshare/merlinray/version 2>/dev/null | tr -d '\r\n ' || true)
fi
if [ "$IS_ROLLBACK" != "1" ] && [ -n "$CUR_INST_VER" ]; then
	INST_VCMP=$(cmp_dotted_ver "$ONLINE_VER" "$CUR_INST_VER")
	if [ "$INST_VCMP" = "0" ]; then
		log "当前已是最新版本 v${CUR_INST_VER}，无需升级。"
		exit 0
	elif [ "$INST_VCMP" = "-1" ]; then
		die "远端版本 v${ONLINE_VER} 低于当前已安装版本 v${CUR_INST_VER}，已拒绝降级安装（如需回退历史版本请改用 --rollback ${ONLINE_VER}）"
	elif [ "$INST_VCMP" != "1" ]; then
		die "版本号点分数字校验失败（online=${ONLINE_VER}, current=${CUR_INST_VER}）"
	fi
fi

log "识别机型 ${MODEL:-ASUS} (${UNAME_M} / Linux ${KVER}) -> 匹配离线包 ${PKG_FILE} (${REF_PATH}, v${ONLINE_VER})"
fetch_manifest "${DL_BASE}/${REF_PATH}/sha256sum.txt" "${WORK}/sha256sum.txt" || die "无法经 CA 校验的 curl 获取校验清单 ${DL_BASE}/${REF_PATH}/sha256sum.txt"
verify_release_signature "${WORK}/sha256sum.txt" "${DL_BASE}/${REF_PATH}/sha256sum.txt.sig" "${ONLINE_VER}" "${IS_ROLLBACK}" "${WORK}" "sha256sum.txt"
EXP_SHA=$(awk -v f="$PKG_FILE" '$2 == f || $2 == "*"f {print $1; exit}' "${WORK}/sha256sum.txt")
[ -n "$EXP_SHA" ] || die "校验清单中未找到 ${PKG_FILE}"

log "正在经国内边缘加速源下载 ${PKG_FILE}..."
fetch_file "${DL_BASE}/${REF_PATH}/${PKG_FILE}" "${WORK}/${PKG_FILE}" || die "下载 ${PKG_FILE} 失败"
ACT_SHA=$(calc_sha256 "${WORK}/${PKG_FILE}")
[ "$ACT_SHA" = "$EXP_SHA" ] || die "SHA-256 校验失败（期望 ${EXP_SHA}，实际 ${ACT_SHA}）"
log "SHA-256 校验通过：${ACT_SHA}"

rm -rf /tmp/merlinray
tar -xzf "${WORK}/${PKG_FILE}" -C /tmp
/bin/sh /tmp/merlinray/install.sh

if [ -n "$PROXY_MODE" ]; then
	case "$PROXY_MODE" in
		gfw|chn|global) dbus set mr_mode="$PROXY_MODE" ;;
		*) die "不支持的分流模式：${PROXY_MODE}（可选 gfw | chn | global）" ;;
	esac
fi

if [ -n "$SUB_URL" ]; then
	dbus set mr_sub_url="$SUB_URL"
fi

if [ -n "$NODE_URI" ]; then
	ENC_URI=$(printf '%s' "$NODE_URI" | base64 | tr -d '\r\n ')
	dbus set mr_manual_uris="$ENC_URI"
fi

if [ -n "$SUB_URL" ] || [ -n "$NODE_URI" ]; then
	COMBINED_SRC=""
	if [ -n "$SUB_URL" ] && [ -n "$NODE_URI" ]; then
		COMBINED_SRC=$(printf '%s\n%s' "$SUB_URL" "$NODE_URI")
	elif [ -n "$SUB_URL" ]; then
		COMBINED_SRC="$SUB_URL"
	else
		COMBINED_SRC="$NODE_URI"
	fi
	dbus set mr_sources="b64:$(printf '%s' "$COMBINED_SRC" | base64 | tr -d '\r\n ')"
	log "正在导入节点并启动透明代理..."
	/bin/sh /koolshare/scripts/mr_sub.sh sync
	/bin/sh /koolshare/scripts/mr_config.sh start
fi

run_doctor
