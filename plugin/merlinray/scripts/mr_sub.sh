#!/bin/sh
# MerlinV2Ray atomic subscription parser & S1/S2/S4 fingerprint-primary node controller

. /koolshare/scripts/mr_base.sh

BUILT_NODE_ID=""
BUILT_NODE_PROTO=""
BUILT_NODE_HOST=""
BUILT_NODE_NAME=""
BUILT_NODE_FP=""
BUILT_NODE_ROT_FP=""
COMMITTED_ACTIVE_GEN=""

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

mr_mask_outbound_addr() {
	moa_norm=$(mr_norm_outbound_identity "$1" || true)
	[ -n "$moa_norm" ] || moa_norm="$1"
	printf '%s' "$moa_norm" | awk '{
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
	nru_nob=$(mr_norm_outbound_identity "$nru_ob" || true)
	[ -n "$nru_nob" ] || return 1
	nru_h=$(mr_str_sha256 "${nru_pr}	${nru_nm}	${nru_nob}" || true)
	[ -n "$nru_h" ] || return 1
	nru_16="${nru_h%"${nru_h#????????????????}"}"
	printf 'u1:%s\n' "$nru_16"
}

# Resolves a row in nodes.tsv by 64-hex node_fp (+ optional name or name_sha) or explicit row id.
# Returns row id on unique match; rc=2 on duplicate/ambiguous match; rc=1 on missing.
mr_find_tsv_row_by_fp() {
	(
		ftf_tsv="$1"
		ftf_fp="$2"
		ftf_name_or_sha="${3:-}"
		[ -s "$ftf_tsv" ] && mr_valid_digest "$ftf_fp" || exit 1
		ftf_is_sha="0"
		mr_valid_digest "$ftf_name_or_sha" && ftf_is_sha="1"
		ftf_cnt=0
		ftf_hit=""
		ftf_named=0
		ftf_choice=""
		while IFS='	' read -r f_id _f_pr f_nm _f_ho _f_po f_ob; do
			[ -n "$f_id" ] && [ -n "$f_ob" ] || continue
			f_norm=$(mr_norm_outbound_identity "$f_ob" || true)
			[ -n "$f_norm" ] || continue
			f_fp=$(mr_str_sha256 "$f_norm" || true)
			if [ "$f_fp" = "$ftf_fp" ]; then
				ftf_cnt=$((ftf_cnt + 1))
				ftf_hit="$f_id"
				if [ -n "$ftf_name_or_sha" ]; then
					if [ "$ftf_is_sha" = "1" ]; then
						[ "$(mr_str_sha256 "$f_nm")" = "$ftf_name_or_sha" ] && { ftf_named=$((ftf_named + 1)); ftf_choice="$f_id"; }
					else
						[ "$f_nm" = "$ftf_name_or_sha" ] && { ftf_named=$((ftf_named + 1)); ftf_choice="$f_id"; }
					fi
				fi
			fi
		done <"$ftf_tsv"
		if [ "$ftf_cnt" -eq 1 ] && [ -n "$ftf_hit" ]; then
			printf '%s\n' "$ftf_hit"
			exit 0
		fi
		if [ "$ftf_cnt" -gt 1 ] && [ "$ftf_named" -eq 1 ] && [ -n "$ftf_choice" ]; then
			printf '%s\n' "$ftf_choice"
			exit 0
		fi
		[ "$ftf_cnt" -eq 0 ] || exit 2
		exit 1
	)
}

build_xray_config_from_tsv() {
	tsv_src="$1"
	target_spec="$2"
	out_cfg="$3"
	allow_fallback="${4:-1}"
	target_name_hint="${5:-}"
	[ -s "$tsv_src" ] || { echo_date "节点列表为空，请先同步订阅或导入节点链接。"; return 1; }
	target_id=""
	if [ -z "$target_spec" ]; then
		if mr_read_active_state allow_stale_gen; then
			target_spec="$as_fp"
			[ -z "$target_name_hint" ] && target_name_hint="$as_name"
		else
			target_spec=$(mr_get mr_active_fp)
			[ -z "$target_spec" ] && target_spec=$(mr_get mr_active_node)
		fi
	fi
	if mr_valid_digest "$target_spec"; then
		target_id=$(mr_find_tsv_row_by_fp "$tsv_src" "$target_spec" "$target_name_hint" || true)
	else
		target_id="$target_spec"
	fi
	line=""
	if [ -n "$target_id" ]; then
		line=$(awk -F '\t' -v id="$target_id" '$1 == id {print; found=1; exit} END {if (!found) exit 1}' "$tsv_src" 2>/dev/null || true)
	fi
	if [ -z "$line" ]; then
		if [ "$allow_fallback" != "1" ]; then
			echo_date "指定节点 ${target_spec:-unknown} 不存在、存在同名重复或因要求关闭 TLS 证书校验已被拒绝，保持现有可用配置。"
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

	# P2-2: transparent redir handles TCP (QUIC udp/443 is forced to fall back to TCP in filter FORWARD); omit unused "quic" sniffing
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
        "network": "tcp",
        "followRedirect": true
      },
      "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls"],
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
	BUILT_NODE_PROTO="$node_proto"
	BUILT_NODE_HOST="$node_host"
	BUILT_NODE_NAME="$node_name"
	BUILT_NODE_FP=$(mr_str_sha256 "$(mr_norm_outbound_identity "$outbound_json")" || true)
	BUILT_NODE_ROT_FP=$(mr_rotation_skeleton_fp "$node_proto" "$node_name" "$outbound_json" || true)
	return 0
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
	if [ -n "$cnt_ver" ] && [ "$(mr_get mr_node_list_ver)" = "$cnt_ver" ] &&
	   [ "$(mr_get mr_node_count)" = "$cnt_count" ] && [ "$(mr_get mr_node_list)" = "$cnt_list" ]; then
		return 0
	fi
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

mr_calc_other_fps() {
	cof_tsv="$1"
	cof_excl_fp="$2"
	cof_excl_name="${3:-}"
	[ -s "$cof_tsv" ] || { printf '\n'; return 0; }
	cof_by_fp="0"
	mr_valid_digest "$cof_excl_fp" && cof_by_fp="1"
	cof_out=""
	while IFS='	' read -r c_id _c_pr c_nm _c_ho _c_po c_ob; do
		[ -n "$c_id" ] || continue
		c_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$c_ob")" || true)
		[ -n "$c_fp" ] || continue
		if [ "$cof_by_fp" = "1" ]; then
			if [ "$c_fp" = "$cof_excl_fp" ] && { [ -z "$cof_excl_name" ] || [ "$c_nm" = "$cof_excl_name" ]; }; then
				continue
			fi
		elif [ "$c_id" = "$cof_excl_fp" ]; then
			continue
		fi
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

# S2 Atomic Active-Node Commit:
# Commits one JSON key mr_active_state with monotonically increasing generation via mr_set_checked,
# then mirrors read-only legacy display fields for backward compatibility.
mr_commit_active_node_dbus() {
	can_tsv="$1"
	can_id="$2"
	can_host="$3"
	can_name="$4"
	can_fp="$5"
	can_rot_fp="$6"
	can_proto="${7:-}"
	mr_valid_digest "$can_fp" && [ -n "$can_name" ] && [ -n "$can_host" ] || return 1
	case "$can_id" in ''|0*|*[!0-9]*) return 1 ;; esac
	if [ -z "$can_proto" ] && [ -s "$can_tsv" ]; then
		can_proto=$(awk -F '\t' -v id="$can_id" '$1 == id {print $2; exit}' "$can_tsv" 2>/dev/null || true)
	fi
	can_other_fps=$(mr_calc_other_fps "$can_tsv" "$can_fp" "$can_name")
	[ -n "$can_other_fps" ] || can_other_fps="NONE"
	can_gen=$(mr_next_active_gen)
	can_json=$(printf '{"gen":%s,"fp":"%s","name":"%s","host":"%s","proto":"%s","rot_fp":"%s","other_fps":"%s","row":%s}' \
		"$can_gen" "$can_fp" "$(mr_jesc_str "$can_name")" "$(mr_jesc_str "$can_host")" \
		"$(mr_jesc_str "$can_proto")" "$(mr_jesc_str "$can_rot_fp")" "$(mr_jesc_str "$can_other_fps")" "$can_id")

	mr_clear_reselect_required || return 1
	mr_set_checked mr_active_state "$can_json" || return 1
	mr_record_gen_hw "$can_gen"
	mr_set_checked mr_active_node "$can_id" || return 1
	mr_set_checked mr_active_host "$can_host" || return 1
	mr_set_checked mr_active_name "$can_name" || return 1
	mr_set_checked mr_active_fp "$can_fp" || return 1
	if [ -n "$can_rot_fp" ]; then
		mr_set_checked mr_active_rot_fp "$can_rot_fp" || return 1
	else
		mr_del_checked mr_active_rot_fp || return 1
	fi
	mr_set_checked mr_prior_other_fps "$can_other_fps" || return 1
	COMMITTED_ACTIVE_GEN="$can_gen"
	return 0
}

