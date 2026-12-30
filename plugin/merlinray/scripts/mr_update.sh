#!/bin/sh
# MerlinV2Ray RSA-2048 signed & SHA-256 verified online updater + pinned historical version rollback

. /koolshare/scripts/mr_base.sh

DL_BASE="${MERLINV2RAY_DL_BASE:-https://merlinv2ray.com/dl}"

write_embedded_release_pubkey() {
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

# A2: Immutable SHA-256 digests of official GitHub Release sha256sum.txt for unsigned legacy releases (v1.0.0 .. v1.0.13)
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

find_openssl_bin() {
	osl=$(command -v openssl 2>/dev/null || true)
	[ -z "$osl" ] && [ -x /usr/sbin/openssl ] && osl="/usr/sbin/openssl"
	[ -z "$osl" ] && [ -x /usr/bin/openssl ] && osl="/usr/bin/openssl"
	[ -z "$osl" ] && [ -x /koolshare/bin/openssl ] && osl="/koolshare/bin/openssl"
	printf '%s\n' "$osl"
}

verify_manifest_signature() {
	vms_file="$1"
	vms_sig_url="$2"
	vms_ver="$3"
	vms_is_rb="$4"
	vms_work="$5"
	vms_label="$6"

	vms_pinned=""
	if [ "$vms_is_rb" = "1" ]; then
		vms_pinned=$(pinned_legacy_manifest_sha "$vms_ver")
	fi
	if [ -n "$vms_pinned" ]; then
		vms_act_sha=$(mr_sha256 "$vms_file")
		if [ "$vms_act_sha" != "$vms_pinned" ]; then
			echo_date "历史版本 v${vms_ver} 的 ${vms_label} SHA-256 与内置固定常量不匹配（期望 ${vms_pinned}，实际 ${vms_act_sha}），已拒绝回滚！"
			return 1
		fi
		echo_date "历史版本 v${vms_ver}（签名启用前发布）${vms_label} 已通过内置固定 SHA-256 常量核验（${vms_act_sha}）。"
		return 0
	fi

	vms_sig_b64="${vms_work}/${vms_label}.sig.b64"
	vms_sig_bin="${vms_work}/${vms_label}.sig.bin"
	vms_pub="${vms_work}/release-pubkey.pem"
	if [ -s "${MERLINV2RAY_PUBKEY_OVERRIDE:-}" ]; then
		cp -f "$MERLINV2RAY_PUBKEY_OVERRIDE" "$vms_pub" || return 1
	elif [ -s "$MR_PUBKEY_FILE" ]; then
		cp -f "$MR_PUBKEY_FILE" "$vms_pub" || return 1
	elif [ -s /koolshare/res/merlinray-release-pubkey.pem ]; then
		cp -f /koolshare/res/merlinray-release-pubkey.pem "$vms_pub" || return 1
	else
		write_embedded_release_pubkey "$vms_pub" || return 1
	fi

	# A3: Manifest & signature downloads strictly require CA-verified curl (zero wget fallback)
	if ! mr_fetch_manifest "$vms_sig_url" "$vms_sig_b64" || [ ! -s "$vms_sig_b64" ]; then
		echo_date "经 CA 校验的 curl 获取 ${vms_label} 数字签名失败（${vms_sig_url}），已拒绝信任未签名的更新清单！"
		return 1
	fi

	vms_osl=$(find_openssl_bin)
	if [ -z "$vms_osl" ]; then
		echo_date "当前固件缺少 openssl 工具，无法验证更新清单数字签名，已中止在线安装（请改用离线包验证后上传）。"
		return 1
	fi

	if ! mr_b64_decode <"$vms_sig_b64" >"$vms_sig_bin" 2>/dev/null || [ ! -s "$vms_sig_bin" ]; then
		echo_date "${vms_label} 数字签名格式无效，已拒绝安装！"
		return 1
	fi

	if ! "$vms_osl" dgst -sha256 -verify "$vms_pub" -signature "$vms_sig_bin" "$vms_file" >/dev/null 2>&1; then
		echo_date "${vms_label} RSA-2048 数字签名校验未通过，更新源可能被篡改，已拒绝安装！"
		return 1
	fi
	echo_date "${vms_label} 官方 RSA-2048 数字签名校验通过。"
	return 0
}

install_release_version() {
	target_ver="$1"
	is_rb="${2:-0}"
	arch=$(mr_get mr_arch)
	[ -z "$arch" ] && arch=$(sed -n '1p' "$MR_DIR/.arch" 2>/dev/null | tr -d '\r\n ')
	case "$arch" in arm|hnd|hnd_v8|qca|mtk|ipq32|ipq64) ;; *)
		echo_date "无法识别当前已安装平台标识（${arch}）。"
		return 1
		;;
	esac

	work="/tmp/mr_upd.$$"
	mkdir -p "$work"

	if [ -z "$target_ver" ] || [ "$target_ver" = "latest" ]; then
		is_rb="0"
		echo_date "正在从 ${DL_BASE}/version.json 检查最新版本..."
		mr_fetch_manifest "${DL_BASE}/version.json" "$work/version.json" || {
			echo_date "经 CA 校验的 curl 获取版本清单失败，请检查网络连接。"
			rm -rf "$work"
			return 1
		}
		if ! verify_manifest_signature "$work/version.json" "${DL_BASE}/version.json.sig" "latest" "0" "$work" "version.json"; then
			rm -rf "$work"
			return 1
		fi
		online_ver=$(awk -F '"' '/"version"/ {print $4; exit}' "$work/version.json")
		cur_ver=$(mr_get mr_version)
		[ -z "$cur_ver" ] && cur_ver=$(mr_plugin_version)
		case "$online_ver" in
			''|*[!0-9.]*)
				echo_date "版本清单格式无效。"
				rm -rf "$work"
				return 1
				;;
		esac
		# A1: Strict POSIX awk dotted-numeric anti-rollback check after signature verification
		ver_cmp=$(mr_cmp_dotted_ver "$online_ver" "$cur_ver")
		if [ "$ver_cmp" = "0" ]; then
			echo_date "当前已是最新版本 v${cur_ver}，无需升级。"
			rm -rf "$work"
			MR_UPD_NOOP="1"
			return 0
		elif [ "$ver_cmp" = "-1" ]; then
			echo_date "远端清单版本 v${online_ver} 低于当前已安装版本 v${cur_ver}，已拒绝降级重放（如需回退历史版本请改用 rollback 命令）。"
			rm -rf "$work"
			return 1
		elif [ "$ver_cmp" != "1" ]; then
			echo_date "版本号点分数字校验失败（online=${online_ver}, current=${cur_ver}）。"
			rm -rf "$work"
			return 1
		fi
		ver_path="v${online_ver}"
		echo_date "发现已签名更高版本 v${online_ver}（当前 v${cur_ver}），开始下载..."
	else
		target_ver=${target_ver#v}
		case "$target_ver" in
			*[!0-9.]*|'')
				echo_date "目标版本号格式无效：${target_ver}"
				rm -rf "$work"
				return 1
				;;
		esac
		online_ver="$target_ver"
		ver_path="v${online_ver}"
		echo_date "准备保配置切换或回滚至版本 v${online_ver}..."
	fi

	pkg_name="merlinray_${arch}.tar.gz"
	mr_fetch_manifest "${DL_BASE}/${ver_path}/sha256sum.txt" "$work/sha256sum.txt" || {
		echo_date "经 CA 校验的 curl 下载版本 v${online_ver} 校验清单失败。"
		rm -rf "$work"
		return 1
	}
	if ! verify_manifest_signature "$work/sha256sum.txt" "${DL_BASE}/${ver_path}/sha256sum.txt.sig" "$online_ver" "$is_rb" "$work" "sha256sum.txt"; then
		rm -rf "$work"
		return 1
	fi

	expected_sha=$(awk -v f="$pkg_name" '$2 == f || $2 == "*"f {print $1; exit}' "$work/sha256sum.txt")
	if ! mr_valid_digest "$expected_sha"; then
		echo_date "未在校验清单中找到 ${pkg_name} 的有效 SHA-256 摘要。"
		rm -rf "$work"
		return 1
	fi

	echo_date "正在经边缘加速节点下载 ${pkg_name}..."
	mr_fetch_url "${DL_BASE}/${ver_path}/${pkg_name}" "$work/${pkg_name}" || {
		echo_date "安装包下载失败。"
		rm -rf "$work"
		return 1
	}

	actual_sha=$(mr_sha256 "$work/${pkg_name}")
	if [ "$actual_sha" != "$expected_sha" ]; then
		echo_date "SHA-256 校验不匹配（期望 ${expected_sha}，实际 ${actual_sha}），已拒绝安装。"
		rm -rf "$work"
		return 1
	fi
	echo_date "SHA-256 完整性校验通过：${actual_sha}"

	rm -rf /tmp/merlinray
	tar -xzf "$work/${pkg_name}" -C /tmp || {
		echo_date "解压安装包失败。"
		rm -rf "$work"
		return 1
	}
	rm -rf "$work"
	MR_UPD_READY="1"
	return 0
}

