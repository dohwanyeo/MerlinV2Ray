#!/bin/sh
# MerlinV2Ray atomic subscription parser (same-FS staging, verified commits, schema migration & reload)

. /koolshare/scripts/mr_base.sh

BUILT_NODE_ID=""
BUILT_NODE_HOST=""
BUILT_NODE_NAME=""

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
				ins1 = tolower(qp["allowInsecure"])
				ins2 = tolower(qp["insecure"])
				ins3 = tolower(qp["skip-cert-verify"])
				ins4 = tolower(qp["skipCertVerify"])
				if ((ins1 != "" && ins1 != "0" && ins1 != "false" && ins1 != "no") || (ins2 != "" && ins2 != "0" && ins2 != "false" && ins2 != "no") || (ins3 != "" && ins3 != "0" && ins3 != "false" && ins3 != "no") || (ins4 != "" && ins4 != "0" && ins4 != "false" && ins4 != "no")) {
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
				vins1 = tolower(jval(full, "allowInsecure"))
				vins2 = tolower(jval(full, "insecure"))
				vins3 = tolower(jval(full, "skip-cert-verify"))
				vins4 = tolower(jval(full, "tlsAllowInsecure"))
				if ((vins1 != "" && vins1 != "0" && vins1 != "false" && vins1 != "no") || (vins2 != "" && vins2 != "0" && vins2 != "false" && vins2 != "no") || (vins3 != "" && vins3 != "0" && vins3 != "false" && vins3 != "no") || (vins4 != "" && vins4 != "0" && vins4 != "false" && vins4 != "no")) {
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
	fb_mode="1"
	[ -n "$target_id" ] && fb_mode="0"
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.build.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" "$fb_mode" || return 1
	if ! commit_staged_file "$cand_cfg" "$MR_XRAY_JSON"; then
		rm -f "$cand_cfg"
		echo_date "写入 xray.json 失败或摘要校验未通过。"
		return 1
	fi
	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"
	return 0
}

scrub_legacy_insecure_nodes_tsv() {
	[ -s "$MR_NODES_TSV" ] || return 0
	if ! mr_has_insecure_tls_setting "$MR_NODES_TSV"; then
		return 0
	fi
	clean_tsv="$MR_DIR/.nodes.clean.$$.tsv"
	awk -F '\t' '
	tolower($6) !~ /"(allowinsecure|insecure|skip-cert-verify)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")/ {
		print
	}' "$MR_NODES_TSV" >"$clean_tsv" || { rm -f "$clean_tsv"; return 1; }
	if [ ! -s "$clean_tsv" ]; then
		rm -f "$clean_tsv"
		echo_date "旧版节点表中所有节点均要求关闭 TLS 证书校验，已拒绝启用不安全节点。"
		return 1
	fi
	commit_staged_file "$clean_tsv" "$MR_NODES_TSV" || { rm -f "$clean_tsv"; return 1; }
	new_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
	new_sum=$(awk -F '\t' 'BEGIN {printf "["} {printf "%s{\"id\":%s,\"proto\":\"%s\",\"name\":\"%s\",\"host\":\"%s\",\"port\":%s}", (NR>1?",":""), $1, $2, $3, $4, $5} END {printf "]"}' "$MR_NODES_TSV")
	mr_set mr_node_count "$new_cnt"
	mr_set mr_node_list "$new_sum"
	echo_date "已从旧版节点表中剔除要求跳过 TLS 证书校验的不安全节点，保留 ${new_cnt} 个合规节点。"
	return 0
}

migrate_xray_schema() {
	scrub_legacy_insecure_nodes_tsv || return 1
	if [ ! -s "$MR_XRAY_JSON" ]; then
		build_xray_config ""
		return $?
	fi
	if mr_verify_xray_schema "$MR_XRAY_JSON"; then
		return 0
	fi
	if mr_has_custom_xray_tags "$MR_XRAY_JSON" || [ ! -s "$MR_NODES_TSV" ]; then
		cp -f "$MR_XRAY_JSON" "${MR_XRAY_JSON}.pre_v102.bak" >/dev/null 2>&1 || true
		echo_date "检测到手工定制、无节点源或包含 allowInsecure 的旧版 xray.json，已备份至 xray.json.pre_v102.bak 并拒绝不安全启动。"
		return 1
	fi
	cp -f "$MR_XRAY_JSON" "${MR_XRAY_JSON}.v100.bak" >/dev/null 2>&1 || true
	if ! build_xray_config ""; then
		echo_date "旧版 xray.json 自动迁移至 v1.0.7 合规架构失败。"
		return 1
	fi
	echo_date "已自动将旧版 xray.json 迁移至 v1.0.7 架构（补齐 127.0.0.1:7914 dns-tunnel 入站并锁定严格 TLS 校验）。"
	return 0
}

select_node_atomic() {
	target_id="$1"
	[ -n "$target_id" ] || target_id=$(mr_get mr_active_node)
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.sel.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_id" "$cand_cfg" "0" || return 1

	prev_cfg="$MR_DIR/.xray.prev.$$.json"
	had_prev_cfg="0"
	prev_id=$(mr_get mr_active_node)
	prev_host=$(mr_get mr_active_host)
	prev_name=$(mr_get mr_active_name)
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

	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"

	if [ "$(mr_get mr_enable)" = "1" ]; then
		if ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "节点切换热重载未通过，正在回滚上一节点配置..."
			if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
			if [ -n "$prev_id" ]; then mr_set mr_active_node "$prev_id"; else mr_del mr_active_node; fi
			if [ -n "$prev_host" ]; then mr_set mr_active_host "$prev_host"; else mr_del mr_active_host; fi
			if [ -n "$prev_name" ]; then mr_set mr_active_name "$prev_name"; else mr_del mr_active_name; fi
			rm -f "$prev_cfg"
			return 1
		fi
	fi
	rm -f "$prev_cfg"
	return 0
}