mr_clear_active_node_dbus() {
	mr_del mr_active_state
	mr_del mr_active_node
	mr_del mr_active_host
	mr_del mr_active_name
	mr_del mr_active_fp
	mr_del mr_active_rot_fp
	mr_del mr_prior_other_fps
}

# Restores a captured active-state snapshot with a NEW monotonic generation (gen+1) so planned rollbacks never move gen backward.
mr_restore_active_snapshot() {
	ras_raw="$1"
	ras_id="$2"
	ras_host="$3"
	ras_name="$4"
	ras_fp="$5"
	ras_rfp="$6"
	ras_ofps="$7"
	ras_req="$8"
	if [ -n "$ras_raw" ] && mr_parse_active_state_raw "$ras_raw"; then
		ras_next_gen=$(mr_next_active_gen)
		ras_rebuilt=$(printf '{"gen":%s,"fp":"%s","name":"%s","host":"%s","proto":"%s","rot_fp":"%s","other_fps":"%s","row":%s}' \
			"$ras_next_gen" "$as_fp" "$(mr_jesc_str "$as_name")" "$(mr_jesc_str "$as_host")" \
			"$(mr_jesc_str "$as_proto")" "$(mr_jesc_str "$as_rot_fp")" "$(mr_jesc_str "$as_other_fps")" "${as_row:-1}")
		if mr_set_checked mr_active_state "$ras_rebuilt"; then
			mr_record_gen_hw "$ras_next_gen"
		else
			mr_restore_kv mr_active_state "$ras_raw"
		fi
	else
		mr_restore_kv mr_active_state "$ras_raw"
	fi
	mr_restore_kv mr_active_node "$ras_id"
	mr_restore_kv mr_active_host "$ras_host"
	mr_restore_kv mr_active_name "$ras_name"
	mr_restore_kv mr_active_fp "$ras_fp"
	mr_restore_kv mr_active_rot_fp "$ras_rfp"
	mr_restore_kv mr_prior_other_fps "$ras_ofps"
	if [ "$ras_req" = "1" ]; then
		mr_mark_reselect_required || true
	else
		rm -f "$MR_RESELECT_FILE" >/dev/null 2>&1 || true
		mr_restore_kv mr_reselect_required ""
	fi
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
		ftl_label="${3:-}"
		ftl_named=0
		while IFS='	' read -r ftl_id _ftl_rest; do
			[ -n "$ftl_id" ] || continue
			ftl_cand=$(mr_probe_tsv_row_cfg_sha "$ftl_tsv" "$ftl_id" || true)
			if [ -n "$ftl_cand" ] && [ "$ftl_cand" = "$ftl_sha" ]; then
				ftl_cnt=$((ftl_cnt + 1))
				ftl_hit="$ftl_id"
				if [ -n "$ftl_label" ]; then
					ftl_name=$(printf '%s\n' "$_ftl_rest" | awk -F '\t' '{print $2}')
					if [ "$(mr_str_sha256 "$ftl_name")" = "$ftl_label" ]; then
						ftl_named=$((ftl_named + 1))
						ftl_choice="$ftl_id"
					fi
				fi
			fi
		done <"$ftl_tsv"
		if [ "$ftl_cnt" -eq 1 ] && [ -n "$ftl_hit" ]; then
			printf '%s\n' "$ftl_hit"
			exit 0
		fi
		if [ "$ftl_named" -eq 1 ]; then
			printf '%s\n' "$ftl_choice"
			exit 0
		fi
		[ "$ftl_cnt" -eq 0 ] || exit 2
		exit 1
	)
}

# S8(a): When subscription update removes or makes the active node ambiguous:
# - If a live proxy data plane is currently running (mr_enable=1 && mr_runtime_procs_alive) and keep_live_allowed=1,
#   keep the running Xray & ChinaDNS-NG processes alive without dropping active TCP sessions, and mark mr_reselect_required=1!
# - Otherwise (stopped, dead daemons, or 0 valid nodes when all TLS rejected without live keep), stop/clear cleanly.
mr_enter_reselect_state() {
	ers_tsv_src="$1"
	ers_json="$2"
	ers_cnt="$3"
	ers_ver="$4"
	ers_force_stop="${5:-0}"
	STOP_DNS_RESTORE_FAILED="0"
	ERS_KEPT_LIVE="0"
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
	mr_clear_active_node_dbus
	mr_del mr_applied_hash
	mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
	if [ "$ers_force_stop" != "1" ] && [ "$(mr_get mr_enable)" = "1" ] && mr_runtime_procs_alive; then
		ERS_KEPT_LIVE="1"
	else
		mr_stop_proxy_for_reselect
	fi
	if [ "$ers_tbl_ok" != "1" ]; then
		mr_tbl_commit_fail_msg
	fi
}

