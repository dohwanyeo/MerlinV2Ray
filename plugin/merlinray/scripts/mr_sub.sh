#!/bin/sh
# MerlinV2Ray atomic subscription parser (same-FS staging, verified commits, schema migration & reload)

. /koolshare/scripts/mr_base.sh

BUILT_NODE_ID=""
BUILT_NODE_HOST=""
BUILT_NODE_NAME=""
BUILT_NODE_FP=""

parse_single_uri() {
	uri="$1"
	idx="$2"
	sysca_def="$(mr_get mr_tls_system_ca)"
	sysca_sup="0"
	if [ -x "$MR_XRAY_BIN" ]; then
		xv=$("$MR_XRAY_BIN" version 2>/dev/null | awk 'NR==1 {print $2}')
		case "$xv" in 26.*|27.*|28.*|29.*) sysca_sup="1" ;; esac
	fi
	case "$uri" in
		vless://*)
			printf '%s\n' "$uri" | awk -v idx="$idx" -v sysca_def="$sysca_def" -v sysca_sup="$sysca_sup" '
			function init_hex(   i) {
				for (i = 0; i < 10; i++) hex[sprintf("%d", i)] = i
				hex["a"]=10; hex["b"]=11; hex["c"]=12; hex["d"]=13; hex["e"]=14; hex["f"]=15
				hex["A"]=10; hex["B"]=11; hex["C"]=12; hex["D"]=13; hex["E"]=14; hex["F"]=15
			}
			function urldecode(s,   out, i, c, h1, h2) {
				out = ""
				i = 1
				while (i <= length(s)) {
					c = substr(s, i, 1)
					if (c == "+") {
						out = out " "
						i++
					} else if (c == "%" && i + 2 <= length(s)) {
						h1 = substr(s, i + 1, 1)
						h2 = substr(s, i + 2, 1)
						if ((h1 in hex) && (h2 in hex)) {
							out = out sprintf("%c", hex[h1] * 16 + hex[h2])
							i += 3
						} else {
							out = out c
							i++
						}
					} else {
						out = out c
						i++
					}
				}
				return out
			}
			function jesc(s,   t) {
				t = s
				gsub(/\\/, "\\\\", t)
				gsub(/"/, "\\\"", t)
				gsub(/\r/, "", t)
				gsub(/\n/, " ", t)
				gsub(/\t/, " ", t)
				return t
			}
			BEGIN { init_hex() }
			{
				raw = substr($0, 9)
				gsub(/\r/, "", raw)
				remark = ""
				p = index(raw, "#")
				if (p > 0) {
					remark = urldecode(substr(raw, p + 1))
					raw = substr(raw, 1, p - 1)
				}
				query = ""
				p = index(raw, "?")
				if (p > 0) {
					query = substr(raw, p + 1)
					raw = substr(raw, 1, p - 1)
				}
				p = index(raw, "@")
				if (p == 0) exit 1
				uuid = urldecode(substr(raw, 1, p - 1))
				hostport = substr(raw, p + 1)
				if (substr(hostport, 1, 1) == "[") {
					rb = index(hostport, "]")
					host = substr(hostport, 2, rb - 2)
					port = substr(hostport, rb + 2)
				} else {
					cp = index(hostport, ":")
					if (cp == 0) exit 1
					host = substr(hostport, 1, cp - 1)
					port = substr(hostport, cp + 1)
				}
				slash = index(port, "/")
				if (slash > 0) port = substr(port, 1, slash - 1)
				if (port !~ /^[0-9]+$/ || uuid == "" || host == "") exit 1

				n = split(query, qarr, "&")
				for (i = 1; i <= n; i++) {
					eq = index(qarr[i], "=")
					if (eq > 0) {
						k = substr(qarr[i], 1, eq - 1)
						v = urldecode(substr(qarr[i], eq + 1))
						qp[k] = v
						qplc[tolower(k)] = v
					}
				}
				net = (qp["type"] != "" ? qp["type"] : "tcp")
				if (net == "httpupgrade" || net == "xhttp" || net == "splithttp" || net == "ws" || net == "grpc" || net == "tcp") {
					if (net == "splithttp") net = "xhttp"
				} else {
					net = "tcp"
				}
				sec = (qp["security"] != "" ? qp["security"] : "none")
				enc = (qp["encryption"] != "" ? qp["encryption"] : "none")
				flow = qp["flow"]
				sni = (qp["sni"] != "" ? qp["sni"] : (qp["host"] != "" ? qp["host"] : host))
				fp = (qp["fp"] != "" ? qp["fp"] : "chrome")
				pbk = qp["pbk"]
				sid = qp["sid"]
				spx = (qp["spx"] != "" ? qp["spx"] : "/")
				path = (qp["path"] != "" ? qp["path"] : "/")
				whost = qp["host"]
				svc = (qp["serviceName"] != "" ? qp["serviceName"] : qp["path"])
				alpn = qp["alpn"]
				if (remark == "") remark = "VLESS-" host ":" port
				ins1 = tolower(qplc["allowinsecure"])
				ins2 = tolower(qplc["insecure"])
				ins3 = tolower(qplc["skip-cert-verify"])
				ins4 = tolower(qplc["skipcertverify"])
				ins5 = tolower(qplc["tlsallowinsecure"])
				if ((ins1 != "" && ins1 != "0" && ins1 != "false" && ins1 != "no") || (ins2 != "" && ins2 != "0" && ins2 != "false" && ins2 != "no") || (ins3 != "" && ins3 != "0" && ins3 != "false" && ins3 != "no") || (ins4 != "" && ins4 != "0" && ins4 != "false" && ins4 != "no") || (ins5 != "" && ins5 != "0" && ins5 != "false" && ins5 != "no")) {
					printf "%s\n", jesc(remark)
					exit 2
				}

				stream = "\"network\":\"" jesc(net) "\",\"security\":\"" jesc(sec) "\""
				if (sec == "reality") {
					stream = stream ",\"realitySettings\":{\"serverName\":\"" jesc(sni) "\",\"fingerprint\":\"" jesc(fp) "\",\"publicKey\":\"" jesc(pbk) "\",\"shortId\":\"" jesc(sid) "\",\"spiderX\":\"" jesc(spx) "\"}"
				} else if (sec == "tls") {
					tls_extra = ""
					if (alpn != "") {
						an = split(alpn, aarr, ",")
						alist = ""
						for (ai = 1; ai <= an; ai++) {
							alist = alist (ai > 1 ? "," : "") "\"" jesc(aarr[ai]) "\""
						}
						tls_extra = ",\"alpn\":[" alist "]"
					}
					if (sysca_sup == "1" && (qp["useSystemCA"] == "1" || qp["useSystemCA"] == "true" || sysca_def == "1")) {
						tls_extra = tls_extra ",\"useSystemCA\":true"
					}
					stream = stream ",\"tlsSettings\":{\"serverName\":\"" jesc(sni) "\",\"fingerprint\":\"" jesc(fp) "\",\"allowInsecure\":false" tls_extra "}"
				}
				if (net == "ws") {
					hobj = (whost != "" ? ",\"headers\":{\"Host\":\"" jesc(whost) "\"}" : "")
					stream = stream ",\"wsSettings\":{\"path\":\"" jesc(path) "\"" hobj "}"
				} else if (net == "grpc") {
					stream = stream ",\"grpcSettings\":{\"serviceName\":\"" jesc(svc) "\"}"
				} else if (net == "xhttp") {
					stream = stream ",\"xhttpSettings\":{\"path\":\"" jesc(path) "\",\"host\":\"" jesc(whost) "\"}"
				} else if (net == "httpupgrade") {
					stream = stream ",\"httpupgradeSettings\":{\"path\":\"" jesc(path) "\",\"host\":\"" jesc(whost) "\"}"
				}

				flow_kv = (flow != "" ? ",\"flow\":\"" jesc(flow) "\"" : "")
				ob = "{\"tag\":\"proxy\",\"protocol\":\"vless\",\"settings\":{\"vnext\":[{\"address\":\"" jesc(host) "\",\"port\":" port ",\"users\":[{\"id\":\"" jesc(uuid) "\",\"encryption\":\"" jesc(enc) "\"" flow_kv "}]}]},\"streamSettings\":{" stream "}}"
				printf "%d\tvless\t%s\t%s\t%s\t%s\n", idx, jesc(remark), jesc(host), port, ob
			}'
			;;
		vmess://*)
			b64_part=${uri#vmess://}
			b64_part=${b64_part%%#*}
			decoded=$(printf '%s' "$b64_part" | mr_b64_decode)
			[ -z "$decoded" ] && return 1
			printf '%s\n' "$decoded" | awk -v idx="$idx" -v sysca_def="$sysca_def" -v sysca_sup="$sysca_sup" '
			function jesc(s,   t) {
				t = s
				gsub(/\\/, "\\\\", t)
				gsub(/"/, "\\\"", t)
				gsub(/\r/, "", t)
				gsub(/\n/, " ", t)
				gsub(/\t/, " ", t)
				return t
			}
			function jval(src, key,   pat, rest, out, i, c, esc) {
				pat = "\"" key "\"[ \t\r\n]*:[ \t\r\n]*"
				if (!match(src, pat)) return ""
				rest = substr(src, RSTART + RLENGTH)
				if (substr(rest, 1, 1) == "\"") {
					out = ""
					esc = 0
					for (i = 2; i <= length(rest); i++) {
						c = substr(rest, i, 1)
						if (esc) {
							out = out c
							esc = 0
						} else if (c == "\\") {
							esc = 1
						} else if (c == "\"") {
							break
						} else {
							out = out c
						}
					}
					return out
				} else {
					if (match(rest, /^[^,}\r\n \t]+/)) {
						return substr(rest, RSTART, RLENGTH)
					}
				}
				return ""
			}
			function jval_ci(src, key_lc,   lsrc, pat, rest, out, i, c, esc) {
				lsrc = tolower(src)
				pat = "\"" key_lc "\"[ \t\r\n]*:[ \t\r\n]*"
				if (!match(lsrc, pat)) return ""
				rest = substr(src, RSTART + RLENGTH)
				if (substr(rest, 1, 1) == "\"") {
					out = ""
					esc = 0
					for (i = 2; i <= length(rest); i++) {
						c = substr(rest, i, 1)
						if (esc) { out = out c; esc = 0 }
						else if (c == "\\") { esc = 1 }
						else if (c == "\"") { break }
						else { out = out c }
					}
					return out
				} else if (match(rest, /^[^,}\r\n \t]+/)) {
					return substr(rest, RSTART, RLENGTH)
				}
				return ""
			}
			BEGIN { full = "" }
			{ full = full " " $0 }
			END {
				host = jval(full, "add")
				port = jval(full, "port")
				uuid = jval(full, "id")
				aid = jval(full, "aid")
				scy = jval(full, "scy")
				net = jval(full, "net")
				tls = jval(full, "tls")
				sni = jval(full, "sni")
				whost = jval(full, "host")
				path = jval(full, "path")
				remark = jval(full, "ps")
				fp = jval(full, "fp")
				if (host == "" || uuid == "" || port !~ /^[0-9]+$/) exit 1
				if (aid !~ /^[0-9]+$/) aid = "0"
				if (scy == "") scy = "auto"
				if (net == "") net = "tcp"
				if (path == "") path = "/"
				if (fp == "") fp = "chrome"
				sec = (tls == "tls" ? "tls" : "none")
				if (sni == "") sni = (whost != "" ? whost : host)
				if (remark == "") remark = "VMess-" host ":" port
				vins1 = tolower(jval_ci(full, "allowinsecure"))
				vins2 = tolower(jval_ci(full, "insecure"))
				vins3 = tolower(jval_ci(full, "skip-cert-verify"))
				vins4 = tolower(jval_ci(full, "skipcertverify"))
				vins5 = tolower(jval_ci(full, "tlsallowinsecure"))
				if ((vins1 != "" && vins1 != "0" && vins1 != "false" && vins1 != "no") || (vins2 != "" && vins2 != "0" && vins2 != "false" && vins2 != "no") || (vins3 != "" && vins3 != "0" && vins3 != "false" && vins3 != "no") || (vins4 != "" && vins4 != "0" && vins4 != "false" && vins4 != "no") || (vins5 != "" && vins5 != "0" && vins5 != "false" && vins5 != "no")) {
					printf "%s\n", jesc(remark)
					exit 2
				}

				stream = "\"network\":\"" jesc(net) "\",\"security\":\"" jesc(sec) "\""
				if (sec == "tls") {
					vm_sysca = ""
					if (sysca_sup == "1" && (jval(full, "useSystemCA") == "1" || jval(full, "useSystemCA") == "true" || sysca_def == "1")) {
						vm_sysca = ",\"useSystemCA\":true"
					}
					stream = stream ",\"tlsSettings\":{\"serverName\":\"" jesc(sni) "\",\"fingerprint\":\"" jesc(fp) "\",\"allowInsecure\":false" vm_sysca "}"
				}
				if (net == "ws") {
					hobj = (whost != "" ? ",\"headers\":{\"Host\":\"" jesc(whost) "\"}" : "")
					stream = stream ",\"wsSettings\":{\"path\":\"" jesc(path) "\"" hobj "}"
				} else if (net == "grpc") {
					stream = stream ",\"grpcSettings\":{\"serviceName\":\"" jesc(path) "\"}"
				}
				ob = "{\"tag\":\"proxy\",\"protocol\":\"vmess\",\"settings\":{\"vnext\":[{\"address\":\"" jesc(host) "\",\"port\":" port ",\"users\":[{\"id\":\"" jesc(uuid) "\",\"alterId\":" aid ",\"security\":\"" jesc(scy) "\"}]}]},\"streamSettings\":{" stream "}}"
				printf "%d\tvmess\t%s\t%s\t%s\t%s\n", idx, jesc(remark), jesc(host), port, ob
			}'
			;;
		ss://*)
			rest=${uri#ss://}
			remark=""
			case "$rest" in
				*#*)
					remark=${rest#*#}
					rest=${rest%%#*}
					;;
			esac
			rest=${rest%%\?*}
			case "$rest" in
				*@*)
					userinfo_b64=${rest%@*}
					hostport=${rest##*@}
					case "$userinfo_b64" in
						*:*) userinfo="$userinfo_b64" ;;
						*) userinfo=$(printf '%s' "$userinfo_b64" | mr_b64_decode) ;;
					esac
					;;
				*)
					decoded_all=$(printf '%s' "$rest" | mr_b64_decode)
					userinfo=${decoded_all%@*}
					hostport=${decoded_all##*@}
					;;
			esac
			method=${userinfo%%:*}
			password=${userinfo#*:}
			host=${hostport%:*}
			port=${hostport##*:}
			port=${port%%/*}
			if [ -z "$method" ] || [ -z "$password" ] || [ -z "$host" ] || [ -z "$port" ]; then
				return 1
			fi
			printf '%s\t%s\t%s\t%s\t%s\n' "$method" "$password" "$host" "$port" "$remark" | awk -F '\t' -v idx="$idx" '
			function init_hex(   i) {
				for (i = 0; i < 10; i++) hex[sprintf("%d", i)] = i
				hex["a"]=10; hex["b"]=11; hex["c"]=12; hex["d"]=13; hex["e"]=14; hex["f"]=15
				hex["A"]=10; hex["B"]=11; hex["C"]=12; hex["D"]=13; hex["E"]=14; hex["F"]=15
			}
			function urldecode(s,   out, i, c, h1, h2) {
				out = ""; i = 1
				while (i <= length(s)) {
					c = substr(s, i, 1)
					if (c == "%" && i + 2 <= length(s)) {
						h1 = substr(s, i + 1, 1); h2 = substr(s, i + 2, 1)
						if ((h1 in hex) && (h2 in hex)) { out = out sprintf("%c", hex[h1] * 16 + hex[h2]); i += 3; continue }
					}
					out = out c; i++
				}
				return out
			}
			function jesc(s,   t) {
				t = s
				gsub(/\\/, "\\\\", t); gsub(/"/, "\\\"", t); gsub(/\r/, "", t); gsub(/\n/, " ", t); gsub(/\t/, " ", t)
				return t
			}
			BEGIN { init_hex() }
			{
				m = $1; pw = urldecode($2); h = $3; pt = $4; rm = urldecode($5)
				if (pt !~ /^[0-9]+$/) exit 1
				if (rm == "") rm = "SS-" h ":" pt
				ob = "{\"tag\":\"proxy\",\"protocol\":\"shadowsocks\",\"settings\":{\"servers\":[{\"address\":\"" jesc(h) "\",\"port\":" pt ",\"method\":\"" jesc(m) "\",\"password\":\"" jesc(pw) "\"}]}}"
				printf "%d\tss\t%s\t%s\t%s\t%s\n", idx, jesc(rm), jesc(h), pt, ob
			}'
			;;
		*)
			return 1
			;;
	esac
}

build_xray_config_from_tsv() {
	tsv_src="$1"
	target_id="$2"
	out_cfg="$3"
	allow_fallback="${4:-1}"
	[ -s "$tsv_src" ] || { echo_date "节点列表为空，请先同步订阅或导入节点链接。"; return 1; }
	if [ -z "$target_id" ]; then
		target_id=$(mr_get mr_active_node)
	fi
	line=""
	if [ -n "$target_id" ]; then
		line=$(awk -F '\t' -v id="$target_id" '$1 == id {print; found=1; exit} END {if (!found) exit 1}' "$tsv_src" 2>/dev/null || true)
	fi
	if [ -z "$line" ]; then
		if [ "$allow_fallback" != "1" ]; then
			echo_date "指定节点 #${target_id:-unknown} 不存在或因要求关闭 TLS 证书校验已被拒绝，保持现有可用配置。"
			return 1
		fi
		line=$(sed -n '1p' "$tsv_src")
		target_id=$(printf '%s' "$line" | awk -F '\t' '{print $1}')
	fi
	[ -z "$line" ] && { echo_date "未找到有效节点配置。"; return 1; }

	outbound_json=$(printf '%s\n' "$line" | awk -F '\t' '{print $6}')
	node_proto=$(printf '%s\n' "$line" | awk -F '\t' '{print $2}')
	node_host=$(printf '%s\n' "$line" | awk -F '\t' '{print $4}')
	node_name=$(printf '%s\n' "$line" | awk -F '\t' '{print $3}')

	if mr_has_insecure_tls_setting "$outbound_json"; then
		echo_date "拒绝写入降低 TLS 证书校验的节点配置（节点：${node_name}），已保留现有可用配置。"
		return 1
	fi

	cat >"$out_cfg" <<EOF || { rm -f "$out_cfg"; return 1; }
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "tag": "tproxy-redir",
      "listen": "0.0.0.0",
      "port": ${MR_REDIR_PORT},
      "protocol": "dokodemo-door",
      "settings": {
        "network": "tcp,udp",
        "followRedirect": true
      },
      "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls", "quic"],
        "routeOnly": true
      }
    },
    {
      "tag": "local-socks",
      "listen": "127.0.0.1",
      "port": ${MR_SOCKS_PORT},
      "protocol": "socks",
      "settings": {
        "auth": "noauth",
        "udp": true
      }
    },
    {
      "tag": "dns-tunnel",
      "listen": "127.0.0.1",
      "port": ${MR_TRUST_DNS_PORT},
      "protocol": "dokodemo-door",
      "settings": {
        "address": "8.8.8.8",
        "port": 53,
        "network": "tcp,udp"
      }
    }
  ],
  "outbounds": [
    ${outbound_json},
    {
      "tag": "direct",
      "protocol": "freedom",
      "settings": {}
    },
    {
      "tag": "block",
      "protocol": "blackhole",
      "settings": {}
    }
  ],
  "routing": {
    "domainStrategy": "AsIs",
    "rules": [
      {
        "type": "field",
        "inboundTag": ["dns-tunnel"],
        "outboundTag": "proxy"
      },
      {
        "type": "field",
        "ip": ["127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"],
        "outboundTag": "direct"
      }
    ]
  }
}
EOF

	if ! mr_verify_xray_schema "$out_cfg"; then
		rm -f "$out_cfg"
		echo_date "生成的 Xray 配置缺少必要隧道入站结构。"
		return 1
	fi

	if [ -x "$MR_XRAY_BIN" ] && [ "${MR_PROBE_NO_TEST:-0}" != "1" ]; then
		if ! "$MR_XRAY_BIN" run -test -c "$out_cfg" >/dev/null 2>&1; then
			echo_date "Xray 配置预检未通过（节点：${node_name}），已拒绝覆盖现有节点列表与运行配置。"
			rm -f "$out_cfg"
			return 1
		fi
	fi

	BUILT_NODE_ID="$target_id"
	BUILT_NODE_HOST="$node_host"
	BUILT_NODE_NAME="$node_name"
	BUILT_NODE_FP=$(mr_str_sha256 "$(mr_norm_outbound_identity "$outbound_json")" || true)
	BUILT_NODE_ROT_FP=$(mr_rotation_skeleton_fp "$node_proto" "$node_name" "$outbound_json" || true)
	return 0
}

mr_norm_outbound_identity() {
	printf '%s' "$1" | awk '{
		gsub(/,"useSystemCA":(true|false)/, "")
		gsub(/"useSystemCA":(true|false),/, "")
		printf "%s", $0
	}'
}

mr_extract_cfg_proxy_outbound() {
	ecp_cfg="$1"
	[ -s "$ecp_cfg" ] || return 1
	ecp_line=$(sed -n 's/^[ \t]*\({"tag":"proxy".*}\)[ \t,]*$/\1/p' "$ecp_cfg" 2>/dev/null | sed -n '1p')
	if [ -n "$ecp_line" ]; then
		printf '%s\n' "$ecp_line"
		return 0
	fi
	if type python3 >/dev/null 2>&1; then
		python3 - "$ecp_cfg" <<'PY' 2>/dev/null || return 1
import json, sys
cfg = json.load(open(sys.argv[1], "r", encoding="utf-8"))
for ob in cfg.get("outbounds", []):
    if isinstance(ob, dict) and ob.get("tag") == "proxy":
        print(json.dumps(ob, ensure_ascii=False, separators=(",", ":")))
        sys.exit(0)
sys.exit(1)
PY
		return $?
	fi
	return 1
}

mr_tbl_commit_fail_msg() {
	if [ "${MR_TBL_COMMIT_STAGE:-}" = "ver_stuck" ]; then
		echo_date "无法清除 DBus 中旧的节点列表版本标识，已停止发布新节点列表并保留上一份完整列表快照；面板将按节点表权威版本禁用切换，请检查路由器存储后重新同步订阅！"
	else
		echo_date "写入节点列表摘要至 DBus 未完成，已置空节点列表版本标识以禁用旧列表操作，请重新同步订阅刷新列表！"
	fi
}

mr_commit_node_table_dbus() {
	cnt_list="$1"
	cnt_count="$2"
	cnt_ver="$3"
	MR_TBL_COMMIT_STAGE=""
	# Fail closed: never publish a new list or count until the old version marker is verifiably gone
	if ! mr_del_checked mr_node_list_ver; then
		dbus remove mr_node_list_ver >/dev/null 2>&1 || true
		if [ -n "$(mr_get mr_node_list_ver)" ]; then
			MR_TBL_COMMIT_STAGE="ver_stuck"
			return 1
		fi
	fi
	if ! mr_set_checked mr_node_list "$cnt_list"; then
		MR_TBL_COMMIT_STAGE="list"
		mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
		return 1
	fi
	if ! mr_set_checked mr_node_count "$cnt_count"; then
		MR_TBL_COMMIT_STAGE="count"
		mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
		return 1
	fi
	if ! mr_set_checked mr_node_list_ver "$cnt_ver"; then
		MR_TBL_COMMIT_STAGE="ver"
		mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
		return 1
	fi
	return 0
}

mr_commit_active_node_dbus() {
	can_tsv="$1"
	can_id="$2"
	can_host="$3"
	can_name="$4"
	can_fp="$5"
	can_rot_fp="$6"
	can_other_fps=$(mr_calc_other_fps "$can_tsv" "$can_id")
	mr_clear_reselect_required || return 1
	mr_set_checked mr_active_node "$can_id" || return 1
	mr_set_checked mr_active_host "$can_host" || return 1
	mr_set_checked mr_active_name "$can_name" || return 1
	if [ -n "$can_fp" ]; then
		mr_set_checked mr_active_fp "$can_fp" || return 1
	else
		mr_del_checked mr_active_fp || return 1
	fi
	if [ -n "$can_rot_fp" ]; then
		mr_set_checked mr_active_rot_fp "$can_rot_fp" || return 1
	else
		mr_del_checked mr_active_rot_fp || return 1
	fi
	if [ -n "$can_other_fps" ]; then
		mr_set_checked mr_prior_other_fps "$can_other_fps" || return 1
	fi
	return 0
}

mr_probe_tsv_row_cfg_sha() {
	(
		ptr_tsv="$1"
		ptr_id="$2"
		[ -s "$ptr_tsv" ] && [ -n "$ptr_id" ] || exit 1
		ptr_tmp="/tmp/.mr_probe_cfg.$$.${ptr_id}.json"
		MR_PROBE_NO_TEST="1"
		if build_xray_config_from_tsv "$ptr_tsv" "$ptr_id" "$ptr_tmp" "0" >/dev/null 2>&1; then
			ptr_sha=$(mr_sha256 "$ptr_tmp" 2>/dev/null || true)
			rm -f "$ptr_tmp" >/dev/null 2>&1 || true
			[ -n "$ptr_sha" ] && { printf '%s\n' "$ptr_sha"; exit 0; }
		fi
		rm -f "$ptr_tmp" >/dev/null 2>&1 || true
		exit 1
	)
}

mr_find_tsv_row_by_loaded_sha() {
	(
		ftl_tsv="$1"
		ftl_sha="$2"
		[ -s "$ftl_tsv" ] && [ -n "$ftl_sha" ] || exit 1
		ftl_cnt=0
		ftl_hit=""
		while IFS='	' read -r ftl_id _ftl_rest; do
			[ -n "$ftl_id" ] || continue
			ftl_cand=$(mr_probe_tsv_row_cfg_sha "$ftl_tsv" "$ftl_id" || true)
			if [ -n "$ftl_cand" ] && [ "$ftl_cand" = "$ftl_sha" ]; then
				ftl_cnt=$((ftl_cnt + 1))
				ftl_hit="$ftl_id"
			fi
		done <"$ftl_tsv"
		if [ "$ftl_cnt" -eq 1 ] && [ -n "$ftl_hit" ]; then
			printf '%s\n' "$ftl_hit"
			exit 0
		fi
		exit 1
	)
}

mr_enter_reselect_state() {
	ers_tsv_src="$1"
	ers_json="$2"
	ers_cnt="$3"
	ers_ver="$4"
	mr_mark_reselect_required || true
	ers_tbl_ok="1"
	if [ -n "$ers_tsv_src" ] && [ -s "$ers_tsv_src" ]; then
		if commit_staged_file "$ers_tsv_src" "$MR_NODES_TSV"; then
			if ! mr_commit_node_table_dbus "$ers_json" "$ers_cnt" "$ers_ver"; then
				ers_tbl_ok="0"
			fi
		else
			mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
			ers_tbl_ok="0"
		fi
	else
		rm -f "$MR_NODES_TSV" >/dev/null 2>&1 || true
		if ! mr_commit_node_table_dbus "[]" "0" "v1:empty"; then
			ers_tbl_ok="0"
		fi
	fi
	rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true
	mr_del mr_active_node
	mr_del mr_active_host
	mr_del mr_active_name
	mr_del mr_active_fp
	mr_del mr_active_rot_fp
	mr_del mr_prior_other_fps
	mr_del mr_applied_hash
	mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
	mr_stop_proxy_for_reselect
	if [ "$ers_tbl_ok" != "1" ]; then
		mr_tbl_commit_fail_msg
	fi
}

# Background-only reconciliation (cron sync and watchdog). The running Xray process and its loaded
# digest are authoritative over a lagging xray.json and lagging DBus active-node records. It is never
# used on explicit user selection, start or reload paths.
# rc 0: consistent or repaired without restarting Xray
# rc 1: nothing to reconcile (disabled, reselect pending, no live process or no loaded digest)
# rc 2: conflict that cannot be resolved uniquely, keep the running connection untouched
# rc 3: runtime digest matches no candidate row and no valid conflicting disk config (legacy reload allowed)
mr_live_reconcile() {
	[ "$(mr_get mr_enable)" = "1" ] || return 1
	mr_is_reselect_required && return 1
	lr_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	lr_loaded=$(mr_get mr_loaded_cfg_hash)
	[ -n "$lr_xpid" ] && [ -n "$lr_loaded" ] && [ -s "$MR_NODES_TSV" ] || return 1
	lr_disk=""
	[ -s "$MR_XRAY_JSON" ] && lr_disk=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null || true)
	lr_act=$(mr_get mr_active_node)
	lr_act_sha=""
	lr_probe="/tmp/.mr_live_probe.$$.json"
	lr_live_id=""
	if [ -n "$lr_act" ]; then
		MR_PROBE_NO_TEST="1"
		if build_xray_config_from_tsv "$MR_NODES_TSV" "$lr_act" "$lr_probe" "0" >/dev/null 2>&1; then
			lr_act_sha=$(mr_sha256 "$lr_probe" 2>/dev/null || true)
			if [ -n "$lr_act_sha" ] && [ "$lr_act_sha" = "$lr_loaded" ]; then
				lr_live_id="$lr_act"
			fi
		fi
		MR_PROBE_NO_TEST="0"
	fi
	if [ -z "$lr_live_id" ]; then
		rm -f "$lr_probe" >/dev/null 2>&1 || true
		lr_live_id=$(mr_find_tsv_row_by_loaded_sha "$MR_NODES_TSV" "$lr_loaded" || true)
		if [ -z "$lr_live_id" ]; then
			if [ -n "$lr_disk" ] && mr_verify_xray_schema "$MR_XRAY_JSON" && [ -n "$lr_act_sha" ] && [ "$lr_disk" != "$lr_act_sha" ]; then
				echo_date "检测到当前运行连接的已加载配置无法在节点表中唯一确认，且磁盘配置与活动节点记录互相冲突，已保持现有连接不重启，请手动重新选择节点以消除冲突！"
				return 2
			fi
			return 3
		fi
		MR_PROBE_NO_TEST="1"
		if ! build_xray_config_from_tsv "$MR_NODES_TSV" "$lr_live_id" "$lr_probe" "0" >/dev/null 2>&1; then
			MR_PROBE_NO_TEST="0"
			rm -f "$lr_probe" >/dev/null 2>&1 || true
			return 2
		fi
		MR_PROBE_NO_TEST="0"
		lr_tmp_sha=$(mr_sha256 "$lr_probe" 2>/dev/null || true)
		if [ -z "$lr_tmp_sha" ] || [ "$lr_tmp_sha" != "$lr_loaded" ]; then
			rm -f "$lr_probe" >/dev/null 2>&1 || true
			return 2
		fi
	fi
	lr_fixed=""
	if [ "$lr_disk" != "$lr_loaded" ]; then
		lr_stage="$MR_DIR/.xray.live.$$.json"
		if ! cp -f "$lr_probe" "$lr_stage" >/dev/null 2>&1 || ! commit_staged_file "$lr_stage" "$MR_XRAY_JSON"; then
			rm -f "$lr_probe" "$lr_stage" >/dev/null 2>&1 || true
			return 2
		fi
		rm -f "$lr_probe" >/dev/null 2>&1 || true
		lr_fixed="磁盘配置"
	else
		rm -f "$lr_probe" >/dev/null 2>&1 || true
	fi
	lr_want_other=$(mr_calc_other_fps "$MR_NODES_TSV" "$BUILT_NODE_ID")
	if [ "$lr_act" != "$lr_live_id" ] || [ "$(mr_get mr_active_fp)" != "$BUILT_NODE_FP" ] || [ "$(mr_get mr_active_rot_fp)" != "$BUILT_NODE_ROT_FP" ] || [ "$(mr_get mr_active_host)" != "$BUILT_NODE_HOST" ] || [ "$(mr_get mr_active_name)" != "$BUILT_NODE_NAME" ] || { [ -n "$lr_want_other" ] && [ "$(mr_get mr_prior_other_fps)" != "$lr_want_other" ]; }; then
		if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP"; then
			echo_date "以运行中连接为准修复活动节点记录时 DBus 写入未完成，已保持现有连接不重启。"
			return 2
		fi
		lr_fixed="${lr_fixed:+${lr_fixed}与}活动节点记录"
	fi
	if [ -n "$lr_fixed" ]; then
		echo_date "检测到${lr_fixed}落后于当前运行连接，已以运行中的节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] 为准修复，未重启代理进程，现有连接保持不变。"
	fi
	return 0
}

mr_table_ver_cached() {
	if [ ! -s "$MR_NODES_TSV" ]; then
		printf 'v1:empty\n'
		return 0
	fi
	tv_sha=$(mr_sha256 "$MR_NODES_TSV" 2>/dev/null || true)
	tv_cache="/tmp/.merlinray_table_ver"
	if [ -n "$tv_sha" ] && [ -f "$tv_cache" ]; then
		tv_c_sha=""
		tv_c_ver=""
		read -r tv_c_sha tv_c_ver <"$tv_cache" 2>/dev/null || true
		if [ "$tv_c_sha" = "$tv_sha" ] && [ -n "$tv_c_ver" ]; then
			printf '%s\n' "$tv_c_ver"
			return 0
		fi
	fi
	mr_build_node_summary_and_ver "$MR_NODES_TSV"
	if [ -n "$tv_sha" ]; then
		printf '%s %s\n' "$tv_sha" "$NODE_LIST_VER" >"${tv_cache}.$$" 2>/dev/null && mv -f "${tv_cache}.$$" "$tv_cache" 2>/dev/null || rm -f "${tv_cache}.$$" >/dev/null 2>&1 || true
	fi
	printf '%s\n' "$NODE_LIST_VER"
}

mr_mask_outbound_addr() {
	printf '%s' "$1" | awk '{
		gsub(/,"useSystemCA":(true|false)/, "")
		gsub(/"useSystemCA":(true|false),/, "")
		gsub(/"address":"([^"\\]|\\.)*"/, "\"address\":\"*\"")
		printf "%s", $0
	}'
}

mr_rotation_skeleton_fp() {
	rsf_pr="$1"
	rsf_nm="$2"
	rsf_ob="$3"
	[ -n "$rsf_nm" ] && [ -n "$rsf_ob" ] || return 1
	rsf_masked=$(mr_mask_outbound_addr "$rsf_ob")
	mr_str_sha256 "${rsf_pr}	${rsf_nm}	${rsf_masked}"
}

mr_node_row_uid() {
	nru_pr="$1"
	nru_nm="$2"
	nru_ob="$3"
	nru_nob=$(mr_norm_outbound_identity "$nru_ob")
	nru_h=$(mr_str_sha256 "${nru_pr}	${nru_nm}	${nru_nob}" || true)
	[ -n "$nru_h" ] || return 1
	nru_16="${nru_h%"${nru_h#????????????????}"}"
	printf 'u1:%s\n' "$nru_16"
}

mr_build_node_summary_and_ver() {
	bns_tsv="$1"
	NODE_SUMMARY_JSON="[]"
	NODE_LIST_VER="v1:empty"
	[ -s "$bns_tsv" ] || return 0
	bns_json="["
	bns_acc=""
	bns_sep=""
	while IFS='	' read -r b_id b_pr b_nm b_ho b_po b_ob; do
		[ -n "$b_id" ] || continue
		b_uid=$(mr_node_row_uid "$b_pr" "$b_nm" "$b_ob" || true)
		bns_json="${bns_json}${bns_sep}{\"id\":${b_id},\"proto\":\"${b_pr}\",\"name\":\"${b_nm}\",\"host\":\"${b_ho}\",\"port\":${b_po},\"uid\":\"${b_uid}\"}"
		bns_acc="${bns_acc}${bns_acc:+|}${b_id}=${b_uid}"
		bns_sep=","
	done <"$bns_tsv"
	bns_json="${bns_json}]"
	bns_vh=$(mr_str_sha256 "$bns_acc" || true)
	bns_v16="${bns_vh%"${bns_vh#????????????????}"}"
	NODE_SUMMARY_JSON="$bns_json"
	NODE_LIST_VER="v1:${bns_v16:-empty}"
}

mr_calc_other_fps() {
	cof_tsv="$1"
	cof_act="$2"
	[ -s "$cof_tsv" ] && [ -n "$cof_act" ] || { printf '\n'; return 0; }
	cof_out=""
	while IFS='	' read -r c_id _c_pr _c_nm _c_ho _c_po c_ob; do
		[ -n "$c_id" ] || continue
		[ "$c_id" = "$cof_act" ] && continue
		c_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$c_ob")" || true)
		[ -n "$c_fp" ] || continue
		case " $cof_out " in
			*" $c_fp "*) ;;
			*) cof_out="${cof_out:+$cof_out }$c_fp" ;;
		esac
	done <"$cof_tsv"
	if [ -z "$cof_out" ]; then
		printf 'NONE\n'
	else
		printf '%s\n' "$cof_out"
	fi
}

mr_verify_rpc_select_identity() {
	vrs_tsv="$1"
	vrs_id="$2"
	vrs_ver="$3"
	vrs_uid="$4"
	if [ ! -s "$vrs_tsv" ]; then
		echo_date "当前节点列表为空，请先同步订阅或导入节点链接。"
		return 1
	fi
	case "$vrs_id" in
		''|*[!0-9]*|0)
			echo_date "指定节点序号 #${vrs_id:-unknown} 无效，保持现有连接配置。"
			return 1
			;;
	esac
	if ! awk -F '\t' -v id="$vrs_id" '$1 == id {found=1; exit} END {exit(found ? 0 : 1)}' "$vrs_tsv" 2>/dev/null; then
		echo_date "指定节点 #${vrs_id} 在当前节点表中不存在，保持现有连接配置。"
		return 1
	fi
	if [ -z "$vrs_ver" ] || [ -z "$vrs_uid" ]; then
		echo_date "节点切换请求缺少列表版本或目标节点标识（可能来自未刷新的旧页面），已拒绝切换并保持原连接，请刷新面板页面后重试！"
		return 1
	fi
	case "$vrs_uid" in
		u1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) ;;
		*)
			echo_date "节点切换请求仅含显示字段或缺少完整连接参数标识，为防止误连被替换节点已拒绝切换，请先同步或刷新面板后重试！"
			return 1
			;;
	esac
	case "$vrs_ver" in
		v1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
			mr_build_node_summary_and_ver "$vrs_tsv"
			vrs_row_uid=""
			vrs_uid_cnt=0
			while IFS='	' read -r vr_id vr_pr vr_nm _vr_ho _vr_po vr_ob; do
				[ -n "$vr_id" ] || continue
				vr_u=$(mr_node_row_uid "$vr_pr" "$vr_nm" "$vr_ob" || true)
				[ "$vr_id" = "$vrs_id" ] && vrs_row_uid="$vr_u"
				[ "$vr_u" = "$vrs_uid" ] && vrs_uid_cnt=$((vrs_uid_cnt + 1))
			done <"$vrs_tsv"
			if [ "$vrs_ver" != "$NODE_LIST_VER" ] || [ "$vrs_row_uid" != "$vrs_uid" ]; then
				echo_date "节点列表已在后台更新（旧页面版本或行号与当前节点表不匹配），为防止误连其他节点已拒绝切换，请刷新面板后重新选择！"
				return 1
			fi
			if [ "$vrs_uid_cnt" -ne 1 ]; then
				echo_date "目标节点在当前节点表中存在重复连接项（标识不唯一），已拒绝切换并保持原连接，请先清理重复节点并刷新面板！"
				return 1
			fi
			return 0
			;;
		*)
			echo_date "节点切换请求版本校验无效或仅含显示摘要，已拒绝切换并保持原连接，请先同步或刷新面板后重新选择！"
			return 1
			;;
	esac
}

mr_stop_proxy_for_reselect() {
	STOP_DNS_RESTORE_FAILED="0"
	if [ "$(mr_get mr_enable)" = "1" ]; then
		if ! /bin/sh /koolshare/scripts/mr_config.sh stop; then
			STOP_DNS_RESTORE_FAILED="1"
		fi
	fi
	if [ "$(mr_get mr_dns_restore_failed)" = "1" ]; then
		STOP_DNS_RESTORE_FAILED="1"
	fi
}

resolve_active_identity_in_tsv() {
	rai_tsv="$1"
	rai_old_tsv="$2"
	rai_prev_id="$3"
	rai_ob="$4"
	rai_fp="$5"
	rai_name="$6"
	rai_proto="$7"
	rai_rot_fp="$8"
	rai_prior_other_fps="${9:-$(mr_get mr_prior_other_fps)}"
	[ -s "$rai_tsv" ] || { printf 'missing\n'; return 1; }
	if [ -n "$rai_ob" ] && [ -n "$rai_old_tsv" ] && [ -s "$rai_old_tsv" ]; then
		rai_res=$(RAI_OB="$rai_ob" RAI_NM="$rai_name" RAI_PR="$rai_proto" RAI_PID="$rai_prev_id" awk -F '\t' '
		function norm_ob(s,   t) {
			t = s
			gsub(/,"useSystemCA":(true|false)/, "", t)
			gsub(/"useSystemCA":(true|false),/, "", t)
			return t
		}
		function mask_addr(s,   t) {
			t = norm_ob(s)
			gsub(/"address":"([^"\\]|\\.)*"/, "\"address\":\"*\"", t)
			return t
		}
		BEGIN {
			ob = norm_ob(ENVIRON["RAI_OB"])
			nm = ENVIRON["RAI_NM"]
			pr = ENVIRON["RAI_PR"]
			pid = ENVIRON["RAI_PID"]
			mob = mask_addr(ob)
		}
		FNR == NR {
			if (pid != "" && $1 != pid && $6 != "") {
				prior_other[norm_ob($6)] = 1
			}
			next
		}
		{
			nob = norm_ob($6)
			if (nob == ob) {
				ob_cnt++
				ob_id = $1
				if (nm != "" && $3 == nm) {
					nm_cnt++
					nm_id = $1
				}
			}
			if (!(nob in prior_other) && nm != "" && $3 == nm && (pr == "" || $2 == pr) && mask_addr(nob) == mob) {
				rot_cnt++
				rot_id = $1
			}
		}
		END {
			if (ob_cnt == 1) printf "ok:%s\n", ob_id
			else if (ob_cnt > 1 && nm_cnt == 1) printf "ok:%s\n", nm_id
			else if (ob_cnt > 1) printf "ambiguous\n"
			else if (rot_cnt == 1) printf "ok:%s\n", rot_id
			else if (rot_cnt > 1) printf "ambiguous\n"
			else printf "missing\n"
		}' "$rai_old_tsv" "$rai_tsv" 2>/dev/null || true)
		printf '%s\n' "${rai_res:-missing}"
		return 0
	fi
	if [ -z "$rai_fp" ] && [ -n "$rai_ob" ]; then
		rai_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$rai_ob")" || true)
	fi
	if [ -z "$rai_rot_fp" ] && [ -n "$rai_ob" ] && [ -n "$rai_name" ]; then
		rai_rot_fp=$(mr_rotation_skeleton_fp "$rai_proto" "$rai_name" "$rai_ob" || true)
	fi
	if [ -n "$rai_fp" ]; then
		rai_ob_cnt=0
		rai_ob_id=""
		rai_nm_cnt=0
		rai_nm_id=""
		rai_rot_cnt=0
		rai_rot_id=""
		while IFS='	' read -r r_id r_pr r_nm _r_ho _r_po r_ob; do
			[ -n "$r_id" ] || continue
			r_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$r_ob")" || true)
			r_raw_fp=$(mr_str_sha256 "$r_ob" || true)
			if { [ -n "$r_fp" ] && [ "$r_fp" = "$rai_fp" ]; } || { [ -n "$r_raw_fp" ] && [ "$r_raw_fp" = "$rai_fp" ]; }; then
				rai_ob_cnt=$((rai_ob_cnt + 1))
				rai_ob_id="$r_id"
				if [ -n "$rai_name" ] && [ "$r_nm" = "$rai_name" ]; then
					rai_nm_cnt=$((rai_nm_cnt + 1))
					rai_nm_id="$r_id"
				fi
			fi
			if [ -n "$rai_rot_fp" ] && [ -n "$rai_prior_other_fps" ] && [ -n "$rai_name" ] && [ "$r_nm" = "$rai_name" ] && { [ -z "$rai_proto" ] || [ "$r_pr" = "$rai_proto" ]; }; then
				r_is_prior_other="0"
				if [ "$rai_prior_other_fps" != "NONE" ]; then
					case " $rai_prior_other_fps " in
						*" $r_fp "*|*" $r_raw_fp "*) r_is_prior_other="1" ;;
					esac
				fi
				if [ "$r_is_prior_other" = "0" ]; then
					r_rfp=$(mr_rotation_skeleton_fp "$r_pr" "$r_nm" "$r_ob" || true)
					if [ -n "$r_rfp" ] && [ "$r_rfp" = "$rai_rot_fp" ]; then
						rai_rot_cnt=$((rai_rot_cnt + 1))
						rai_rot_id="$r_id"
					fi
				fi
			fi
		done <"$rai_tsv"
		if [ "$rai_ob_cnt" -eq 1 ]; then
			printf 'ok:%s\n' "$rai_ob_id"
		elif [ "$rai_ob_cnt" -gt 1 ] && [ "$rai_nm_cnt" -eq 1 ]; then
			printf 'ok:%s\n' "$rai_nm_id"
		elif [ "$rai_ob_cnt" -gt 1 ]; then
			printf 'ambiguous\n'
		elif [ "$rai_rot_cnt" -eq 1 ]; then
			printf 'ok:%s\n' "$rai_rot_id"
		elif [ "$rai_rot_cnt" -gt 1 ]; then
			printf 'ambiguous\n'
		else
			printf 'missing\n'
		fi
		return 0
	fi
	printf 'missing\n'
}

commit_staged_file() {
	src_tmp="$1"
	dst_live="$2"
	exp_sha=$(mr_sha256 "$src_tmp") || return 1
	mv -f "$src_tmp" "$dst_live" || return 1
	act_sha=$(mr_sha256 "$dst_live") || return 1
	[ "$act_sha" = "$exp_sha" ] || return 1
	return 0
}

build_xray_config() {
	target_id="$1"
	if mr_is_reselect_required; then
		echo_date "原选定节点在订阅更新后已失效或存在歧义，请先手动重新选择有效节点！"
		return 1
	fi
	if [ -z "$target_id" ] && [ -z "$(mr_get mr_active_node)" ]; then
		echo_date "当前未指定已确认的活动节点，拒绝默认选用首行节点，请先手动选择合规节点！"
		return 1
	fi
	fb_mode="0"
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.build.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" "$fb_mode" || return 1
	bxc_prev_cfg="$MR_DIR/.xray.bprev.$$.json"
	bxc_had_prev="0"
	bxc_p_id=$(mr_get mr_active_node)
	bxc_p_host=$(mr_get mr_active_host)
	bxc_p_name=$(mr_get mr_active_name)
	bxc_p_fp=$(mr_get mr_active_fp)
	bxc_p_rfp=$(mr_get mr_active_rot_fp)
	bxc_p_ofps=$(mr_get mr_prior_other_fps)
	if mr_is_reselect_required; then bxc_p_req="1"; else bxc_p_req=""; fi
	if [ -f "$MR_XRAY_JSON" ]; then
		cp -f "$MR_XRAY_JSON" "$bxc_prev_cfg" || { rm -f "$cand_cfg" "$bxc_prev_cfg"; return 1; }
		bxc_had_prev="1"
	fi
	if ! commit_staged_file "$cand_cfg" "$MR_XRAY_JSON"; then
		rm -f "$cand_cfg" "$bxc_prev_cfg"
		echo_date "写入 xray.json 失败或摘要校验未通过。"
		return 1
	fi
	if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP"; then
		if [ "$bxc_had_prev" = "1" ]; then mv -f "$bxc_prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
		mr_restore_kv mr_active_node "$bxc_p_id"
		mr_restore_kv mr_active_host "$bxc_p_host"
		mr_restore_kv mr_active_name "$bxc_p_name"
		mr_restore_kv mr_active_fp "$bxc_p_fp"
		mr_restore_kv mr_active_rot_fp "$bxc_p_rfp"
		mr_restore_kv mr_prior_other_fps "$bxc_p_ofps"
		if [ "$bxc_p_req" = "1" ]; then mr_mark_reselect_required || true; else mr_restore_kv mr_reselect_required ""; fi
		rm -f "$bxc_prev_cfg"
		echo_date "写入当前节点 DBus 状态失败，已回滚配置文件并保持原状态。"
		return 1
	fi
	rm -f "$bxc_prev_cfg"
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"
	return 0
}

scrub_legacy_insecure_nodes_tsv() {
	[ -s "$MR_NODES_TSV" ] || return 0
	if ! mr_has_insecure_tls_setting "$MR_NODES_TSV"; then
		return 0
	fi
	old_sel_id=$(mr_get mr_active_node)
	old_sel_name=$(mr_get mr_active_name)
	old_sel_fp=$(mr_get mr_active_fp)
	old_sel_rot_fp=$(mr_get mr_active_rot_fp)
	old_sel_ob=""
	old_sel_proto=""
	if [ -n "$old_sel_id" ]; then
		old_sel_ob=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $6; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		old_sel_proto=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $2; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		if [ -z "$old_sel_name" ]; then
			old_sel_name=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $3; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		fi
	fi
	prev_scrub_tsv="$MR_DIR/.nodes.pre_scrub.$$.tsv"
	cp -f "$MR_NODES_TSV" "$prev_scrub_tsv" 2>/dev/null || true
	clean_tsv="$MR_DIR/.nodes.clean.$$.tsv"
	awk -F '\t' '
	tolower($6) !~ /"(allowinsecure|insecure|skip-cert-verify|skipcertverify|tlsallowinsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")/ {
		n++
		printf "%d\t%s\t%s\t%s\t%s\t%s\n", n, $2, $3, $4, $5, $6
	}' "$MR_NODES_TSV" >"$clean_tsv" || { rm -f "$clean_tsv" "$prev_scrub_tsv"; return 1; }
	if [ ! -s "$clean_tsv" ]; then
		rm -f "$clean_tsv" "$prev_scrub_tsv"
		echo_date "旧版节点表中所有节点均要求关闭 TLS 证书校验，已拒绝启用不安全节点。"
		return 1
	fi
	commit_staged_file "$clean_tsv" "$MR_NODES_TSV" || { rm -f "$clean_tsv" "$prev_scrub_tsv"; return 1; }
	new_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
	mr_build_node_summary_and_ver "$MR_NODES_TSV"
	mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$new_cnt" "$NODE_LIST_VER" || return 1
	echo_date "已从旧版节点表中剔除要求跳过 TLS 证书校验的不安全节点，保留 ${new_cnt} 个合规节点。"
	if [ -n "$old_sel_id" ] || [ -n "$old_sel_fp" ]; then
		if [ -n "$old_sel_ob" ] && mr_has_insecure_tls_setting "$old_sel_ob"; then
			rm -f "$prev_scrub_tsv"
			mr_mark_reselect_required || true
			mr_del mr_active_node; mr_del mr_active_host; mr_del mr_active_name; mr_del mr_active_fp; mr_del mr_active_rot_fp; mr_del mr_prior_other_fps
			rm -f "$MR_XRAY_JSON"
			echo_date "原选定旧版节点要求跳过 TLS 证书校验已被剔除，请手动重新选择合规节点！"
			return 1
		fi
		sc_res=$(resolve_active_identity_in_tsv "$MR_NODES_TSV" "$prev_scrub_tsv" "$old_sel_id" "$old_sel_ob" "$old_sel_fp" "$old_sel_name" "$old_sel_proto" "$old_sel_rot_fp")
		rm -f "$prev_scrub_tsv"
		case "$sc_res" in
			ok:*)
				sc_new_id=${sc_res#ok:}
				mr_set mr_active_node "$sc_new_id"
				if [ -n "$old_sel_ob" ]; then
					mr_set mr_active_fp "$(mr_str_sha256 "$(mr_norm_outbound_identity "$old_sel_ob")" || true)"
					sc_rfp=$(mr_rotation_skeleton_fp "$old_sel_proto" "$old_sel_name" "$old_sel_ob" || true)
					[ -n "$sc_rfp" ] && mr_set mr_active_rot_fp "$sc_rfp"
				fi
				sc_other_fps=$(mr_calc_other_fps "$MR_NODES_TSV" "$sc_new_id")
				[ -n "$sc_other_fps" ] && mr_set mr_prior_other_fps "$sc_other_fps"
				;;
			*)
				mr_mark_reselect_required || true
				mr_del mr_active_node; mr_del mr_active_host; mr_del mr_active_name; mr_del mr_active_fp; mr_del mr_active_rot_fp; mr_del mr_prior_other_fps
				rm -f "$MR_XRAY_JSON"
				echo_date "原选定节点在清理不安全节点后无法唯一匹配，请手动重新选择节点！"
				return 1
				;;
		esac
	else
		rm -f "$prev_scrub_tsv"
	fi
	return 0
}

ensure_node_identity_metadata() {
	enm_prev_ver=$(mr_get mr_node_list_ver)
	enm_had_v1="0"
	case "$enm_prev_ver" in
		v1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) enm_had_v1="1" ;;
	esac
	scrub_legacy_insecure_nodes_tsv || return 1
	if [ -s "$MR_NODES_TSV" ]; then
		enm_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
		mr_build_node_summary_and_ver "$MR_NODES_TSV"
		mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$enm_cnt" "$NODE_LIST_VER" || return 1
		if ! mr_is_reselect_required; then
			enm_act=$(mr_get mr_active_node)
			enm_fp_cur=$(mr_get mr_active_fp)
			enm_live_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
			enm_loaded_sha=$(mr_get mr_loaded_cfg_hash)
			enm_disk_sha=""
			enm_cfg_ob=""
			enm_cfg_fp=""
			if [ -s "$MR_XRAY_JSON" ] && mr_verify_xray_schema "$MR_XRAY_JSON"; then
				enm_disk_sha=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null || true)
				enm_cfg_ob=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
				[ -n "$enm_cfg_ob" ] && enm_cfg_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$enm_cfg_ob")" || true)
			fi
			enm_row_line=""
			enm_row_fp=""
			if [ -n "$enm_act" ]; then
				enm_row_line=$(awk -F '\t' -v id="$enm_act" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
				if [ -n "$enm_row_line" ]; then
					enm_r_ob=$(printf '%s\n' "$enm_row_line" | awk -F '\t' '{print $6}')
					[ -n "$enm_r_ob" ] && enm_row_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$enm_r_ob")" || true)
				fi
			fi
			enm_use_source=""
			if [ -n "$enm_cfg_fp" ]; then
				enm_conflict="0"
				if [ -n "$enm_fp_cur" ] && [ "$enm_fp_cur" != "$enm_cfg_fp" ]; then
					enm_conflict="1"
				elif [ -n "$enm_row_fp" ] && [ "$enm_row_fp" != "$enm_cfg_fp" ]; then
					enm_conflict="1"
				elif [ -z "$enm_act" ] && [ -z "$enm_fp_cur" ] && [ "$enm_had_v1" = "1" ]; then
					enm_conflict="1"
				fi
				if [ "$enm_conflict" = "0" ]; then
					enm_use_source="disk"
				elif [ -n "$enm_live_xpid" ] && [ -n "$enm_loaded_sha" ] && [ -n "$enm_disk_sha" ] && [ "$enm_disk_sha" = "$enm_loaded_sha" ]; then
					enm_use_source="disk"
				elif [ -n "$enm_live_xpid" ] && [ -n "$enm_loaded_sha" ]; then
					enm_live_id=""
					if [ -n "$enm_act" ]; then
						enm_act_sha=$(mr_probe_tsv_row_cfg_sha "$MR_NODES_TSV" "$enm_act" || true)
						[ -n "$enm_act_sha" ] && [ "$enm_act_sha" = "$enm_loaded_sha" ] && enm_live_id="$enm_act"
					fi
					[ -z "$enm_live_id" ] && enm_live_id=$(mr_find_tsv_row_by_loaded_sha "$MR_NODES_TSV" "$enm_loaded_sha" || true)
					if [ -n "$enm_live_id" ]; then
						enm_act="$enm_live_id"
						enm_row_line=$(awk -F '\t' -v id="$enm_act" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
						enm_use_source="row"
					else
						echo_date "检测到磁盘 xray.json 与 DBus 活动节点身份冲突且无法由运行进程加载摘要唯一确认，已拒绝自动覆盖节点选择！"
						return 1
					fi
				else
					echo_date "检测到磁盘 xray.json 与 DBus 活动节点身份不一致，已拒绝未确认覆盖，请先手动选择目标节点！"
					return 1
				fi
			elif [ -n "$enm_row_line" ]; then
				if [ -z "$enm_fp_cur" ] || [ "$enm_fp_cur" = "$enm_row_fp" ]; then
					enm_use_source="row"
				fi
			fi

			enm_match_id=""
			enm_match_pr=""
			enm_match_nm=""
			enm_match_ho=""
			enm_match_ob=""
			if [ "$enm_use_source" = "disk" ] && [ -n "$enm_cfg_fp" ]; then
				enm_mcnt=0
				while IFS='	' read -r e_id e_pr e_nm e_ho _e_po e_ob; do
					[ -n "$e_id" ] || continue
					e_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$e_ob")" || true)
					if [ -n "$e_fp" ] && [ "$e_fp" = "$enm_cfg_fp" ]; then
						if [ -n "$enm_act" ] && [ "$e_id" = "$enm_act" ]; then
							enm_match_id="$e_id"; enm_match_pr="$e_pr"; enm_match_nm="$e_nm"; enm_match_ho="$e_ho"; enm_match_ob="$e_ob"
							enm_mcnt=1
							break
						fi
						enm_mcnt=$((enm_mcnt + 1))
						enm_match_id="$e_id"; enm_match_pr="$e_pr"; enm_match_nm="$e_nm"; enm_match_ho="$e_ho"; enm_match_ob="$e_ob"
					fi
				done <"$MR_NODES_TSV"
				[ "$enm_mcnt" -eq 1 ] || enm_match_id=""
			elif [ "$enm_use_source" = "row" ] && [ -n "$enm_row_line" ]; then
				enm_match_id="$enm_act"
				enm_match_pr=$(printf '%s\n' "$enm_row_line" | awk -F '\t' '{print $2}')
				enm_match_nm=$(printf '%s\n' "$enm_row_line" | awk -F '\t' '{print $3}')
				enm_match_ho=$(printf '%s\n' "$enm_row_line" | awk -F '\t' '{print $4}')
				enm_match_ob=$(printf '%s\n' "$enm_row_line" | awk -F '\t' '{print $6}')
			fi
			if [ -n "$enm_match_id" ] && [ -n "$enm_match_ob" ]; then
				enm_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$enm_match_ob")" || true)
				enm_rfp=$(mr_rotation_skeleton_fp "$enm_match_pr" "$enm_match_nm" "$enm_match_ob" || true)
				mr_commit_active_node_dbus "$MR_NODES_TSV" "$enm_match_id" "$enm_match_ho" "$enm_match_nm" "$enm_fp" "$enm_rfp" || return 1
			fi
		fi
		return 0
	fi
	enm_cur_list=$(mr_get mr_node_list)
	case "$enm_cur_list" in
		''|'[]')
			mr_commit_node_table_dbus "[]" "0" "v1:empty" || return 1
			;;
		*)
			mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
			;;
	esac
	return 0
}

migrate_xray_schema() {
	if mr_is_reselect_required; then
		echo_date "原选定节点在订阅更新后已失效或存在歧义，请先手动重新选择有效节点后再启动！"
		return 1
	fi
	ensure_node_identity_metadata || return 1
	if [ ! -s "$MR_XRAY_JSON" ]; then
		build_xray_config ""
		return $?
	fi
	if mr_verify_xray_schema "$MR_XRAY_JSON"; then
		if [ -s "$MR_NODES_TSV" ]; then
			mxs_act_fp=$(mr_get mr_active_fp)
			mxs_cfg_ob=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
			mxs_cfg_fp=""
			[ -n "$mxs_cfg_ob" ] && mxs_cfg_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$mxs_cfg_ob")" || true)
			if [ -z "$mxs_act_fp" ] && [ -z "$(mr_get mr_active_node)" ]; then
				echo_date "当前节点表缺少已确认的活动节点选择，请先手动选择合规节点后再启动！"
				return 1
			fi
			if [ -n "$mxs_act_fp" ] && [ -n "$mxs_cfg_fp" ] && [ "$mxs_act_fp" != "$mxs_cfg_fp" ]; then
				build_xray_config "$(mr_get mr_active_node)" || return 1
			fi
		fi
		return 0
	fi
	if mr_has_custom_xray_tags "$MR_XRAY_JSON" || [ ! -s "$MR_NODES_TSV" ]; then
		cp -f "$MR_XRAY_JSON" "${MR_XRAY_JSON}.pre_v102.bak" >/dev/null 2>&1 || true
		echo_date "检测到手工定制、无节点源或包含 allowInsecure 的旧版 xray.json，已备份至 xray.json.pre_v102.bak 并拒绝不安全启动。"
		return 1
	fi
	cp -f "$MR_XRAY_JSON" "${MR_XRAY_JSON}.v100.bak" >/dev/null 2>&1 || true
	if ! build_xray_config ""; then
		echo_date "旧版 xray.json 自动迁移至 v1.0.13 合规架构失败。"
		return 1
	fi
	echo_date "已自动将旧版 xray.json 迁移至 v1.0.13 架构（补齐 127.0.0.1:7914 dns-tunnel 入站并锁定严格 TLS 校验）。"
	return 0
}

select_node_atomic() {
	target_id="$1"
	sel_mode="${2:-cli}"
	sel_ver=""
	sel_uid=""
	if [ -z "$target_id" ] || [ "$sel_mode" = "rpc" ]; then
		if [ -z "$target_id" ]; then
			target_id=$(mr_get mr_select_target)
		fi
		sel_ver=$(mr_get mr_select_ver)
		sel_uid=$(mr_get mr_select_uid)
		mr_del mr_select_target
		mr_del mr_select_ver
		mr_del mr_select_uid
		mr_verify_rpc_select_identity "$MR_NODES_TSV" "$target_id" "$sel_ver" "$sel_uid" || return 1
	else
		mr_del mr_select_target
		mr_del mr_select_ver
		mr_del mr_select_uid
	fi
	[ -n "$target_id" ] || target_id=$(mr_get mr_active_node)
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.sel.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" "0" || return 1
	sel_cfg_hash=$(mr_sha256 "$cand_cfg" || true)

	prev_cfg="$MR_DIR/.xray.prev.$$.json"
	had_prev_cfg="0"
	prev_id=$(mr_get mr_active_node)
	prev_host=$(mr_get mr_active_host)
	prev_name=$(mr_get mr_active_name)
	prev_fp=$(mr_get mr_active_fp)
	prev_rot_fp=$(mr_get mr_active_rot_fp)
	prev_other_fps=$(mr_get mr_prior_other_fps)
	if mr_is_reselect_required; then prev_req="1"; else prev_req=""; fi
	if [ -f "$MR_XRAY_JSON" ]; then
		cp -f "$MR_XRAY_JSON" "$prev_cfg" || { rm -f "$cand_cfg" "$prev_cfg"; return 1; }
		had_prev_cfg="1"
	fi

	if ! commit_staged_file "$cand_cfg" "$MR_XRAY_JSON"; then
		rm -f "$cand_cfg"
		[ "$had_prev_cfg" = "1" ] && mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true
		rm -f "$prev_cfg"
		echo_date "切换节点写入 xray.json 失败，已保持原节点配置。"
		return 1
	fi

	if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP"; then
		if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
		mr_restore_kv mr_active_node "$prev_id"
		mr_restore_kv mr_active_host "$prev_host"
		mr_restore_kv mr_active_name "$prev_name"
		mr_restore_kv mr_active_fp "$prev_fp"
		mr_restore_kv mr_active_rot_fp "$prev_rot_fp"
		mr_restore_kv mr_prior_other_fps "$prev_other_fps"
		if [ "$prev_req" = "1" ]; then mr_mark_reselect_required || true; else mr_restore_kv mr_reselect_required ""; fi
		rm -f "$prev_cfg"
		echo_date "节点切换写入 DBus 状态失败，已完整回滚至原节点配置，未切换当前连接，请重试！"
		return 1
	fi
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"

	if [ "$(mr_get mr_enable)" = "1" ]; then
		sel_need_reload="0"
		if [ -z "$sel_cfg_hash" ] || [ "$(mr_get mr_loaded_cfg_hash)" != "$sel_cfg_hash" ]; then
			sel_need_reload="1"
		elif [ -n "$prev_host" ] && [ "$prev_host" != "$BUILT_NODE_HOST" ]; then
			sel_need_reload="1"
		elif ! mr_check_runtime_health >/dev/null 2>&1; then
			sel_need_reload="1"
		fi
		if [ "$sel_need_reload" = "1" ] && ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "节点切换热重载未通过，正在回滚上一节点配置..."
			if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
			mr_restore_kv mr_active_node "$prev_id"
			mr_restore_kv mr_active_host "$prev_host"
			mr_restore_kv mr_active_name "$prev_name"
			mr_restore_kv mr_active_fp "$prev_fp"
			mr_restore_kv mr_active_rot_fp "$prev_rot_fp"
			mr_restore_kv mr_prior_other_fps "$prev_other_fps"
			if [ "$prev_req" = "1" ]; then mr_mark_reselect_required || true; else mr_restore_kv mr_reselect_required ""; fi
			rm -f "$prev_cfg"
			return 1
		fi
	fi
	rm -f "$prev_cfg"
	return 0
}

restore_sync_snapshot() {
	had_t="$1"; prev_t="$2"; had_c="$3"; prev_c="$4"
	p_list="$5"; p_cnt="$6"; p_id="$7"; p_host="$8"; p_name="$9"; p_fp="${10:-}"; p_rot_fp="${11:-}"; p_ver="${12:-}"; p_other_fps="${13:-}"; p_req="${14:-}"
	if [ "$had_t" = "1" ] && [ -f "$prev_t" ]; then mv -f "$prev_t" "$MR_NODES_TSV" >/dev/null 2>&1 || true; else rm -f "$MR_NODES_TSV" >/dev/null 2>&1 || true; fi
	if [ "$had_c" = "1" ] && [ -f "$prev_c" ]; then mv -f "$prev_c" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
	mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
	mr_restore_kv mr_node_list "$p_list"
	mr_restore_kv mr_node_count "$p_cnt"
	if [ "$(mr_get mr_node_list)" = "$p_list" ] && [ "$(mr_get mr_node_count)" = "$p_cnt" ]; then
		mr_restore_kv mr_node_list_ver "$p_ver"
	fi
	mr_restore_kv mr_active_node "$p_id"
	mr_restore_kv mr_active_host "$p_host"
	mr_restore_kv mr_active_name "$p_name"
	mr_restore_kv mr_active_fp "$p_fp"
	mr_restore_kv mr_active_rot_fp "$p_rot_fp"
	mr_restore_kv mr_prior_other_fps "$p_other_fps"
	if [ "$p_req" = "1" ]; then
		mr_mark_reselect_required || true
	else
		rm -f "$MR_RESELECT_FILE" >/dev/null 2>&1 || true
		mr_restore_kv mr_reselect_required ""
	fi
	rm -f "$prev_t" "$prev_c" >/dev/null 2>&1 || true
}

refresh_nodes_from_sources() {
	mkdir -p "$MR_DIR" || { echo_date "创建配置目录 ${MR_DIR} 失败。"; return 1; }
	# Align lagging disk config / DBus records to the live connection before any background decision
	mr_live_reconcile || true
	sub_url=$(mr_get mr_sub_url)
	manual_raw=$(mr_get mr_manual_uris)
	work_raw="/tmp/mr_sub_raw.$$"
	work_lines="/tmp/mr_sub_lines.$$"
	work_tsv="$MR_DIR/.nodes_new.$$.tsv"
	cand_cfg="$MR_DIR/.xray_new.$$.json"
	: >"$work_lines" || return 1
	: >"$work_tsv" || { rm -f "$work_lines"; echo_date "配置分区无法写入暂存节点表。"; return 1; }

	if [ -n "$sub_url" ]; then
		echo_date "正在拉取订阅链接..."
		if mr_fetch_url "$sub_url" "$work_raw"; then
			if grep -Eq '^(vless|vmess|ss)://' "$work_raw" 2>/dev/null; then
				cat "$work_raw" >>"$work_lines"
			else
				mr_b64_decode <"$work_raw" >>"$work_lines"
			fi
			printf '\n' >>"$work_lines"
		else
			echo_date "订阅拉取失败，请检查订阅地址或网络连接。"
			rm -f "$work_raw" "$work_lines" "$work_tsv" "$cand_cfg"
			return 1
		fi
	fi

	if [ -n "$manual_raw" ]; then
		printf '%s\n' "$manual_raw" | mr_b64_decode >>"$work_lines" 2>/dev/null || printf '%s\n' "$manual_raw" >>"$work_lines"
		printf '\n' >>"$work_lines"
	fi

	count=0
	rejected_tls=0
	while IFS= read -r line || [ -n "$line" ]; do
		uri=$(printf '%s' "$line" | tr -d '\r\n ')
		case "$uri" in
			vless://*|vmess://*|ss://*)
				next=$((count + 1))
				p_rc=0
				parsed=$(parse_single_uri "$uri" "$next") || p_rc=$?
				if [ "$p_rc" -eq 2 ] && [ -n "$parsed" ]; then
					rejected_tls=$((rejected_tls + 1))
					echo_date "拒绝导入要求关闭 TLS 证书校验的节点（${parsed}），已跳过该不安全节点。"
				elif [ "$p_rc" -eq 0 ] && [ -n "$parsed" ]; then
					printf '%s\n' "$parsed" >>"$work_tsv" || {
						rm -f "$work_raw" "$work_lines" "$work_tsv" "$cand_cfg"
						return 1
					}
					count="$next"
				fi
				;;
		esac
	done <"$work_lines"

	rm -f "$work_raw" "$work_lines"

	if [ "$count" -eq 0 ]; then
		rm -f "$work_tsv" "$cand_cfg"
		if [ "$rejected_tls" -gt 0 ]; then
			mr_enter_reselect_state "" "[]" "0" "v1:empty"
			if [ "$STOP_DNS_RESTORE_FAILED" = "1" ]; then
				echo_date "当前订阅中的全部节点（共 ${rejected_tls} 个）均因要求关闭 TLS 证书校验被安全策略拒收，代理进程与转发规则已停用；严重告警：本地主 DNS 服务恢复失败，当前路由器无法解析域名，请立即检查 dnsmasq 服务状态后再更换合规订阅！"
			else
				echo_date "当前订阅中的全部节点（共 ${rejected_tls} 个）均因要求关闭 TLS 证书校验被安全策略拒收，已停用代理并进入待重选状态，请更换合规订阅或手动导入有效节点！"
			fi
			return 1
		fi
		echo_date "未解析到有效节点（支持 VLESS Reality/TLS、VMess、Shadowsocks 链接与 Base64 订阅），保留现有配置。"
		return 1
	fi

	mr_build_node_summary_and_ver "$work_tsv"
	summary_json="$NODE_SUMMARY_JSON"
	summary_ver="$NODE_LIST_VER"
	orig_prev_id=$(mr_get mr_active_node)
	orig_prev_host=$(mr_get mr_active_host)
	orig_prev_name=$(mr_get mr_active_name)
	orig_prev_fp=$(mr_get mr_active_fp)
	orig_prev_rot_fp=$(mr_get mr_active_rot_fp)
	orig_prev_other_fps=$(mr_get mr_prior_other_fps)
	if mr_is_reselect_required; then orig_prev_req="1"; else orig_prev_req=""; fi
	prev_id="$orig_prev_id"
	prev_host="$orig_prev_host"
	prev_name="$orig_prev_name"
	prev_fp="$orig_prev_fp"
	prev_rot_fp="$orig_prev_rot_fp"
	prev_other_fps="$orig_prev_other_fps"
	prev_req="$orig_prev_req"
	prev_ob=""
	prev_proto=""
	prev_row_fp=""
	old_tsv_for_resolve="$MR_NODES_TSV"
	if [ -n "$prev_id" ] && [ -s "$MR_NODES_TSV" ]; then
		prev_ob=$(awk -F '\t' -v id="$prev_id" '$1 == id {print $6; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		prev_proto=$(awk -F '\t' -v id="$prev_id" '$1 == id {print $2; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		if [ -z "$prev_name" ]; then
			prev_name=$(awk -F '\t' -v id="$prev_id" '$1 == id {print $3; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		fi
		[ -n "$prev_ob" ] && prev_row_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$prev_ob")" || true)
	fi

	# Cross-check live Xray process + mr_loaded_cfg_hash + disk xray.json + DBus before trusting either side
	if [ "$prev_req" != "1" ]; then
		live_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
		loaded_hash=$(mr_get mr_loaded_cfg_hash)
		disk_hash=""
		cfg_live_ob=""
		cfg_live_fp=""
		if [ -s "$MR_XRAY_JSON" ] && mr_verify_xray_schema "$MR_XRAY_JSON"; then
			cfg_test_ok="1"
			if [ -x "$MR_XRAY_BIN" ] && ! "$MR_XRAY_BIN" run -test -c "$MR_XRAY_JSON" >/dev/null 2>&1; then
				cfg_test_ok="0"
			fi
			if [ "$cfg_test_ok" = "1" ]; then
				disk_hash=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null || true)
				cfg_live_ob=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
				[ -n "$cfg_live_ob" ] && cfg_live_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$cfg_live_ob")" || true)
			fi
		fi
		if [ -n "$cfg_live_fp" ]; then
			cfg_mismatch="0"
			if [ -n "$prev_row_fp" ] && [ "$prev_row_fp" != "$cfg_live_fp" ]; then
				cfg_mismatch="1"
			elif [ -n "$prev_fp" ] && [ "$prev_fp" != "$cfg_live_fp" ]; then
				cfg_mismatch="1"
			elif [ -s "$MR_NODES_TSV" ] && [ -n "$prev_id" ] && [ -z "$prev_ob" ]; then
				cfg_mismatch="1"
			elif [ -z "$prev_id" ] && [ -z "$prev_fp" ]; then
				cfg_mismatch="1"
			fi
			if [ "$cfg_mismatch" = "1" ]; then
				if [ -n "$live_xpid" ] && [ -n "$loaded_hash" ] && [ -n "$disk_hash" ] && [ "$disk_hash" = "$loaded_hash" ]; then
					rec_cnt=0
					rec_id=""
					rec_pr=""
					rec_nm=""
					rec_ho=""
					if [ -s "$MR_NODES_TSV" ]; then
						while IFS='	' read -r c_id c_pr c_nm c_ho _c_po c_ob; do
							[ -n "$c_id" ] || continue
							c_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$c_ob")" || true)
							if [ -n "$c_fp" ] && [ "$c_fp" = "$cfg_live_fp" ]; then
								rec_cnt=$((rec_cnt + 1))
								rec_id="$c_id"; rec_pr="$c_pr"; rec_nm="$c_nm"; rec_ho="$c_ho"
							fi
						done <"$MR_NODES_TSV"
					fi
					if [ "$rec_cnt" -eq 1 ]; then
						echo_date "检测到 DBus 活动节点索引（#${prev_id:-none}）与当前运行进程已加载的 xray.json 不一致，已以当前生效连接（#${rec_id} [${rec_nm}]）为准保持节点不回跳。"
						prev_id="$rec_id"
						prev_proto="$rec_pr"
						prev_name="$rec_nm"
						prev_host="$rec_ho"
						prev_ob="$cfg_live_ob"
						prev_fp="$cfg_live_fp"
						prev_rot_fp=$(mr_rotation_skeleton_fp "$rec_pr" "$rec_nm" "$cfg_live_ob" || true)
						prev_other_fps=$(mr_calc_other_fps "$MR_NODES_TSV" "$rec_id")
					else
						echo_date "检测到 DBus 活动节点状态与当前运行进程已加载的 xray.json 不一致，已锁定当前运行连接指纹进行精确匹配，禁止按旧行号覆盖。"
						prev_id=""
						prev_ob="$cfg_live_ob"
						prev_fp="$cfg_live_fp"
						prev_rot_fp=""
						prev_other_fps="NONE"
						old_tsv_for_resolve=""
					fi
				elif [ -n "$live_xpid" ] && [ -n "$loaded_hash" ] && [ -s "$MR_NODES_TSV" ]; then
					live_dbus_id=""
					if [ -n "$prev_id" ]; then
						prev_probe_sha=$(mr_probe_tsv_row_cfg_sha "$MR_NODES_TSV" "$prev_id" || true)
						[ -n "$prev_probe_sha" ] && [ "$prev_probe_sha" = "$loaded_hash" ] && live_dbus_id="$prev_id"
					fi
					if [ -z "$live_dbus_id" ]; then
						cand_live_id=$(mr_find_tsv_row_by_loaded_sha "$MR_NODES_TSV" "$loaded_hash" || true)
						if [ -n "$cand_live_id" ]; then
							cand_live_ob=$(awk -F '\t' -v id="$cand_live_id" '$1 == id {print $6; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
							cand_live_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$cand_live_ob")" || true)
							if [ -z "$prev_fp" ] || [ "$cand_live_fp" = "$prev_fp" ]; then
								live_dbus_id="$cand_live_id"
							fi
						fi
					fi
					if [ -n "$live_dbus_id" ]; then
						live_row=$(awk -F '\t' -v id="$live_dbus_id" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
						prev_id="$live_dbus_id"
						prev_proto=$(printf '%s\n' "$live_row" | awk -F '\t' '{print $2}')
						prev_name=$(printf '%s\n' "$live_row" | awk -F '\t' '{print $3}')
						prev_host=$(printf '%s\n' "$live_row" | awk -F '\t' '{print $4}')
						prev_ob=$(printf '%s\n' "$live_row" | awk -F '\t' '{print $6}')
						prev_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$prev_ob")" || true)
						prev_rot_fp=$(mr_rotation_skeleton_fp "$prev_proto" "$prev_name" "$prev_ob" || true)
						prev_other_fps=$(mr_calc_other_fps "$MR_NODES_TSV" "$prev_id")
						echo_date "检测到磁盘 xray.json 与当前运行进程已加载配置摘要不一致，已以运行进程生效连接（#${prev_id} [${prev_name}]）为准保持节点不回跳并修复磁盘配置。"
					else
						rm -f "$work_tsv" "$cand_cfg"
						echo_date "检测到磁盘 xray.json 与 DBus 活动节点记录冲突且无法由当前运行进程加载摘要唯一确认，已拒绝自动改选节点，请手动重新选择合规节点！"
						return 1
					fi
				else
					rm -f "$work_tsv" "$cand_cfg"
					echo_date "检测到磁盘 xray.json 与 DBus 活动节点记录冲突且当前无运行加载摘要可唯一确认，已拒绝自动改选节点，请手动重新选择合规节点！"
					return 1
				fi
			fi
		elif [ -n "$prev_fp" ] && [ -n "$prev_row_fp" ] && [ "$prev_row_fp" != "$prev_fp" ]; then
			echo_date "检测到 DBus 活动节点行号与节点指纹不一致，已按节点指纹精确核对，禁止按旧行号覆盖。"
			prev_id=""
			prev_ob=""
			prev_rot_fp=""
			prev_other_fps="NONE"
			old_tsv_for_resolve=""
		fi
	fi

	resolved_target_id=""
	if [ "$prev_req" = "1" ]; then
		mr_mark_reselect_required || true
		if commit_staged_file "$work_tsv" "$MR_NODES_TSV"; then
			if ! mr_commit_node_table_dbus "$summary_json" "$count" "$summary_ver"; then
				mr_tbl_commit_fail_msg
			fi
			mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
		fi
		rm -f "$work_tsv" "$cand_cfg"
		echo_date "节点列表已同步更新（共 ${count} 个合规节点），当前处于待重选状态，请手动重新选择节点！"
		return 1
	elif [ -z "$prev_id" ] && [ -z "$prev_fp" ] && [ ! -s "$MR_NODES_TSV" ]; then
		resolved_target_id="1"
	elif [ -z "$prev_id" ] && [ -z "$prev_fp" ]; then
		mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
		rm -f "$work_tsv" "$cand_cfg"
		echo_date "检测到现有节点表缺少已确认的活动节点身份，拒绝默认切换至首行节点，请手动重新选择合规节点！"
		return 1
	else
		id_match=$(resolve_active_identity_in_tsv "$work_tsv" "$old_tsv_for_resolve" "$prev_id" "$prev_ob" "$prev_fp" "$prev_name" "$prev_proto" "$prev_rot_fp" "$prev_other_fps")
		case "$id_match" in
			ok:*)
				resolved_target_id=${id_match#ok:}
				;;
			ambiguous)
				mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
				rm -f "$work_tsv" "$cand_cfg"
				if [ "$STOP_DNS_RESTORE_FAILED" = "1" ]; then
					echo_date "原选定节点 [${prev_name:-#${prev_id}}] 在新订阅中存在多条相同连接参数的重复歧义，已停用代理并拒绝自动切换；严重告警：本地主 DNS 服务恢复失败，当前路由器无法解析域名，请检查 dnsmasq 服务状态后再手动重新选择节点！"
				else
					echo_date "原选定节点 [${prev_name:-#${prev_id}}] 在新订阅中存在多条相同连接参数的重复歧义，拒绝自动切换节点，请手动重新选择节点！"
				fi
				return 1
				;;
			*)
				mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
				rm -f "$work_tsv" "$cand_cfg"
				if [ "$STOP_DNS_RESTORE_FAILED" = "1" ]; then
					echo_date "原选定节点 [${prev_name:-#${prev_id}}] 在新订阅中已删除或因不安全 TLS 参数被拒绝，已停用代理并拒绝悄悄切换节点；严重告警：本地主 DNS 服务恢复失败，当前路由器无法解析域名，请检查 dnsmasq 服务状态后再手动重新选择节点！"
				else
					echo_date "原选定节点 [${prev_name:-#${prev_id}}] 在新订阅中已删除或因不安全 TLS 参数被拒绝，拒绝悄悄切换至首行节点，请手动重新选择节点！"
				fi
				return 1
				;;
		esac
	fi

	if ! build_xray_config_from_tsv "$work_tsv" "$resolved_target_id" "$cand_cfg" "0"; then
		rm -f "$work_tsv" "$cand_cfg"
		return 1
	fi

	new_hash=$(mr_sha256 "$work_tsv") || { rm -f "$work_tsv" "$cand_cfg"; return 1; }
	new_cfg_hash=$(mr_sha256 "$cand_cfg") || { rm -f "$work_tsv" "$cand_cfg"; return 1; }

	prev_tsv="$MR_DIR/.nodes_bak.$$.tsv"
	prev_cfg="$MR_DIR/.xray_bak.$$.json"
	had_prev_tsv="0"
	had_prev_cfg="0"
	if [ -f "$MR_NODES_TSV" ]; then
		cp -f "$MR_NODES_TSV" "$prev_tsv" || { rm -f "$work_tsv" "$cand_cfg" "$prev_tsv" "$prev_cfg"; return 1; }
		had_prev_tsv="1"
	fi
	if [ -f "$MR_XRAY_JSON" ]; then
		cp -f "$MR_XRAY_JSON" "$prev_cfg" || { rm -f "$work_tsv" "$cand_cfg" "$prev_tsv" "$prev_cfg"; return 1; }
		had_prev_cfg="1"
	fi
	prev_list=$(mr_get mr_node_list)
	prev_ver=$(mr_get mr_node_list_ver)
	prev_count=$(mr_get mr_node_count)

	if ! commit_staged_file "$work_tsv" "$MR_NODES_TSV" || ! commit_staged_file "$cand_cfg" "$MR_XRAY_JSON"; then
		rm -f "$work_tsv" "$cand_cfg"
		echo_date "原子提交节点表或 xray.json 失败，已完整恢复原有配置。"
		restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
			"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req"
		return 1
	fi

	if ! mr_commit_node_table_dbus "$summary_json" "$count" "$summary_ver" || \
	   ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP"; then
		echo_date "写入节点列表或当前节点 DBus 状态失败，已完整回滚至原有节点表与配置！"
		restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
			"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req"
		return 1
	fi
	echo_date "成功解析并通过配置预检：共 ${count} 个节点，当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})。"

	need_reload="0"
	if [ "$(mr_get mr_enable)" = "1" ]; then
		loaded_cfg_hash=$(mr_get mr_loaded_cfg_hash)
		if [ "$loaded_cfg_hash" != "$new_cfg_hash" ]; then
			need_reload="1"
		elif [ -n "$prev_host" ] && [ "$prev_host" != "$BUILT_NODE_HOST" ]; then
			need_reload="1"
		elif ! mr_check_runtime_health >/dev/null 2>&1; then
			need_reload="1"
		elif mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
			mr_detect_dns_frontend
			if [ "$MR_FRONT_OWNER" != "custom" ] && [ "$MR_FRONT_PORT" != "0" ]; then
				if [ "$MR_FRONT_OWNER" != "plugin" ] || [ "$(mr_probe_dns_frontend "proxy" | tr -d '\r\n ')" = "0" ]; then
					need_reload="1"
				fi
			fi
		fi
	fi

	if [ "$need_reload" = "1" ]; then
		echo_date "检测到当前生效节点配置变更或运行态待恢复，正在热重载透明代理..."
		if ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "热重载未通过，已回滚候选节点表与配置，保留旧状态供下次重试！"
			restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
				"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req"
			return 1
		fi
	fi
	mr_set mr_applied_hash "$new_hash"

	rm -f "$prev_tsv" "$prev_cfg"
	mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
	return 0
}

case "$1" in
	sync)
		mr_with_tx_lock refresh_nodes_from_sources
		;;
	cron)
		if [ "$(mr_get mr_auto_sync)" = "1" ]; then
			mkdir -p "$(dirname "$MR_LOG")" >/dev/null 2>&1 || true
			mr_with_tx_lock refresh_nodes_from_sources >>"$MR_LOG" 2>&1
		fi
		;;
	select)
		mr_with_tx_lock select_node_atomic "$2" "cli"
		;;
	build)
		mr_with_tx_lock build_xray_config "$2"
		;;
	migrate_schema)
		mr_with_tx_lock migrate_xray_schema
		;;
	hydrate_meta)
		mr_with_tx_lock ensure_node_identity_metadata
		;;
	reconcile_live)
		mr_with_tx_lock mr_live_reconcile
		;;
	table_ver)
		mr_table_ver_cached
		;;
	*)
		if [ -n "$2" ]; then
			case "$2" in
				sync) mr_rpc_run "$1" mr_with_tx_lock refresh_nodes_from_sources ;;
				select) mr_rpc_run "$1" mr_with_tx_lock select_node_atomic "$3" "rpc" ;;
			esac
		fi
		;;
esac