restore_sync_snapshot() {
	had_t="$1"; prev_t="$2"; had_c="$3"; prev_c="$4"
	p_list="$5"; p_cnt="$6"; p_id="$7"; p_host="$8"; p_name="$9"
	if [ "$had_t" = "1" ] && [ -f "$prev_t" ]; then mv -f "$prev_t" "$MR_NODES_TSV" >/dev/null 2>&1 || true; else rm -f "$MR_NODES_TSV" >/dev/null 2>&1 || true; fi
	if [ "$had_c" = "1" ] && [ -f "$prev_c" ]; then mv -f "$prev_c" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
	if [ -n "$p_list" ]; then mr_set mr_node_list "$p_list"; else mr_del mr_node_list; fi
	if [ -n "$p_cnt" ]; then mr_set mr_node_count "$p_cnt"; else mr_del mr_node_count; fi
	if [ -n "$p_id" ]; then mr_set mr_active_node "$p_id"; else mr_del mr_active_node; fi
	if [ -n "$p_host" ]; then mr_set mr_active_host "$p_host"; else mr_del mr_active_host; fi
	if [ -n "$p_name" ]; then mr_set mr_active_name "$p_name"; else mr_del mr_active_name; fi
	rm -f "$prev_t" "$prev_c" >/dev/null 2>&1 || true
}

refresh_nodes_from_sources() {
	mkdir -p "$MR_DIR" || { echo_date "创建配置目录 ${MR_DIR} 失败。"; return 1; }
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
	while IFS= read -r line || [ -n "$line" ]; do
		uri=$(printf '%s' "$line" | tr -d '\r\n ')
		case "$uri" in
			vless://*|vmess://*|ss://*)
				next=$((count + 1))
				p_rc=0
				parsed=$(parse_single_uri "$uri" "$next") || p_rc=$?
				if [ "$p_rc" -eq 2 ] && [ -n "$parsed" ]; then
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
		echo_date "未解析到有效节点（支持 VLESS Reality/TLS、VMess、Shadowsocks 链接与 Base64 订阅）。"
		rm -f "$work_tsv" "$cand_cfg"
		return 1
	fi

	if ! build_xray_config_from_tsv "$work_tsv" "$(mr_get mr_active_node)" "$cand_cfg"; then
		rm -f "$work_tsv" "$cand_cfg"
		return 1
	fi

	applied_hash=$(mr_get mr_applied_hash)
	if [ -z "$applied_hash" ] && [ -f "$MR_NODES_TSV" ]; then
		applied_hash=$(mr_sha256 "$MR_NODES_TSV" || true)
	fi
	new_hash=$(mr_sha256 "$work_tsv") || { rm -f "$work_tsv" "$cand_cfg"; return 1; }
	new_cfg_hash=$(mr_sha256 "$cand_cfg") || { rm -f "$work_tsv" "$cand_cfg"; return 1; }
	summary_json=$(awk -F '\t' 'BEGIN {printf "["} {printf "%s{\"id\":%s,\"proto\":\"%s\",\"name\":\"%s\",\"host\":\"%s\",\"port\":%s}", (NR>1?",":""), $1, $2, $3, $4, $5} END {printf "]"}' "$work_tsv")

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
	prev_count=$(mr_get mr_node_count)
	prev_id=$(mr_get mr_active_node)
	prev_host=$(mr_get mr_active_host)
	prev_name=$(mr_get mr_active_name)

	if ! commit_staged_file "$work_tsv" "$MR_NODES_TSV" || ! commit_staged_file "$cand_cfg" "$MR_XRAY_JSON"; then
		rm -f "$work_tsv" "$cand_cfg"
		echo_date "原子提交节点表或 xray.json 失败，已完整恢复原有配置。"
		restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
			"$prev_list" "$prev_count" "$prev_id" "$prev_host" "$prev_name"
		return 1
	fi

	mr_set mr_node_list "$summary_json"
	mr_set mr_node_count "$count"
	mr_set mr_active_node "$BUILT_NODE_ID"
	mr_set mr_active_host "$BUILT_NODE_HOST"
	mr_set mr_active_name "$BUILT_NODE_NAME"
	echo_date "成功解析并通过配置预检：共 ${count} 个节点，当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})。"

	need_reload="0"
	if [ "$(mr_get mr_enable)" = "1" ]; then
		loaded_cfg_hash=$(mr_get mr_loaded_cfg_hash)
		if [ "$applied_hash" != "$new_hash" ] || [ "$loaded_cfg_hash" != "$new_cfg_hash" ]; then
			need_reload="1"
		elif ! mr_check_runtime_health >/dev/null 2>&1; then
			need_reload="1"
		fi
	fi

	if [ "$need_reload" = "1" ]; then
		echo_date "检测到订阅节点变更、配置架构升级或运行态待恢复，正在热重载透明代理..."
		if ! /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "热重载未通过，已回滚候选节点表与配置，保留旧状态供下次重试！"
			restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
				"$prev_list" "$prev_count" "$prev_id" "$prev_host" "$prev_name"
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
	migrate_schema)
		migrate_xray_schema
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