# S1 Pure Two-State Runtime Reconciliation:
# 1) Process-bound .live record present -> align all derived caches (xray.json, mr_node_list*, mr_active_state, mr_loaded_cfg_hash) without restarting Xray.
# 2) Process-bound .live record absent/invalid while Xray is alive -> runtime identity is UNKNOWN; never infer from disk or DBus (return 2).
# Return codes:
#   0: consistent or caches aligned to .live without restarting Xray
#   1: nothing to reconcile (disabled, no live Xray, or sync_entry with valid .live awaiting new table fetch)
#   2: unknown runtime identity or unresolvable against current local table -> preserve running Xray untouched
mr_live_reconcile() {
	lr_have_live_receipt=0
	[ "${1:-}" = preflight ] || [ "$(mr_get mr_enable)" = "1" ] || return 1
	lr_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	[ -n "$lr_xpid" ] || return 1

	if mr_is_reselect_required; then
		if mr_runtime_procs_alive; then
			return 2
		fi
		return 1
	fi

	# State 2: Missing or stale .live record -> runtime identity is strictly UNKNOWN (never fall back to DBus or disk!)
	if ! mr_read_live_state "$lr_xpid"; then
		mr_runtime_procs_alive || return 1
		echo_date "当前代理仍在运行，但原子运行记录不可用，进程身份未知。已保留现有连接不重启，请手动选择节点。"
		return 2
	fi

	# State 1: Verified process-bound .live record (<ls_pid, ls_ticks, ls_cfg, ls_fp, ls_label, ls_mode, ls_gen>)
	lr_have_live_receipt=1
	lr_loaded="$ls_cfg"
	lr_fp="$ls_fp"
	lr_label="$ls_label"
	lr_mode="$ls_mode"
	lr_gen="$ls_gen"
	lr_dbus=$(mr_get mr_loaded_cfg_hash)
	lr_disk=""
	[ -s "$MR_XRAY_JSON" ] && lr_disk=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null || true)

	if [ ! -s "$MR_NODES_TSV" ]; then
		# If sync/cron is about to fetch the table from subscription, let it match ls_fp + ls_label against the newly fetched table.
		if [ "${MR_RECONCILE_CTX:-}" = "sync" ]; then
			return 1
		fi
		if [ "$lr_disk" = "$lr_loaded" ] && mr_active_matches_disk; then
			if [ "$lr_dbus" != "$lr_loaded" ]; then
				mr_set_checked mr_loaded_cfg_hash "$lr_loaded" || return 2
			fi
			return 0
		fi
		mr_runtime_procs_alive || return 1
		echo_date "节点表缺失且本地缓存落后于运行记录。已保留当前连接不重启，请同步订阅恢复节点表。"
		return 2
	fi

	lr_find_rc=0
	lr_live_id=$(mr_find_tsv_row_by_fp "$MR_NODES_TSV" "$lr_fp" "$lr_label") || lr_find_rc=$?
	if [ "$lr_find_rc" -ne 0 ] || [ -z "$lr_live_id" ]; then
		# During sync/cron, allow fetching the latest subscription to see if ls_fp exists upstream or enter S8(a) pending-reselect.
		if [ "${MR_RECONCILE_CTX:-}" = "sync" ]; then
			return 1
		fi
		mr_runtime_procs_alive || return 1
		if [ "$lr_find_rc" -eq 2 ]; then
			echo_date "多个节点与运行中配置指纹及名称相同，无法唯一对齐缓存。已保留当前连接不重启，请手动选择节点。"
		else
			echo_date "当前运行节点指纹不在本地节点表中，已保留现有连接不重启，请同步列表或手动选择节点。"
		fi
		return 2
	fi

	lr_probe="/tmp/.mr_live_probe.$$.json"
	MR_PROBE_NO_TEST="1"
	if ! build_xray_config_from_tsv "$MR_NODES_TSV" "$lr_live_id" "$lr_probe" "0" >/dev/null 2>&1; then
		MR_PROBE_NO_TEST="0"
		rm -f "$lr_probe" >/dev/null 2>&1 || true
		[ "${MR_RECONCILE_CTX:-}" = "sync" ] && return 1
		return 2
	fi
	MR_PROBE_NO_TEST="0"
	lr_tmp_sha=$(mr_sha256 "$lr_probe" 2>/dev/null || true)
	if [ -z "$lr_tmp_sha" ] || [ "$lr_tmp_sha" != "$lr_loaded" ]; then
		rm -f "$lr_probe" >/dev/null 2>&1 || true
		if [ "${MR_RECONCILE_CTX:-}" = "sync" ]; then
			return 1
		fi
		return 2
	fi

	# Ensure live process did not exit or change during probe
	if [ "$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN")" != "$lr_xpid" ] ||
	   ! mr_read_live_state "$lr_xpid" || [ "$ls_cfg" != "$lr_loaded" ] || [ "$ls_fp" != "$lr_fp" ] || [ "$ls_label" != "$lr_label" ]; then
		rm -f "$lr_probe" >/dev/null 2>&1 || true
		return 2
	fi

	lr_fixed=""
	if [ "$lr_disk" != "$lr_loaded" ]; then
		lr_stage="$MR_DIR/.xray.live.$$.json"
		if ! cp -f "$lr_probe" "$lr_stage" >/dev/null 2>&1 || ! commit_staged_file "$lr_stage" "$MR_XRAY_JSON"; then
			rm -f "$lr_probe" "$lr_stage" >/dev/null 2>&1 || true
			return 2
		fi
		lr_fixed="磁盘配置"
	fi
	rm -f "$lr_probe" >/dev/null 2>&1 || true

	# Ensure node-list DBus cache matches nodes.tsv
	lr_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
	mr_build_node_summary_and_ver "$MR_NODES_TSV"
	if [ "$(mr_get mr_node_list_ver)" != "$NODE_LIST_VER" ] || [ "$(mr_get mr_node_count)" != "$lr_cnt" ] || [ "$(mr_get mr_node_list)" != "$NODE_SUMMARY_JSON" ]; then
		if ! mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$lr_cnt" "$NODE_LIST_VER"; then
			return 2
		fi
		lr_fixed="${lr_fixed:+${lr_fixed}与}节点列表缓存"
	fi

	if ! mr_active_matches_disk; then
		if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP" "$BUILT_NODE_PROTO"; then
			echo_date "以运行记录为准修复原子活动节点缓存时 DBus 写入失败，已保持现有连接不重启。"
			return 2
		fi
		if [ -n "$COMMITTED_ACTIVE_GEN" ] && [ "$COMMITTED_ACTIVE_GEN" -gt "$lr_gen" ] 2>/dev/null; then
			mr_write_live_state "$lr_xpid" "$lr_loaded" "$lr_fp" "$lr_label" "$lr_mode" "$COMMITTED_ACTIVE_GEN" >/dev/null 2>&1 || true
		fi
		lr_fixed="${lr_fixed:+${lr_fixed}与}活动节点缓存"
	fi

	if [ "$(mr_get mr_loaded_cfg_hash)" != "$lr_loaded" ]; then
		mr_set_checked mr_loaded_cfg_hash "$lr_loaded" || return 2
		lr_fixed="${lr_fixed:+${lr_fixed}与}已加载配置摘要"
	fi

	if [ -n "$lr_fixed" ]; then
		echo_date "检测到${lr_fixed}落后于进程运行记录，已按运行指纹对齐缓存（节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}]），未重启代理进程，现有连接不断流。"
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
		b_nob=$(mr_norm_outbound_identity "$b_ob" || true)
		b_fp=$(mr_str_sha256 "$b_nob" || true)
		b_uid=$(mr_node_row_uid "$b_pr" "$b_nm" "$b_ob" || true)
		bns_json="${bns_json}${bns_sep}{\"id\":${b_id},\"proto\":\"${b_pr}\",\"name\":\"${b_nm}\",\"host\":\"${b_ho}\",\"port\":${b_po},\"fp\":\"${b_fp}\",\"uid\":\"${b_uid}\"}"
		bns_acc="${bns_acc}${bns_acc:+|}${b_id}=${b_uid}"
		bns_sep=","
	done <"$bns_tsv"
	bns_json="${bns_json}]"
	bns_vh=$(mr_str_sha256 "$bns_acc" || true)
	bns_v16="${bns_vh%"${bns_vh#????????????????}"}"
	NODE_SUMMARY_JSON="$bns_json"
	NODE_LIST_VER="v1:${bns_v16:-empty}"
}