MR_UPD_NOOP="0"
MR_UPD_READY="0"
MR_UPD_RPC="0"
MR_UPD_FLK="0"
MR_UPD_RC=0

mr_upd_enter_rpc() {
	up_req="$1"
	MR_UPD_RPC="1"
	mkdir -p /tmp/upload /var/lock
	if type flock >/dev/null 2>&1; then
		up_cap="/tmp/.mr_rpc_cap.$$"
		if ( exec 8>"$up_cap" && flock -n 8 ) >/dev/null 2>&1; then
			MR_UPD_FLK="1"
		fi
		rm -f "$up_cap" >/dev/null 2>&1 || true
	fi
	if [ "$MR_UPD_FLK" = "1" ]; then
		exec 8>"$MR_LOCK"
		if ! flock -n 8; then
			exec 8>&- 2>/dev/null || true
			http_response "busy"
			exit 1
		fi
	fi
	: >"$MR_LOG"
	http_response "$up_req"
	exec >>"$MR_LOG" 2>&1
}

mr_upd_finish_early() {
	up_code="$1"
	if [ "$MR_UPD_RPC" = "1" ]; then
		echo "XU6J03M6"
		if [ "$MR_UPD_FLK" = "1" ]; then
			flock -u 8 2>/dev/null || true
			exec 8>&- 2>/dev/null || true
		fi
	fi
	exit "$up_code"
}

case "$1" in
	upgrade)
		install_release_version "latest" "0" || MR_UPD_RC=$?
		;;
	rollback)
		install_release_version "$2" "1" || MR_UPD_RC=$?
		;;
	*)
		case "$2" in
			upgrade)
				mr_upd_enter_rpc "$1"
				install_release_version "latest" "0" || MR_UPD_RC=$?
				;;
			rollback)
				mr_upd_enter_rpc "$1"
				install_release_version "$(mr_get mr_target_ver)" "1" || MR_UPD_RC=$?
				;;
			*)
				exit 0
				;;
		esac
		;;
esac

if [ "$MR_UPD_RC" -ne 0 ] || [ "$MR_UPD_NOOP" = "1" ] || [ "$MR_UPD_READY" != "1" ]; then
	mr_upd_finish_early "$MR_UPD_RC"
fi

exec /bin/sh /tmp/merlinray/install.sh
