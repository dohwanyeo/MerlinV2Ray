#!/bin/sh
# MerlinV2Ray atomic subscription parser (VLESS Reality/TLS, VMess, Shadowsocks) + retryable reload

. /koolshare/scripts/mr_base.sh

BUILT_NODE_ID=""
BUILT_NODE_HOST=""
BUILT_NODE_NAME=""

parse_single_uri() {
	uri="$1"
	idx="$2"
	case "$uri" in
		vless://*)
			printf '%s\n' "$uri" | awk -v idx="$idx" '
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
				allow_ins = (qp["allowInsecure"] == "1" || qp["insecure"] == "1" ? "true" : "false")
				if (remark == "") remark = "VLESS-" host ":" port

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
					stream = stream ",\"tlsSettings\":{\"serverName\":\"" jesc(sni) "\",\"fingerprint\":\"" jesc(fp) "\",\"allowInsecure\":" allow_ins tls_extra "}"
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
			printf '%s\n' "$decoded" | awk -v idx="$idx" '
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

				stream = "\"network\":\"" jesc(net) "\",\"security\":\"" jesc(sec) "\""
				if (sec == "tls") {
					stream = stream ",\"tlsSettings\":{\"serverName\":\"" jesc(sni) "\",\"fingerprint\":\"" jesc(fp) "\"}"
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
	[ -s "$tsv_src" ] || { echo_date "节点列表为空，请先同步订阅或导入节点链接。"; return 1; }
	[ -z "$target_id" ] && target_id=$(mr_get mr_active_node)
	line=$(awk -F '\t' -v id="$target_id" '$1 == id {print; found=1; exit} END {if (!found) exit 1}' "$tsv_src" 2>/dev/null || true)
	if [ -z "$line" ]; then
		line=$(sed -n '1p' "$tsv_src")
		target_id=$(printf '%s' "$line" | awk -F '\t' '{print $1}')
	fi
	[ -z "$line" ] && { echo_date "未找到有效节点配置。"; return 1; }

	outbound_json=$(printf '%s\n' "$line" | awk -F '\t' '{print $6}')
	node_host=$(printf '%s\n' "$line" | awk -F '\t' '{print $4}')
	node_name=$(printf '%s\n' "$line" | awk -F '\t' '{print $3}')

	cat >"$out_cfg" <<EOF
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

	if [ -x "$MR_XRAY_BIN" ]; then
		if ! "$MR_XRAY_BIN" run -test -c "$out_cfg" >/dev/null 2>&1; then
			echo_date "Xray 配置预检未通过（节点：${node_name}），已拒绝覆盖现有节点列表与运行配置。"
			rm -f "$out_cfg"
			return 1
		fi
	fi

	BUILT_NODE_ID="$target_id"
	BUILT_NODE_HOST="$node_host"
	BUILT_NODE_NAME="$node_name"
	return 0
}

build_xray_config() {
	target_id="$1"
	cand_cfg="/tmp/mr_xray_test.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" || return 1
	mkdir -p "$MR_DIR"
	mv -f "$cand_cfg" "$MR_XRAY_JSON"
	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"
	return 0
}

select_node_atomic() {
	target_id="$1"
	cand_cfg="/tmp/mr_xray_sel.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" || return 1

	prev_cfg="/tmp/mr_prev_cfg.$$.json"
	prev_id=$(mr_get mr_active_node)
	prev_host=$(mr_get mr_active_host)
	prev_name=$(mr_get mr_active_name)
	[ -f "$MR_XRAY_JSON" ] && cp -f "$MR_XRAY_JSON" "$prev_cfg"

	mkdir -p "$MR_DIR"
	mv -f "$cand_cfg" "$MR_XRAY_JSON"
	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"

	if [ "$(mr_get mr_enable)" = "1" ]; then
		if ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "节点切换热重载未通过，正在回滚上一节点配置..."
			[ -f "$prev_cfg" ] && mv -f "$prev_cfg" "$MR_XRAY_JSON"
			[ -n "$prev_id" ] && mr_set mr_active_node "$prev_id"
			[ -n "$prev_host" ] && mr_set mr_active_host "$prev_host"
			[ -n "$prev_name" ] && mr_set mr_active_name "$prev_name"
			rm -f "$prev_cfg"
			return 1
		fi
	fi
	rm -f "$prev_cfg"
	return 0
}

refresh_nodes_from_sources() {
	sub_url=$(mr_get mr_sub_url)
	manual_raw=$(mr_get mr_manual_uris)
	work_raw="/tmp/mr_sub_raw.$$"
	work_lines="/tmp/mr_sub_lines.$$"
	work_tsv="/tmp/mr_nodes_new.$$.tsv"
	cand_cfg="/tmp/mr_xray_cand.$$.json"
	: >"$work_lines"
	: >"$work_tsv"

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
	while IFS= read -r line || [ -n "$line" ]; do
		uri=$(printf '%s' "$line" | tr -d '\r\n ')
		case "$uri" in
			vless://*|vmess://*|ss://*)
				next=$((count + 1))
				parsed=$(parse_single_uri "$uri" "$next" || true)
				if [ -n "$parsed" ]; then
					printf '%s\n' "$parsed" >>"$work_tsv"
					count="$next"
				fi
				;;
		esac
	done <"$work_lines"

	rm -f "$work_raw" "$work_lines"

	if [ "$count" -eq 0 ]; then
		echo_date "未解析到有效节点（支持 VLESS Reality/TLS、VMess、Shadowsocks 链接与 Base64 订阅）。"
		rm -f "$work_tsv" "$cand_cfg"
		return 1
	fi

	# Atomic preflight BEFORE modifying live nodes.tsv or DBus node list
	if ! build_xray_config_from_tsv "$work_tsv" "$(mr_get mr_active_node)" "$cand_cfg"; then
		rm -f "$work_tsv" "$cand_cfg"
		return 1
	fi

	mkdir -p "$MR_DIR"
	applied_hash=$(mr_get mr_applied_hash)
	if [ -z "$applied_hash" ] && [ -f "$MR_NODES_TSV" ]; then
		applied_hash=$(mr_sha256 "$MR_NODES_TSV")
	fi
	new_hash=$(mr_sha256 "$work_tsv")
	summary_json=$(awk -F '\t' 'BEGIN {printf "["} {printf "%s{\"id\":%s,\"proto\":\"%s\",\"name\":\"%s\",\"host\":\"%s\",\"port\":%s}", (NR>1?",":""), $1, $2, $3, $4, $5} END {printf "]"}' "$work_tsv")

	prev_tsv="/tmp/mr_prev_nodes.$$.tsv"
	prev_cfg="/tmp/mr_prev_xray.$$.json"
	had_prev_tsv="0"
	had_prev_cfg="0"
	[ -f "$MR_NODES_TSV" ] && cp -f "$MR_NODES_TSV" "$prev_tsv" && had_prev_tsv="1"
	[ -f "$MR_XRAY_JSON" ] && cp -f "$MR_XRAY_JSON" "$prev_cfg" && had_prev_cfg="1"
	prev_list=$(mr_get mr_node_list)
	prev_count=$(mr_get mr_node_count)
	prev_id=$(mr_get mr_active_node)
	prev_host=$(mr_get mr_active_host)
	prev_name=$(mr_get mr_active_name)

	mv -f "$work_tsv" "$MR_NODES_TSV"
	mv -f "$cand_cfg" "$MR_XRAY_JSON"
	mr_set mr_node_list "$summary_json"
	mr_set mr_node_count "$count"
	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "成功解析并通过配置预检：共 ${count} 个节点，当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})。"

	need_reload="0"
	if [ "$(mr_get mr_enable)" = "1" ]; then
		if [ "$applied_hash" != "$new_hash" ]; then
			need_reload="1"
		else
			x_up=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
			c_up=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
			if [ -z "$x_up" ] || [ -z "$c_up" ]; then
				need_reload="1"
			fi
		fi
	fi

	if [ "$need_reload" = "1" ]; then
		echo_date "检测到订阅节点变更或运行态待恢复，正在热重载透明代理..."
		if ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "热重载未通过，已回滚候选节点表与配置，保留旧状态供下次重试！"
			if [ "$had_prev_tsv" = "1" ]; then mv -f "$prev_tsv" "$MR_NODES_TSV"; else rm -f "$MR_NODES_TSV"; fi
			if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON"; else rm -f "$MR_XRAY_JSON"; fi
			if [ -n "$prev_list" ]; then mr_set mr_node_list "$prev_list"; else dbus remove mr_node_list >/dev/null 2>&1 || true; fi
			if [ -n "$prev_count" ]; then mr_set mr_node_count "$prev_count"; else dbus remove mr_node_count >/dev/null 2>&1 || true; fi
			if [ -n "$prev_id" ]; then mr_set mr_active_node "$prev_id"; else dbus remove mr_active_node >/dev/null 2>&1 || true; fi
			if [ -n "$prev_host" ]; then mr_set mr_active_host "$prev_host"; else dbus remove mr_active_host >/dev/null 2>&1 || true; fi
			if [ -n "$prev_name" ]; then mr_set mr_active_name "$prev_name"; else dbus remove mr_active_name >/dev/null 2>&1 || true; fi
			rm -f "$prev_tsv" "$prev_cfg"
			return 1
		fi
		mr_set mr_applied_hash "$new_hash"
	elif [ "$(mr_get mr_enable)" != "1" ]; then
		mr_set mr_applied_hash "$new_hash"
	fi

	rm -f "$prev_tsv" "$prev_cfg"
	mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
	return 0
}

case "$1" in
	sync)
		refresh_nodes_from_sources
		;;
	cron)
		[ "$(mr_get mr_auto_sync)" = "1" ] && refresh_nodes_from_sources >/dev/null 2>&1
		;;
	select)
		select_node_atomic "$2"
		;;
	build)
		build_xray_config "$2"
		;;
	*)
		if [ -n "$2" ]; then
			case "$2" in
				sync) mr_rpc_run "$1" refresh_nodes_from_sources ;;
				select) mr_rpc_run "$1" select_node_atomic "$(mr_get mr_active_node)" ;;
			esac
		fi
		;;
esac