# S4 Fingerprint-Primary RPC Selection Verifier:
# Resolves target row by fp + ver + uid (with target_id verified as row match).
mr_verify_rpc_select_identity() {
	vrs_tsv="$1"
	vrs_id="$2"
	vrs_ver="$3"
	vrs_uid="$4"
	vrs_fp="${5:-}"
	VERIFIED_RPC_ROW_ID=""
	if [ ! -s "$vrs_tsv" ]; then
		echo_date "当前节点列表为空，请先同步订阅或导入节点链接。"
		return 1
	fi
	if [ -z "$vrs_ver" ] || [ -z "$vrs_uid" ]; then
		echo_date "节点切换请求缺少列表版本或目标节点标识（可能来自未刷新的旧页面），已拒绝切换并保持原连接，请刷新面板页面后重试！"
		return 1
	fi
	if [ -n "$vrs_fp" ] && ! mr_valid_digest "$vrs_fp"; then
		echo_date "节点切换请求携带的节点指纹格式无效，已拒绝切换并保持原连接！"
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
			if [ "$vrs_ver" != "$NODE_LIST_VER" ]; then
				echo_date "节点列表已在后台更新（旧页面版本与当前节点表不匹配），为防止误连其他节点已拒绝切换，请刷新面板后重新选择！"
				return 1
			fi
			vrs_match_id=""
			vrs_match_fp=""
			vrs_uid_cnt=0
			while IFS='	' read -r vr_id vr_pr vr_nm _vr_ho _vr_po vr_ob; do
				[ -n "$vr_id" ] || continue
				vr_u=$(mr_node_row_uid "$vr_pr" "$vr_nm" "$vr_ob" || true)
				if [ "$vr_u" = "$vrs_uid" ]; then
					vr_f=$(mr_str_sha256 "$(mr_norm_outbound_identity "$vr_ob")" || true)
					if [ -z "$vrs_fp" ] || [ "$vr_f" = "$vrs_fp" ]; then
						vrs_uid_cnt=$((vrs_uid_cnt + 1))
						vrs_match_id="$vr_id"
						vrs_match_fp="$vr_f"
					fi
				fi
			done <"$vrs_tsv"
			if [ "$vrs_uid_cnt" -eq 0 ] || [ -z "$vrs_match_id" ]; then
				echo_date "目标节点指纹与标识在当前节点表中不存在或不匹配，已拒绝切换并保持原连接，请刷新面板后重试！"
				return 1
			fi
			if [ "$vrs_uid_cnt" -ne 1 ]; then
				echo_date "目标节点在当前节点表中存在完全重复项（指纹与名称均相同），已拒绝切换并保持原连接，请先清理重复节点！"
				return 1
			fi
			if [ -n "$vrs_id" ] && [ "$vrs_id" != "$vrs_match_id" ]; then
				echo_date "节点切换请求的行号与节点指纹不一致，已拒绝切换，请刷新面板后重新选择！"
				return 1
			fi
			VERIFIED_RPC_ROW_ID="$vrs_match_id"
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

# Resolves active node identity in a new nodes.tsv purely by canonical node_fp (+ name / name_sha tie-breaker,
# and rotation skeleton fp when upstream rotates only the server IP while preserving credentials & remark).
resolve_active_identity_in_tsv() {
	rai_tsv="$1"
	rai_fp="$2"
	rai_name="$3"
	rai_name_sha="$4"
	rai_proto="$5"
	rai_rot_fp="$6"
	rai_prior_other_fps="${7:-NONE}"
	[ -s "$rai_tsv" ] && mr_valid_digest "$rai_fp" || { printf 'missing\n'; return 1; }

	rai_ob_cnt=0
	rai_ob_id=""
	rai_nm_cnt=0
	rai_nm_id=""
	rai_rot_cnt=0
	rai_rot_id=""
	while IFS='	' read -r r_id r_pr r_nm _r_ho _r_po r_ob; do
		[ -n "$r_id" ] && [ -n "$r_ob" ] || continue
		r_norm=$(mr_norm_outbound_identity "$r_ob" || true)
		[ -n "$r_norm" ] || continue
		r_fp=$(mr_str_sha256 "$r_norm" || true)
		r_raw_fp=$(mr_str_sha256 "$r_ob" || true)
		if { [ -n "$r_fp" ] && [ "$r_fp" = "$rai_fp" ]; } || { [ -n "$r_raw_fp" ] && [ "$r_raw_fp" = "$rai_fp" ]; }; then
			rai_ob_cnt=$((rai_ob_cnt + 1))
			rai_ob_id="$r_id"
			if [ -n "$rai_name" ] && [ "$r_nm" = "$rai_name" ]; then
				rai_nm_cnt=$((rai_nm_cnt + 1))
				rai_nm_id="$r_id"
			elif [ -z "$rai_name" ] && mr_valid_digest "$rai_name_sha" && [ "$(mr_str_sha256 "$r_nm")" = "$rai_name_sha" ]; then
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
	target_spec="$1"
	target_name_hint="${2:-}"
	if mr_is_reselect_required; then
		echo_date "原选定节点在订阅更新后已失效或存在歧义，请先手动重新选择有效节点！"
		return 1
	fi
	if [ -z "$target_spec" ] && ! mr_read_active_state allow_stale_gen && [ -z "$(mr_get mr_active_fp)" ] && [ -z "$(mr_get mr_active_node)" ]; then
		echo_date "当前未指定已确认的活动节点，拒绝默认选用首行节点，请先手动选择合规节点！"
		return 1
	fi
	if [ -z "$target_name_hint" ] && [ -n "$target_spec" ] && mr_read_active_state allow_stale_gen && [ "$as_fp" = "$target_spec" ]; then
		target_name_hint="$as_name"
	fi
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.build.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_spec" "$cand_cfg" "0" "$target_name_hint" || return 1
	bxc_prev_cfg="$MR_DIR/.xray.bprev.$$.json"
	bxc_had_prev="0"
	bxc_p_raw=$(mr_get mr_active_state)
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
	if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP" "$BUILT_NODE_PROTO"; then
		if [ "$bxc_had_prev" = "1" ]; then mv -f "$bxc_prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
		mr_restore_active_snapshot "$bxc_p_raw" "$bxc_p_id" "$bxc_p_host" "$bxc_p_name" "$bxc_p_fp" "$bxc_p_rfp" "$bxc_p_ofps" "$bxc_p_req"
		rm -f "$bxc_prev_cfg"
		echo_date "写入当前节点原子 DBus 状态失败，已回滚配置文件并保持原状态。"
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
	old_sel_other=$(mr_get mr_prior_other_fps)
	if mr_read_active_state allow_stale_gen; then
		old_sel_id="$as_row"
		old_sel_name="$as_name"
		old_sel_fp="$as_fp"
		old_sel_rot_fp="$as_rot_fp"
		old_sel_other="$as_other_fps"
	fi
	old_sel_ob=""
	old_sel_proto=""
	if [ -n "$old_sel_id" ]; then
		old_sel_ob=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $6; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		old_sel_proto=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $2; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		if [ -z "$old_sel_name" ]; then
			old_sel_name=$(awk -F '\t' -v id="$old_sel_id" '$1 == id {print $3; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
		fi
		if [ -z "$old_sel_fp" ] && [ -n "$old_sel_ob" ]; then
			old_sel_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$old_sel_ob")" || true)
		fi
		if [ -z "$old_sel_other" ]; then
			old_sel_other=$(mr_calc_other_fps "$MR_NODES_TSV" "${old_sel_fp:-$old_sel_id}" "$old_sel_name")
		fi
	fi
	clean_tsv="$MR_DIR/.nodes.clean.$$.tsv"
	awk -F '\t' '
	tolower($6) !~ /"(allowinsecure|insecure|skip-cert-verify|skipcertverify|tlsallowinsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")/ {
		n++
		printf "%d\t%s\t%s\t%s\t%s\t%s\n", n, $2, $3, $4, $5, $6
	}' "$MR_NODES_TSV" >"$clean_tsv" || { rm -f "$clean_tsv"; return 1; }
	if [ ! -s "$clean_tsv" ]; then
		rm -f "$clean_tsv"
		echo_date "旧版节点表中所有节点均要求关闭 TLS 证书校验，已拒绝启用不安全节点。"
		return 1
	fi
	commit_staged_file "$clean_tsv" "$MR_NODES_TSV" || { rm -f "$clean_tsv"; return 1; }
	new_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
	mr_build_node_summary_and_ver "$MR_NODES_TSV"
	mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$new_cnt" "$NODE_LIST_VER" || { mr_tbl_commit_fail_msg; return 1; }
	echo_date "已从旧版节点表中剔除要求跳过 TLS 证书校验的不安全节点，保留 ${new_cnt} 个合规节点。"
	if [ -n "$old_sel_fp" ] || [ -n "$old_sel_id" ]; then
		if [ -n "$old_sel_ob" ] && mr_has_insecure_tls_setting "$old_sel_ob"; then
			mr_mark_reselect_required || true
			mr_clear_active_node_dbus
			rm -f "$MR_XRAY_JSON"
			echo_date "原选定旧版节点要求跳过 TLS 证书校验已被剔除，请手动重新选择合规节点！"
			return 1
		fi
		sc_res=$(resolve_active_identity_in_tsv "$MR_NODES_TSV" "$old_sel_fp" "$old_sel_name" "" "$old_sel_proto" "$old_sel_rot_fp" "${old_sel_other:-NONE}")
		case "$sc_res" in
			ok:*)
				sc_new_id=${sc_res#ok:}
				sc_row=$(awk -F '\t' -v id="$sc_new_id" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
				sc_pr=$(printf '%s\n' "$sc_row" | awk -F '\t' '{print $2}')
				sc_nm=$(printf '%s\n' "$sc_row" | awk -F '\t' '{print $3}')
				sc_ho=$(printf '%s\n' "$sc_row" | awk -F '\t' '{print $4}')
				sc_ob=$(printf '%s\n' "$sc_row" | awk -F '\t' '{print $6}')
				sc_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$sc_ob")" || true)
				sc_rfp=$(mr_rotation_skeleton_fp "$sc_pr" "$sc_nm" "$sc_ob" || true)
				mr_commit_active_node_dbus "$MR_NODES_TSV" "$sc_new_id" "$sc_ho" "$sc_nm" "$sc_fp" "$sc_rfp" "$sc_pr" || return 1
				;;
			*)
				mr_mark_reselect_required || true
				mr_clear_active_node_dbus
				rm -f "$MR_XRAY_JSON"
				echo_date "原选定节点在清理不安全节点后无法唯一匹配，请手动重新选择节点！"
				return 1
				;;
		esac
	fi
	return 0
}

mr_prepare_live_identity() {
	if [ -n "${MR_COMMITTED_TARGET:-}" ]; then
		[ "${MR_TX_LOCK_HELD:-}" = 1 ] && mr_valid_digest "$MR_COMMITTED_TARGET" &&
			[ -s "$MR_NODES_TSV" ] && mr_active_matches_disk &&
			[ "$(mr_sha256 "$MR_XRAY_JSON")" = "$MR_COMMITTED_TARGET" ]
		return $?
	fi
	pi_pid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	[ -n "$pi_pid" ] || return 0
	pi_rc=0
	mr_live_reconcile preflight || pi_rc=$?
	if [ "$pi_rc" -eq 0 ]; then
		return 0
	fi
	echo_date "当前运行节点无法唯一确认（运行记录缺失或不在本地节点表），未覆盖配置。请同步列表并手动选择节点。"
	return 1
}

