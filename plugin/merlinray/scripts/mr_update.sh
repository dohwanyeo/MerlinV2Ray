#!/bin/sh
# MerlinV2Ray SHA-256 verified online updater & historical version rollback

. /koolshare/scripts/mr_base.sh

DL_BASE="${MERLINV2RAY_DL_BASE:-https://merlinv2ray.com/dl}"

install_release_version() {
	target_ver="$1"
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
		echo_date "正在从 ${DL_BASE}/version.json 检查最新版本..."
		mr_fetch_url "${DL_BASE}/version.json" "$work/version.json" || {
			echo_date "获取版本清单失败，请检查网络连接。"
			rm -rf "$work"
			return 1
		}
		online_ver=$(awk -F '"' '/"version"/ {print $4; exit}' "$work/version.json")
		cur_ver=$(mr_get mr_version)
		if [ -z "$online_ver" ]; then
			echo_date "版本清单格式无效。"
			rm -rf "$work"
			return 1
		fi
		if [ "$online_ver" = "$cur_ver" ]; then
			echo_date "当前已是最新版本 v${cur_ver}，无需升级。"
			rm -rf "$work"
			return 0
		fi
		ver_path="v${online_ver}"
		echo_date "发现新版本 v${online_ver}（当前 v${cur_ver}），开始下载..."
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
		echo_date "准备保配置切换/回滚至历史版本 v${online_ver}..."
	fi

	pkg_name="merlinray_${arch}.tar.gz"
	mr_fetch_url "${DL_BASE}/${ver_path}/sha256sum.txt" "$work/sha256sum.txt" || {
		echo_date "下载版本 v${online_ver} 校验清单失败。"
		rm -rf "$work"
		return 1
	}
	expected_sha=$(awk -v f="$pkg_name" '$2 == f || $2 == "*"f {print $1; exit}' "$work/sha256sum.txt")
	case "$expected_sha" in
		[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]*) ;;
		*)
			echo_date "未在校验清单中找到 ${pkg_name} 的 SHA-256 摘要。"
			rm -rf "$work"
			return 1
			;;
	esac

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
	/bin/sh /tmp/merlinray/install.sh
}

case "$1" in
	upgrade) install_release_version "latest" ;;
	rollback) install_release_version "$2" ;;
	*)
		case "$2" in
			upgrade) mr_rpc_run "$1" install_release_version "latest" ;;
			rollback) mr_rpc_run "$1" install_release_version "$(mr_get mr_target_ver)" ;;
		esac
		;;
esac