ensure_node_identity_metadata() {
	mr_prepare_live_identity || return 1
	# If Xray is live and non-explicit, mr_prepare_live_identity already verified & reconciled all caches to .live!
	enm_live_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	if [ -n "$enm_live_xpid" ] && [ -z "${MR_COMMITTED_TARGET:-}" ]; then
		return 0
	fi
	if [ -z "$enm_live_xpid" ]; then
		rm -f "$MR_LIVE_STATE" >/dev/null 2>&1 || true
		mr_del mr_loaded_cfg_hash
	fi

	enm_prev_ver=$(mr_get mr_node_list_ver)
	enm_had_v1="0"
	case "$enm_prev_ver" in
		v1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) enm_had_v1="1" ;;
	esac
	scrub_legacy_insecure_nodes_tsv || return 1

	if [ ! -s "$MR_NODES_TSV" ]; then
		enm_cur_list=$(mr_get mr_node_list)
		case "$enm_cur_list" in
			''|'[]')
				mr_commit_node_table_dbus "[]" "0" "v1:empty" || { mr_tbl_commit_fail_msg; return 1; }
				;;
			*)
				mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
				;;
		esac
		return 0
	fi

	enm_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
	mr_build_node_summary_and_ver "$MR_NODES_TSV"
	mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$enm_cnt" "$NODE_LIST_VER" || { mr_tbl_commit_fail_msg; return 1; }
	mr_is_reselect_required && return 0

	# Cold/stopped or MR_COMMITTED_TARGET state validation:
	if [ -n "${MR_COMMITTED_TARGET:-}" ]; then
		return 0
	fi

	enm_raw_as=$(mr_get mr_active_state)
	enm_has_as="0"
	if [ -n "$enm_raw_as" ]; then
		if ! mr_read_active_state; then
			echo_date "检测到 DBus 原子活动状态（mr_active_state）损坏或代际回退，已拒绝自动覆盖，请手动重新选择节点！"
			return 1
		fi
		enm_has_as="1"
		# Check for torn legacy display keys when mr_active_state exists
		if { [ -n "$(mr_get mr_active_node)" ] && [ "$(mr_get mr_active_node)" != "$as_row" ]; } ||
		   { [ -n "$(mr_get mr_active_fp)" ] && [ "$(mr_get mr_active_fp)" != "$as_fp" ]; } ||
		   { [ -n "$(mr_get mr_active_name)" ] && [ "$(mr_get mr_active_name)" != "$as_name" ]; } ||
		   { [ -n "$(mr_get mr_active_host)" ] && [ "$(mr_get mr_active_host)" != "$as_host" ]; }; then
			echo_date "检测到 DBus 活动节点展示键与原子状态分裂不一致，已拒绝未确认覆盖，请手动选择目标节点！"
			return 1
		fi
	fi

	enm_leg_id=$(mr_get mr_active_node)
	enm_leg_fp=$(mr_get mr_active_fp)
	enm_leg_nm=$(mr_get mr_active_name)
	enm_cfg_fp=""
	if [ -s "$MR_XRAY_JSON" ]; then
		enm_cfg_norm=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
		[ -n "$enm_cfg_norm" ] && enm_cfg_fp=$(mr_str_sha256 "$enm_cfg_norm" || true)
	fi

	enm_target_fp=""
	enm_target_nm=""
	if [ "$enm_has_as" = "1" ]; then
		if [ -n "$enm_cfg_fp" ] && [ "$enm_cfg_fp" != "$as_fp" ]; then
			echo_date "检测到磁盘 xray.json 与 DBus 原子活动节点指纹不一致，已拒绝未确认覆盖，请先手动选择目标节点！"
			return 1
		fi
		enm_target_fp="$as_fp"
		enm_target_nm="$as_name"
	else
		if [ "$(mr_read_gen_hw)" -gt 0 ] 2>/dev/null || { [ "$enm_had_v1" = "1" ] && [ -z "$enm_leg_fp" ] && { [ -n "$enm_leg_id" ] || [ -n "$enm_cfg_fp" ]; }; }; then
			echo_date "检测到 DBus 原子活动状态缺失或回退，拒绝从旧版行号或磁盘配置推断活动节点，请手动重新选择节点！"
			return 1
		fi
		# Legacy upgrade path (pre-v1.0.14 had no mr_active_state and gen_hw == 0)
		enm_row_fp=""
		enm_row_nm=""
		if [ -n "$enm_leg_id" ]; then
			enm_r_line=$(awk -F '\t' -v id="$enm_leg_id" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
			if [ -n "$enm_r_line" ]; then
				enm_row_nm=$(printf '%s\n' "$enm_r_line" | awk -F '\t' '{print $3}')
				enm_r_ob=$(printf '%s\n' "$enm_r_line" | awk -F '\t' '{print $6}')
				[ -n "$enm_r_ob" ] && enm_row_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$enm_r_ob")" || true)
			fi
		fi
		if [ -n "$enm_leg_fp" ] && [ -n "$enm_row_fp" ] && [ "$enm_leg_fp" != "$enm_row_fp" ]; then
			echo_date "检测到旧版 DBus 行号与指纹冲突，已拒绝自动覆盖，请手动选择目标节点！"
			return 1
		fi
		enm_cand_fp="${enm_leg_fp:-$enm_row_fp}"
		if [ -n "$enm_cfg_fp" ]; then
			if [ -n "$enm_cand_fp" ] && [ "$enm_cand_fp" != "$enm_cfg_fp" ]; then
				echo_date "检测到磁盘 xray.json 与 DBus 活动节点身份不一致，已拒绝未确认覆盖，请先手动选择目标节点！"
				return 1
			fi
			if [ -z "$enm_cand_fp" ] && { [ "$enm_had_v1" = "1" ] || [ "$(mr_read_gen_hw)" -gt 0 ] 2>/dev/null; }; then
				echo_date "检测到 DBus 活动节点记录缺失，拒绝从旧磁盘配置自动推测活动节点，请手动选择节点！"
				return 1
			fi
			enm_target_fp="$enm_cfg_fp"
			enm_target_nm="${enm_leg_nm:-$enm_row_nm}"
		elif [ -n "$enm_cand_fp" ]; then
			enm_target_fp="$enm_cand_fp"
			enm_target_nm="${enm_leg_nm:-$enm_row_nm}"
		fi
	fi

	if [ -n "$enm_target_fp" ]; then
		enm_f_rc=0
		enm_mid=$(mr_find_tsv_row_by_fp "$MR_NODES_TSV" "$enm_target_fp" "$enm_target_nm") || enm_f_rc=$?
		if [ "$enm_f_rc" -eq 0 ] && [ -n "$enm_mid" ]; then
			enm_mrow=$(awk -F '\t' -v id="$enm_mid" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
			enm_mpr=$(printf '%s\n' "$enm_mrow" | awk -F '\t' '{print $2}')
			enm_mnm=$(printf '%s\n' "$enm_mrow" | awk -F '\t' '{print $3}')
			enm_mho=$(printf '%s\n' "$enm_mrow" | awk -F '\t' '{print $4}')
			enm_mob=$(printf '%s\n' "$enm_mrow" | awk -F '\t' '{print $6}')
			enm_rfp=$(mr_rotation_skeleton_fp "$enm_mpr" "$enm_mnm" "$enm_mob" || true)
			if ! mr_active_matches_disk; then
				mr_commit_active_node_dbus "$MR_NODES_TSV" "$enm_mid" "$enm_mho" "$enm_mnm" "$enm_target_fp" "$enm_rfp" "$enm_mpr" || return 1
			fi
		fi
	fi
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
			if ! mr_read_active_state; then
				echo_date "当前节点表缺少已核验的原子活动节点状态，请先手动选择合规节点后再启动！"
				return 1
			fi
			mxs_cfg_norm=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
			mxs_cfg_fp=""
			[ -n "$mxs_cfg_norm" ] && mxs_cfg_fp=$(mr_str_sha256 "$mxs_cfg_norm" || true)
			if [ -z "$mxs_cfg_fp" ] || [ "$as_fp" != "$mxs_cfg_fp" ] || ! mr_active_matches_disk; then
				build_xray_config "$as_fp" "$as_name" || return 1
			fi
		elif ! mr_active_matches_disk; then
			echo_date "节点表缺失且 DBus 原子活动节点状态与磁盘 xray.json 不一致或已缺失，已拒绝未确认启动，请先同步订阅并选择节点！"
			return 1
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
		echo_date "旧版 xray.json 自动迁移至 v1.0.14 合规架构失败。"
		return 1
	fi
	echo_date "已自动将旧版 xray.json 迁移至 v1.0.14 架构（补齐 127.0.0.1:7914 dns-tunnel 入站并锁定严格 TLS 校验）。"
	return 0
}

select_node_atomic() {
	target_spec="$1"
	sel_mode="${2:-cli}"
	sel_name_hint="${3:-}"
	sel_ver=""
	sel_uid=""
	sel_fp=""
	if [ -z "$target_spec" ] || [ "$sel_mode" = "rpc" ]; then
		if [ -z "$target_spec" ]; then
			target_spec=$(mr_get mr_select_target)
		fi
		sel_ver=$(mr_get mr_select_ver)
		sel_uid=$(mr_get mr_select_uid)
		sel_fp=$(mr_get mr_select_fp)
		mr_del mr_select_target
		mr_del mr_select_ver
		mr_del mr_select_uid
		mr_del mr_select_fp
		mr_verify_rpc_select_identity "$MR_NODES_TSV" "$target_spec" "$sel_ver" "$sel_uid" "$sel_fp" || return 1
		target_spec="$VERIFIED_RPC_ROW_ID"
	else
		mr_del mr_select_target
		mr_del mr_select_ver
		mr_del mr_select_uid
		mr_del mr_select_fp
	fi
	if [ -z "$target_spec" ]; then
		if mr_read_active_state allow_stale_gen; then
			target_spec="$as_fp"
			[ -z "$sel_name_hint" ] && sel_name_hint="$as_name"
		else
			target_spec=$(mr_get mr_active_node)
		fi
	fi
	mkdir -p "$MR_DIR" || return 1
	cand_cfg="$MR_DIR/.xray.sel.$$.json"
	build_xray_config_from_tsv "$MR_NODES_TSV" "$target_spec" "$cand_cfg" "0" "$sel_name_hint" || return 1
	sel_cfg_hash=$(mr_sha256 "$cand_cfg" || true)

	# Ensure DBus node table summary is synced to nodes.tsv before selection completes
	if [ -s "$MR_NODES_TSV" ]; then
		sel_tbl_cnt=$(wc -l <"$MR_NODES_TSV" | tr -d ' \t\r\n')
		mr_build_node_summary_and_ver "$MR_NODES_TSV"
		mr_commit_node_table_dbus "$NODE_SUMMARY_JSON" "$sel_tbl_cnt" "$NODE_LIST_VER" >/dev/null 2>&1 || true
	fi

	prev_cfg="$MR_DIR/.xray.prev.$$.json"
	had_prev_cfg="0"
	prev_as_raw=$(mr_get mr_active_state)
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

	if ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP" "$BUILT_NODE_PROTO"; then
		if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
		mr_restore_active_snapshot "$prev_as_raw" "$prev_id" "$prev_host" "$prev_name" "$prev_fp" "$prev_rot_fp" "$prev_other_fps" "$prev_req"
		rm -f "$prev_cfg"
		echo_date "节点切换写入原子 DBus 状态失败，已完整回滚至原节点配置，未切换当前连接，请重试！"
		return 1
	fi
	echo_date "已生成并通过校验：当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})"

	if [ "$(mr_get mr_enable)" = "1" ]; then
		sel_need_reload="0"
		sel_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
		if [ -z "$sel_cfg_hash" ] || [ -z "$sel_xpid" ] || ! mr_read_live_state "$sel_xpid"; then
			sel_need_reload="1"
		elif [ "$ls_cfg" != "$sel_cfg_hash" ] || [ "$ls_fp" != "$BUILT_NODE_FP" ]; then
			sel_need_reload="1"
		else
			# Same outbound config already loaded in live Xray (e.g. re-selecting current node or alias): align loaded_cfg_hash first
			if [ "$(mr_get mr_loaded_cfg_hash)" != "$sel_cfg_hash" ]; then
				mr_set_checked mr_loaded_cfg_hash "$sel_cfg_hash" || sel_need_reload="1"
			fi
			if [ "$sel_need_reload" = "0" ] && ! mr_check_runtime_health pending_label >/dev/null 2>&1; then
				sel_need_reload="1"
			fi
		fi
		if [ "$sel_need_reload" = "1" ] && ! MR_COMMITTED_TARGET="$sel_cfg_hash" /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "节点切换热重载未通过，正在回滚上一节点配置..."
			if [ "$had_prev_cfg" = "1" ]; then mv -f "$prev_cfg" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
			mr_restore_active_snapshot "$prev_as_raw" "$prev_id" "$prev_host" "$prev_name" "$prev_fp" "$prev_rot_fp" "$prev_other_fps" "$prev_req"
			rm -f "$prev_cfg"
			return 1
		fi
	fi
	mr_refresh_live_label
	rm -f "$prev_cfg"
	return 0
}

restore_sync_snapshot() {
	had_t="$1"; prev_t="$2"; had_c="$3"; prev_c="$4"
	p_list="$5"; p_cnt="$6"; p_id="$7"; p_host="$8"; p_name="$9"; p_fp="${10:-}"; p_rot_fp="${11:-}"; p_ver="${12:-}"; p_other_fps="${13:-}"; p_req="${14:-}"; p_as_raw="${15:-}"
	if [ "$had_t" = "1" ] && [ -f "$prev_t" ]; then mv -f "$prev_t" "$MR_NODES_TSV" >/dev/null 2>&1 || true; else rm -f "$MR_NODES_TSV" >/dev/null 2>&1 || true; fi
	if [ "$had_c" = "1" ] && [ -f "$prev_c" ]; then mv -f "$prev_c" "$MR_XRAY_JSON" >/dev/null 2>&1 || true; else rm -f "$MR_XRAY_JSON" >/dev/null 2>&1 || true; fi
	mr_del_checked mr_node_list_ver || dbus remove mr_node_list_ver >/dev/null 2>&1 || true
	mr_restore_kv mr_node_list "$p_list"
	mr_restore_kv mr_node_count "$p_cnt"
	if [ "$(mr_get mr_node_list)" = "$p_list" ] && [ "$(mr_get mr_node_count)" = "$p_cnt" ]; then
		mr_restore_kv mr_node_list_ver "$p_ver"
	fi
	mr_restore_active_snapshot "$p_as_raw" "$p_id" "$p_host" "$p_name" "$p_fp" "$p_rot_fp" "$p_other_fps" "$p_req"
	rm -f "$prev_t" "$prev_c" >/dev/null 2>&1 || true
}

# Under the transaction lock, restore only the selection list when live process identity is unknown (.live missing).
mr_publish_choices_only() {
	pc_new="$1"
	pc_backup="$MR_DIR/.nodes_choices.$$.bak"
	pc_old_list=$(mr_get mr_node_list)
	pc_old_count=$(mr_get mr_node_count)
	pc_old_ver=$(mr_get mr_node_list_ver)
	pc_had=0
	if [ -f "$MR_NODES_TSV" ]; then
		cp -f "$MR_NODES_TSV" "$pc_backup" || { rm -f "$pc_backup"; return 1; }
		pc_had=1
	fi
	if commit_staged_file "$pc_new" "$MR_NODES_TSV" &&
	   mr_commit_node_table_dbus "$2" "$3" "$4"; then
		rm -f "$pc_backup"
		mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
		echo_date "已更新 $3 个可选节点。现有连接未切换，运行中节点身份待确认，请从新列表选择节点。"
		return 0
	fi
	if [ "$pc_had" = 1 ]; then
		if ! mv -f "$pc_backup" "$MR_NODES_TSV"; then
			mr_del_checked mr_node_list_ver || true
			echo_date "节点表恢复失败，已保留备份，请检查存储后重新同步。"
			return 1
		fi
	else
		rm -f "$MR_NODES_TSV"
	fi
	if [ "$(mr_get mr_node_list)" != "$pc_old_list" ] || [ "$(mr_get mr_node_count)" != "$pc_old_count" ] ||
	   [ "$(mr_get mr_node_list_ver)" != "$pc_old_ver" ]; then
		mr_del_checked mr_node_list_ver || true
		mr_restore_kv mr_node_list "$pc_old_list"
		mr_restore_kv mr_node_count "$pc_old_count"
		if [ "$pc_had" = 1 ] && [ "$(mr_get mr_node_list)" = "$pc_old_list" ] && [ "$(mr_get mr_node_count)" = "$pc_old_count" ]; then
			mr_restore_kv mr_node_list_ver "$pc_old_ver"
		fi
	fi
	echo_date "节点表更新失败，现有连接未更改，请检查存储后重试。"
	return 1
}

refresh_nodes_from_sources() {
	mkdir -p "$MR_DIR" || { echo_date "创建配置目录 ${MR_DIR} 失败。"; return 1; }
	sync_request="${1:-background}"
	sync_live_rc=0
	MR_RECONCILE_CTX="sync"
	mr_live_reconcile || sync_live_rc=$?
	MR_RECONCILE_CTX=""
	choices_only=0
	if [ "$sync_live_rc" = 2 ]; then
		if mr_is_reselect_required; then
			# Already in S8(a) pending-reselect state with live tunnel: allow updating the node table below
			choices_only=0
		else
			[ "$sync_request" = manual ] && [ -n "${lr_xpid:-}" ] && ! mr_read_live_state "$lr_xpid" || return 1
			choices_only=1
		fi
	fi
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
		if [ "$choices_only" = 1 ]; then
			echo_date "没有可供选择的合规节点，未变更节点表和当前连接。"
			return 1
		fi
		if [ "$rejected_tls" -gt 0 ]; then
			mr_enter_reselect_state "" "[]" "0" "v1:empty" "1"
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
	if [ "$choices_only" = 1 ]; then
		choices_rc=1
		if [ "$summary_ver" != "v1:empty" ] && [ -n "$summary_ver" ] &&
		   [ "$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN")" = "$lr_xpid" ] &&
		   mr_runtime_procs_alive && mr_publish_choices_only "$work_tsv" "$summary_json" "$count" "$summary_ver"; then
			choices_rc=0
		fi
		rm -f "$work_tsv" "$cand_cfg"
		return "$choices_rc"
	fi

	orig_as_raw=$(mr_get mr_active_state)
	orig_prev_id=$(mr_get mr_active_node)
	orig_prev_host=$(mr_get mr_active_host)
	orig_prev_name=$(mr_get mr_active_name)
	orig_prev_fp=$(mr_get mr_active_fp)
	orig_prev_rot_fp=$(mr_get mr_active_rot_fp)
	orig_prev_other_fps=$(mr_get mr_prior_other_fps)
	if mr_is_reselect_required; then orig_prev_req="1"; else orig_prev_req=""; fi

	if [ "$orig_prev_req" = "1" ]; then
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
	fi

	# S1 Authoritative Active Identity Resolution:
	# 1) If Xray is alive, .live (<ls_pid, ls_ticks, ls_cfg, ls_fp, ls_label>) is the SOLE authoritative identity.
	# 2) If Xray is stopped/dead, atomic mr_active_state (cross-checked against xray.json and legacy display keys) is used.
	live_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	auth_fp=""
	auth_name=""
	auth_name_sha=""
	auth_proto=""
	auth_rot_fp=""
	auth_other_fps="NONE"
	live_loaded_sha=""

	if [ -n "$live_xpid" ]; then
		if ! mr_read_live_state "$live_xpid"; then
			rm -f "$work_tsv" "$cand_cfg"
			echo_date "同步期间运行记录缺失，已拒绝变更活动连接，请手动选择节点。"
			return 1
		fi
		if [ -n "${lr_xpid:-}" ] && [ "$live_xpid" != "$lr_xpid" ]; then
			rm -f "$work_tsv" "$cand_cfg"
			echo_date "同步期间运行进程发生变化，请重新同步。"
			return 1
		fi
		live_loaded_sha="$ls_cfg"
		auth_fp="$ls_fp"
		auth_name_sha="$ls_label"
		if mr_parse_active_state_raw "$orig_as_raw" && [ "$as_fp" = "$ls_fp" ] && [ "$(mr_str_sha256 "$as_name")" = "$ls_label" ]; then
			auth_name="$as_name"
			auth_proto="$as_proto"
			auth_rot_fp="$as_rot_fp"
			auth_other_fps="${as_other_fps:-NONE}"
		elif [ -s "$MR_NODES_TSV" ]; then
			cur_rid=$(mr_find_tsv_row_by_fp "$MR_NODES_TSV" "$ls_fp" "$ls_label" || true)
			if [ -n "$cur_rid" ]; then
				cur_rline=$(awk -F '\t' -v id="$cur_rid" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
				auth_proto=$(printf '%s\n' "$cur_rline" | awk -F '\t' '{print $2}')
				auth_name=$(printf '%s\n' "$cur_rline" | awk -F '\t' '{print $3}')
				cur_rob=$(printf '%s\n' "$cur_rline" | awk -F '\t' '{print $6}')
				auth_rot_fp=$(mr_rotation_skeleton_fp "$auth_proto" "$auth_name" "$cur_rob" || true)
				auth_other_fps=$(mr_calc_other_fps "$MR_NODES_TSV" "$ls_fp" "$auth_name")
			fi
		fi
	else
		rm -f "$MR_LIVE_STATE" >/dev/null 2>&1 || true
		mr_del mr_loaded_cfg_hash
		disk_cfg_fp=""
		if [ -s "$MR_XRAY_JSON" ] && mr_verify_xray_schema "$MR_XRAY_JSON"; then
			d_norm=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON" || true)
			[ -n "$d_norm" ] && disk_cfg_fp=$(mr_str_sha256 "$d_norm" || true)
		fi
		if [ -n "$orig_as_raw" ]; then
			if ! mr_read_active_state; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到 DBus 原子活动状态损坏或代际回退，已拒绝自动改选节点，请手动重新选择合规节点！"
				return 1
			fi
			if { [ -n "$orig_prev_id" ] && [ "$orig_prev_id" != "$as_row" ]; } ||
			   { [ -n "$orig_prev_fp" ] && [ "$orig_prev_fp" != "$as_fp" ]; } ||
			   { [ -n "$orig_prev_name" ] && [ "$orig_prev_name" != "$as_name" ]; } ||
			   { [ -n "$orig_prev_host" ] && [ "$orig_prev_host" != "$as_host" ]; }; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到 DBus 活动节点展示键与原子状态冲突，已拒绝自动改选节点，请手动选择目标节点！"
				return 1
			fi
			if [ -n "$disk_cfg_fp" ] && [ "$disk_cfg_fp" != "$as_fp" ]; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到磁盘 xray.json 与 DBus 原子活动节点记录冲突且当前无运行进程，已拒绝自动改选节点，请手动重新选择合规节点！"
				return 1
			fi
			auth_fp="$as_fp"
			auth_name="$as_name"
			auth_proto="$as_proto"
			auth_rot_fp="$as_rot_fp"
			auth_other_fps="${as_other_fps:-NONE}"
		else
			if [ "$(mr_read_gen_hw)" -gt 0 ] 2>/dev/null; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到 DBus 原子活动状态缺失或代际回退且无运行进程，拒绝自动推测节点，请手动重新选择合规节点！"
				return 1
			fi
			# Pre-v1.0.14 legacy DBus or fresh blank state (gen_hw == 0)
			leg_row_fp=""
			leg_row_pr=""
			leg_row_nm="$orig_prev_name"
			leg_row_ob=""
			if [ -n "$orig_prev_id" ] && [ -s "$MR_NODES_TSV" ]; then
				leg_line=$(awk -F '\t' -v id="$orig_prev_id" '$1 == id {print; exit}' "$MR_NODES_TSV" 2>/dev/null || true)
				if [ -n "$leg_line" ]; then
					leg_row_pr=$(printf '%s\n' "$leg_line" | awk -F '\t' '{print $2}')
					[ -z "$leg_row_nm" ] && leg_row_nm=$(printf '%s\n' "$leg_line" | awk -F '\t' '{print $3}')
					leg_row_ob=$(printf '%s\n' "$leg_line" | awk -F '\t' '{print $6}')
					[ -n "$leg_row_ob" ] && leg_row_fp=$(mr_str_sha256 "$(mr_norm_outbound_identity "$leg_row_ob")" || true)
				fi
			fi
			cand_fp="${orig_prev_fp:-$leg_row_fp}"
			if [ -n "$orig_prev_fp" ] && [ -n "$leg_row_fp" ] && [ "$orig_prev_fp" != "$leg_row_fp" ]; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到旧版 DBus 行号与指纹不一致且无运行进程，已拒绝自动改选节点，请手动选择节点！"
				return 1
			fi
			if [ -n "$disk_cfg_fp" ] && [ -n "$cand_fp" ] && [ "$disk_cfg_fp" != "$cand_fp" ]; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到磁盘 xray.json 与 DBus 活动节点记录冲突且无运行进程，已拒绝自动改选节点，请手动选择合规节点！"
				return 1
			fi
			if [ -n "$disk_cfg_fp" ] && [ -z "$cand_fp" ]; then
				rm -f "$work_tsv" "$cand_cfg"
				echo_date "检测到磁盘存在 xray.json 但缺少 DBus 活动节点记录，已拒绝自动改选节点，请手动选择合规节点！"
				return 1
			fi
			auth_fp="$cand_fp"
			auth_name="$leg_row_nm"
			auth_proto="$leg_row_pr"
			auth_rot_fp="$orig_prev_rot_fp"
			[ -z "$auth_rot_fp" ] && [ -n "$leg_row_ob" ] && [ -n "$auth_name" ] && auth_rot_fp=$(mr_rotation_skeleton_fp "$auth_proto" "$auth_name" "$leg_row_ob" || true)
			auth_other_fps="${orig_prev_other_fps:-}"
			[ -z "$auth_other_fps" ] && [ -n "$auth_fp" ] && [ -s "$MR_NODES_TSV" ] && auth_other_fps=$(mr_calc_other_fps "$MR_NODES_TSV" "$auth_fp" "$auth_name")
			[ -z "$auth_other_fps" ] && auth_other_fps="NONE"
		fi
	fi

	resolved_target_id=""
	if [ -z "$auth_fp" ] && [ ! -s "$MR_NODES_TSV" ] && [ ! -s "$MR_XRAY_JSON" ]; then
		resolved_target_id="1"
	elif [ -z "$auth_fp" ]; then
		mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
		rm -f "$work_tsv" "$cand_cfg"
		echo_date "检测到现有节点表缺少已确认的活动节点指纹身份，拒绝默认切换至首行节点，请手动重新选择合规节点！"
		return 1
	else
		id_match=$(resolve_active_identity_in_tsv "$work_tsv" "$auth_fp" "$auth_name" "$auth_name_sha" "$auth_proto" "$auth_rot_fp" "$auth_other_fps")
		case "$id_match" in
			ok:*)
				resolved_target_id=${id_match#ok:}
				;;
			ambiguous)
				mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
				rm -f "$work_tsv" "$cand_cfg"
				if [ "$ERS_KEPT_LIVE" = "1" ]; then
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中存在多条相同连接参数的重复歧义，已保持现有运行连接不断流并标记待重选，请从新列表中手动选择节点！"
				elif [ "$STOP_DNS_RESTORE_FAILED" = "1" ]; then
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中存在多条相同连接参数的重复歧义，已停用代理并拒绝自动切换；严重告警：本地主 DNS 服务恢复失败，请检查 dnsmasq 服务状态后再手动重新选择节点！"
				else
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中存在多条相同连接参数的重复歧义，拒绝自动切换节点，请手动重新选择节点！"
				fi
				return 1
				;;
			*)
				mr_enter_reselect_state "$work_tsv" "$summary_json" "$count" "$summary_ver"
				rm -f "$work_tsv" "$cand_cfg"
				if [ "$ERS_KEPT_LIVE" = "1" ]; then
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中已移除或因不安全 TLS 参数被拒收，已保持当前运行连接不断流并进入待重选状态，请从新列表手动选择节点！"
				elif [ "$STOP_DNS_RESTORE_FAILED" = "1" ]; then
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中已删除或因不安全 TLS 参数被拒绝，已停用代理并拒绝悄悄切换节点；严重告警：本地主 DNS 服务恢复失败，请检查 dnsmasq 服务状态后再手动重新选择节点！"
				else
					echo_date "原选定节点 [${auth_name:-${auth_fp}}] 在新订阅中已删除或因不安全 TLS 参数被拒绝，拒绝悄悄切换至首行节点，请手动重新选择节点！"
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
			"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req" "$orig_as_raw"
		return 1
	fi

	if ! mr_commit_node_table_dbus "$summary_json" "$count" "$summary_ver" || \
	   ! mr_commit_active_node_dbus "$MR_NODES_TSV" "$BUILT_NODE_ID" "$BUILT_NODE_HOST" "$BUILT_NODE_NAME" "$BUILT_NODE_FP" "$BUILT_NODE_ROT_FP" "$BUILT_NODE_PROTO"; then
		echo_date "写入节点列表或当前节点原子 DBus 状态失败，已完整回滚至原有节点表与配置！"
		restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
			"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req" "$orig_as_raw"
		return 1
	fi
	echo_date "成功解析并通过配置预检：共 ${count} 个节点，当前节点 #${BUILT_NODE_ID} [${BUILT_NODE_NAME}] (${BUILT_NODE_HOST})。"

	# I1 Process Conservation: NEVER reload Xray for metadata/DBus repair when live Xray already runs new_cfg_hash and daemons/ports are healthy!
	need_reload="0"
	if [ "$(mr_get mr_enable)" = "1" ]; then
		if [ -z "$live_xpid" ] || ! mr_runtime_procs_alive; then
			need_reload="1"
		elif [ "$live_loaded_sha" != "$new_cfg_hash" ]; then
			need_reload="1"
		else
			# Live Xray already runs the exact target config: sync mr_loaded_cfg_hash cache without restarting Xray
			if [ "$(mr_get mr_loaded_cfg_hash)" != "$new_cfg_hash" ]; then
				mr_set_checked mr_loaded_cfg_hash "$new_cfg_hash" || need_reload="1"
			fi
			if [ "$need_reload" = "0" ] && { mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; }; then
				mr_detect_dns_frontend
				if [ "$MR_FRONT_OWNER" != "custom" ] && [ "$MR_FRONT_PORT" != "0" ]; then
					if [ "$MR_FRONT_OWNER" != "plugin" ] || [ "$(mr_probe_dns_frontend "proxy" | tr -d '\r\n ')" = "0" ]; then
						# Repair frontend dnsmasq without killing Xray!
						/bin/sh /koolshare/scripts/mr_config.sh repair_dns >/dev/null 2>&1 || need_reload="1"
					fi
				fi
			fi
		fi
	fi

	if [ "$need_reload" = "1" ]; then
		echo_date "检测到生效节点连接参数更新或守护进程待恢复，正在热重载透明代理..."
		if ! MR_COMMITTED_TARGET="$new_cfg_hash" /bin/sh /koolshare/scripts/mr_config.sh reload; then
			echo_date "热重载未通过，已回滚候选节点表与配置，保留旧状态供下次重试！"
			restore_sync_snapshot "$had_prev_tsv" "$prev_tsv" "$had_prev_cfg" "$prev_cfg" \
				"$prev_list" "$prev_count" "$orig_prev_id" "$orig_prev_host" "$orig_prev_name" "$orig_prev_fp" "$orig_prev_rot_fp" "$prev_ver" "$orig_prev_other_fps" "$orig_prev_req" "$orig_as_raw"
			return 1
		fi
	fi
	mr_refresh_live_label
	mr_set mr_applied_hash "$new_hash"

	rm -f "$prev_tsv" "$prev_cfg"
	mr_set mr_last_sync "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')"
	return 0
}

case "$1" in
	sync)
		mr_with_tx_lock refresh_nodes_from_sources manual
		;;
	cron)
		if [ "$(mr_get mr_auto_sync)" = "1" ]; then
			mkdir -p "$(dirname "$MR_LOG")" >/dev/null 2>&1 || true
			mr_with_tx_lock refresh_nodes_from_sources >>"$MR_LOG" 2>&1
		fi
		;;
	select)
		mr_with_tx_lock select_node_atomic "$2" "cli" "${3:-}"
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
				sync) mr_rpc_run "$1" mr_with_tx_lock refresh_nodes_from_sources manual ;;
				select) mr_rpc_run "$1" mr_with_tx_lock select_node_atomic "$3" "rpc" ;;
			esac
		fi
		;;
esac
