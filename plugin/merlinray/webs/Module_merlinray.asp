<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge" />
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta http-equiv="Pragma" content="no-cache" />
<meta http-equiv="Expires" content="-1" />
<link rel="shortcut icon" href="images/favicon.png" />
<link rel="icon" href="images/favicon.png" />
<title>软件中心 - MerlinV2Ray</title>
<link rel="stylesheet" type="text/css" href="index_style.css" />
<link rel="stylesheet" type="text/css" href="form_style.css" />
<link rel="stylesheet" type="text/css" href="/res/softcenter.css" />
<link rel="stylesheet" type="text/css" href="/res/merlinray.css" />
<script type="text/javascript" src="/js/jquery.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/help.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/popup.js"></script>
<script type="text/javascript" src="/res/softcenter.js"></script>
<script type="text/javascript">
var db_mr = {};
var logTimer = null;
var mr_rendered_ver = "";
var mr_rendered_uids = {};
var mr_rendered_fps = {};
var mr_has_reliable_ver = false;
var mr_form_pending = false;
var mr_form_ready = false;
var mr_node_sync_inflight = false;
var mr_status_seq = 0;
var mr_nodes_seq = 0;
var mr_last_st = null;
var mr_enable_dirty = false;

function parse_nodes_and_ver() {
	var nodes = [];
	try {
		if (db_mr["mr_node_list"]) nodes = JSON.parse(db_mr["mr_node_list"]);
	} catch (e) {
		nodes = [];
	}
	if (!Array.isArray(nodes)) nodes = [];
	var verStr = String(db_mr["mr_node_list_ver"] || "");
	var cntRaw = db_mr["mr_node_count"];
	var reliable = String(cntRaw) === String(nodes.length);
	if (nodes.length > 0) {
		if (!/^v1:[0-9a-f]{16}$/.test(verStr)) {
			reliable = false;
		}
		if (reliable) {
			for (var vi = 0; vi < nodes.length; vi++) {
				if (!nodes[vi] || String(nodes[vi].id) !== String(vi + 1) || !/^u1:[0-9a-f]{16}$/.test(String(nodes[vi].uid || ""))) {
					reliable = false;
					break;
				}
				if (nodes[vi].fp !== undefined && !/^[0-9a-f]{64}$/.test(String(nodes[vi].fp || ""))) {
					reliable = false;
					break;
				}
			}
		}
	}
	return { nodes: nodes, ver: (reliable && nodes.length > 0) ? verStr : "", reliable: reliable };
}

function runtime_node_unconfirmed(st) {
	return !!(st && st.enabled === "1" && st.xray_pid && st.cfg_synced === false);
}

function runtime_keepalive_reselect(st) {
	return !!(st && st.enabled === "1" && st.reselect_required === "1" && st.xray_pid && st.cdns_pid && st.runtime_ready !== false && st.DNS_FRONT_OK !== "0");
}

function update_notice_banner(st) {
	if (st && typeof st === "object") {
		if (st.DNS_FRONT_OK === "1" || st.dns_restore_failed === "0") {
			db_mr["mr_dns_restore_failed"] = "0";
		} else if (!st.running && (st.DNS_FRONT_OK === "0" || st.dns_restore_failed === "1")) {
			db_mr["mr_dns_restore_failed"] = "1";
		}
		if (st.reselect_required === "1" || st.reselect_required === "0") {
			db_mr["mr_reselect_required"] = st.reselect_required;
		}
	}
	var parsed = parse_nodes_and_ver();
	var nodes = parsed.nodes;
	var hasReliableVer = parsed.reliable && (mr_node_sync_inflight ? true : mr_has_reliable_ver);
	var needReselect = db_mr["mr_reselect_required"] === "1";
	var dnsRestoreFailed = db_mr["mr_dns_restore_failed"] === "1";
	var refSt = (st && typeof st === "object") ? st : mr_last_st;
	var isEnabled = (refSt && typeof refSt.running === "boolean")
		? (refSt.running || (db_mr["mr_enable"] === "1" && refSt.degraded))
		: (db_mr["mr_enable"] === "1");

	if (needReselect) {
		var msg = "";
		if (runtime_keepalive_reselect(refSt)) {
			msg = nodes.length
				? (hasReliableVer
					? "<strong>待重新选择节点：</strong>原选定节点在订阅更新后已移除或存在同名歧义，现有代理连接已保持不断流。请从下方列表点击“选择”切换至新节点，或关闭开关停用代理。"
					: "<strong>待同步并重新选择节点：</strong>原选定节点已变更，现有代理连接保持运行中。请先点击下方“立即同步订阅并校验节点”刷新完整列表后再选择新节点。")
				: "<strong>待导入有效节点：</strong>当前节点表为空，现有运行连接尚未切换。请检查订阅地址并重新同步，或手动导入合规节点。";
		} else if (dnsRestoreFailed) {
			msg = nodes.length
				? (hasReliableVer
					? "<strong>严重告警：本地主 DNS 恢复失败，当前无法解析域名！</strong>原选定节点在订阅更新后已移除、存在同名歧义或因要求关闭 TLS 证书校验被拒收，透明代理已停用，但本地 dnsmasq 直连 DNS 未能恢复。请先检查路由器 DNS 服务状态，再从下方列表点击“选择”指定合规节点。"
					: "<strong>严重告警：本地主 DNS 恢复失败，当前无法解析域名！</strong>透明代理已停用，本地 dnsmasq 直连 DNS 未能恢复，且当前节点表缺少完整性版本标识。请先修复路由器 DNS 服务，再点击“立即同步订阅并校验节点”更新列表后重新选择节点。")
				: "<strong>严重告警：本地主 DNS 恢复失败，当前无法解析域名！</strong>当前订阅中的节点均因要求关闭 TLS 证书校验被安全策略拒收，透明代理已停用，但本地 dnsmasq 直连 DNS 未能恢复。请先修复路由器 DNS 服务，再更换合规订阅链接或手动导入有效节点。";
		} else {
			msg = nodes.length
				? (hasReliableVer
					? "<strong>待重新选择节点：</strong>原选定节点在订阅更新后已移除、存在同名歧义或因要求关闭 TLS 证书校验被拒收，透明代理已安全停用。请从下方列表点击“选择”指定一个合规节点后再开启代理。"
					: "<strong>待同步并重新选择节点：</strong>当前节点表缺少可靠的完整性版本标识，暂不允许直接选择旧列表行。请先点击下方“立即同步订阅并校验节点”刷新完整节点表后，再选择合规节点。")
				: "<strong>订阅节点已全部拒收或失效：</strong>当前订阅中的节点均因要求关闭 TLS 证书校验被安全策略拒收，透明代理已安全停用。请更换合规订阅链接或手动导入有效节点。";
		}
		$("#mr_reselect_notice").html(msg).show();
	} else if (dnsRestoreFailed && !isEnabled) {
		$("#mr_reselect_notice").html("<strong>严重告警：本地主 DNS 恢复失败，当前无法解析域名！</strong>透明代理已停用，但本地 dnsmasq 直连 DNS 未能恢复，请立即检查路由器 DNS 服务状态。").show();
	} else if (!nodes.length && runtime_node_unconfirmed(refSt)) {
		$("#mr_reselect_notice").text("运行中节点身份待确认，节点列表为空。请先同步订阅并校验节点，再手动选择。").show();
	} else if (nodes.length && mr_has_reliable_ver && runtime_node_unconfirmed(refSt)) {
		$("#mr_reselect_notice").text("运行中节点与保存的配置尚未核对一致。请重新检测或手动选择节点。").show();
	} else if (nodes.length > 0 && !hasReliableVer) {
		$("#mr_reselect_notice").html("<strong>节点列表需重新同步：</strong>当前节点缓存缺少完整连接参数版本标识，为防止误连被替换的节点已暂停行切换。请先点击“立即同步订阅并校验节点”生成校验摘要后再选择节点。").show();
	} else {
		$("#mr_reselect_notice").hide().html("");
	}

	var hasSource = !!$.trim(resolve_effective_sources(db_mr));
	if (nodes.length || needReselect || hasSource || runtime_node_unconfirmed(refSt)) {
		$("#mr_empty_guide").hide();
	} else {
		$("#mr_empty_guide").show();
	}
}

function esc(s) {
	return String(s == null ? "" : s)
		.replace(/&/g, "&amp;")
		.replace(/</g, "&lt;")
		.replace(/>/g, "&gt;")
		.replace(/"/g, "&quot;")
		.replace(/'/g, "&#39;");
}

function b64enc(str) {
	try {
		var fn = (typeof window !== "undefined" && window.btoa) ? window.btoa : btoa;
		return fn(unescape(encodeURIComponent(str)));
	} catch (e) {
		return "";
	}
}

function b64dec(str) {
	try {
		var fn = (typeof window !== "undefined" && window.atob) ? window.atob : atob;
		return decodeURIComponent(escape(fn(str)));
	} catch (e) {
		return str || "";
	}
}

function init() {
	show_menu(menu_hook);
	load_dbus();
}

function menu_hook() {
	tabtitle[tabtitle.length - 1] = new Array("", "MerlinV2Ray");
	tablink[tablink.length - 1] = new Array("", "Module_merlinray.asp");
}

function invalidate_nodes(message) {
	++mr_nodes_seq;
	mr_last_st = null;
	mr_node_sync_inflight = false;
	render_node_section(null);
	$("#mr_run_state").text(message);
	$("#mr_net_state").text("");
}

function load_dbus() {
	var mySeq = ++mr_nodes_seq;
	++mr_status_seq;
	mr_last_st = null;
	mr_form_pending = true;
	mr_form_ready = false;
	mr_node_sync_inflight = true;
	render_node_section(null);
	function failed() {
		if (mySeq !== mr_nodes_seq) return;
		mr_form_pending = false;
		invalidate_nodes("读取配置失败，点击检测连通性重试。");
	}
	$.ajax({
		type: "GET",
		url: "/_api/mr_",
		dataType: "json",
		timeout: 12000,
		async: true,
		cache: false,
		success: function(data) {
			if (mySeq !== mr_nodes_seq) return;
			var form = data && data.result && data.result[0];
			if (!form || typeof form !== "object" || Array.isArray(form)) return failed();
			mr_form_pending = false;
			mr_form_ready = true;
			db_mr = form;
			render_form();
			refresh_status(false);
		},
		error: failed
	});
}

function decode_sources_val(raw) {
	var s = String(raw == null ? "" : raw).replace(/\r/g, "");
	if (!s) return "";
	if (s.indexOf("b64:") === 0) return b64dec(s.slice(4));
	if (/^(?:http|https|file|vless|vmess|ss):\/\//i.test(s) || s.charAt(0) === "{" || /[\n\t :]/.test(s)) return s;
	if (/^[A-Za-z0-9+/=]+$/.test(s) && s.length % 4 === 0) {
		try {
			var fnAtob = (typeof window !== "undefined" && window.atob) ? window.atob : atob;
			var d = decodeURIComponent(escape(fnAtob(s)));
			if (d) return d;
		} catch (e) {}
	}
	return s;
}

function encode_sources_val(text) {
	var clean = $.trim(String(text == null ? "" : text).replace(/\r\n/g, "\n").replace(/\r/g, "\n"));
	return clean ? ("b64:" + b64enc(clean)) : "";
}

function resolve_effective_sources(obj) {
	var src = obj && typeof obj === "object" ? obj : {};
	var primary = $.trim(decode_sources_val(src["mr_sources"] || ""));
	if (primary) return primary;
	var legSub = $.trim(String(src["mr_sub_url"] || ""));
	var legMan = $.trim(src["mr_manual_uris"] ? decode_sources_val(src["mr_manual_uris"]) : "");
	if (legSub && legMan) return legSub + "\n" + legMan;
	return legSub || legMan || "";
}

function classify_sources_text(rawText) {
	var text = String(rawText == null ? "" : rawText).replace(/\r\n/g, "\n").replace(/\r/g, "\n");
	var lines = text.split("\n");
	var items = [];
	var unknownLines = [];
	var inJson = false;
	var jStart = 0;
	var jDepth = 0;
	var jStr = false;
	var jEsc = false;
	var jBuf = [];

	for (var idx = 0; idx < lines.length; idx++) {
		var ln = idx + 1;
		var raw = lines[idx];
		var scan = raw;
		if (!inJson) {
			var t = $.trim(raw);
			if (!t) continue;
			if (/^(?:http|https):\/\/\S+$/i.test(t)) {
				items.push({ kind: "sub", lineLabel: "第 " + ln + " 行", badge: "订阅地址", cls: "mr-src-sub", summary: t });
				continue;
			}
			var uriMatch = /^(vless|vmess|ss):\/\/\S+$/i.exec(t);
			if (uriMatch) {
				items.push({ kind: "uri", lineLabel: "第 " + ln + " 行", badge: "节点链接 (" + uriMatch[1].toUpperCase() + ")", cls: "mr-src-uri", summary: t.length > 68 ? (t.slice(0, 68) + "...") : t });
				continue;
			}
			if (t.charAt(0) !== "{") {
				unknownLines.push(ln);
				items.push({ kind: "unknown", line: ln, lineLabel: "第 " + ln + " 行", badge: "无法识别", cls: "mr-src-bad", summary: t.length > 68 ? (t.slice(0, 68) + "...") : t });
				continue;
			}
			inJson = true;
			jStart = ln;
			jDepth = 0;
			jStr = false;
			jEsc = false;
			jBuf = [];
			scan = t;
		}
		var closedAt = -1;
		for (var ci = 0; ci < scan.length; ci++) {
			var ch = scan.charAt(ci);
			if (jStr) {
				if (jEsc) jEsc = false;
				else if (ch === "\\") jEsc = true;
				else if (ch === '"') jStr = false;
			} else {
				if (ch === '"') jStr = true;
				else if (ch === "{") jDepth++;
				else if (ch === "}") {
					jDepth--;
					if (jDepth === 0) {
						closedAt = ci;
						break;
					}
				}
			}
		}
		var rangeLabel = (ln === jStart) ? ("第 " + jStart + " 行") : ("第 " + jStart + "~" + ln + " 行");
		if (closedAt >= 0) {
			jBuf.push(scan.slice(0, closedAt + 1));
			var trailing = $.trim(scan.slice(closedAt + 1));
			var blockStr = jBuf.join("\n");
			inJson = false;
			var detail = "JSON 出站配置";
			if (trailing) {
				detail = "JSON（右花括号后有多余字符，同步时将报错跳过）";
			} else {
				try {
					var parsedObj = JSON.parse(blockStr);
					if (parsedObj && Array.isArray(parsedObj.outbounds)) {
						detail = "JSON (outbounds 数组，共 " + parsedObj.outbounds.length + " 项)";
					} else if (parsedObj && typeof parsedObj.protocol === "string") {
						detail = "JSON 单个出站 (" + parsedObj.protocol + ")";
					} else {
						detail = "JSON（缺少 protocol 或 outbounds，同步时将在日志说明）";
					}
				} catch (e) {
					detail = "JSON（语法待修正，同步时将在日志说明原因）";
				}
			}
			var oneLine = blockStr.replace(/\s+/g, " ");
			items.push({ kind: "json", lineLabel: rangeLabel, badge: detail, cls: "mr-src-json", summary: oneLine.length > 68 ? (oneLine.slice(0, 68) + "...") : oneLine });
		} else {
			jBuf.push(scan);
		}
	}
	if (inJson) {
		var openRange = (lines.length <= jStart) ? ("第 " + jStart + " 行") : ("第 " + jStart + "~" + lines.length + " 行");
		var openPreview = jBuf.join(" ").replace(/\s+/g, " ");
		items.push({ kind: "json", lineLabel: openRange, badge: "JSON（花括号未闭合，同步时将在日志说明原因）", cls: "mr-src-json", summary: openPreview.length > 68 ? (openPreview.slice(0, 68) + "...") : openPreview });
	}
	return { items: items, unknownLines: unknownLines };
}

function classify_sources_preview() {
	var val = $("#mr_sources").val() || "";
	var res = classify_sources_text(val);
	if (!res.items.length) {
		$("#mr_sources_preview").hide().html("");
		$("#mr_sources_warn").hide().html("");
		return res;
	}
	var html = "";
	for (var i = 0; i < res.items.length; i++) {
		var it = res.items[i];
		html += '<div class="mr-src-item"><span class="mr-src-tag ' + it.cls + '">' + esc(it.lineLabel + " · " + it.badge) + '</span><span>' + esc(it.summary) + '</span></div>';
	}
	$("#mr_sources_preview").html(html).show();
	if (res.unknownLines.length > 0) {
		$("#mr_sources_warn").html(
			"<strong>检测到不认识的输入行（第 " + esc(res.unknownLines.join("、")) + " 行）：</strong>该行前缀不在支持范围内，系统不会静默丢弃。请改成以下三种格式之一粘贴：" +
			"① 以 <code>http</code> 或 <code>https</code> 开头的订阅地址（每行一条）；" +
			"② 以 <code>vless</code>、<code>vmess</code> 或 <code>ss</code> 开头的节点链接（每行一条）；" +
			"③ 以左花括号 <code>{</code> 开头的完整 Xray 出站 JSON（支持单个出站对象或 <code>{\"outbounds\":[...]}</code>，协议限 vmess / vless / shadowsocks / trojan）。"
		).show();
	} else {
		$("#mr_sources_warn").hide().html("");
	}
	return res;
}

function render_form_inputs() {
	$("#mr_enable").prop("checked", db_mr["mr_enable"] === "1");
	$("#mr_mode").val(db_mr["mr_mode"] || "gfw");
	$("#mr_auto_sync").prop("checked", db_mr["mr_auto_sync"] !== "0");
	$("#mr_sources").val(resolve_effective_sources(db_mr));
	classify_sources_preview();
}

function render_node_section(st) {
	$("#mr_ver_badge").text("v" + (db_mr["mr_version"] || "1.0.15") + " (" + (db_mr["mr_arch"] || "router") + ")");
	$("#mr_last_sync").text(db_mr["mr_last_sync"] || "尚未同步");

	var parsed = parse_nodes_and_ver();
	var nodes = parsed.nodes;
	var refSt = (st && typeof st === "object") ? st : mr_last_st;
	var tableOk = !!refSt && nodes.length > 0 && refSt.table_ver === parsed.ver &&
		refSt.node_list_ver === parsed.ver && String(refSt.node_count) === String(nodes.length) &&
		refSt.active_node === String(db_mr["mr_active_node"] || "") &&
		refSt.active_name === String(db_mr["mr_active_name"] || "") &&
		refSt.reselect_required === (db_mr["mr_reselect_required"] === "1" ? "1" : "0");
	mr_has_reliable_ver = mr_node_sync_inflight ? false : (parsed.reliable && tableOk);
	mr_rendered_ver = mr_has_reliable_ver ? parsed.ver : "";
	mr_rendered_uids = {};
	mr_rendered_fps = {};
	if (nodes.length && mr_has_reliable_ver) {
		for (var ui = 0; ui < nodes.length; ui++) {
			var rKey = String(nodes[ui].id);
			mr_rendered_uids[rKey] = String(nodes[ui].uid);
			if (nodes[ui].fp) mr_rendered_fps[rKey] = String(nodes[ui].fp);
		}
	}

	update_notice_banner(st || null);

	var needReselect = db_mr["mr_reselect_required"] === "1";
	var isEnabled = !!(refSt && refSt.running && refSt.cfg_synced !== false);
	var offline = db_mr["mr_enable"] === "1" && !isEnabled;
	var rawActive = db_mr["mr_active_node"] ? String(db_mr["mr_active_node"]) : "";
	var activeId = (offline || needReselect || !mr_has_reliable_ver || runtime_node_unconfirmed(refSt)) ? "" : rawActive;
	if (refSt && typeof refSt.active_node === "string" && refSt.active_node !== activeId) {
		activeId = "";
	}
	if (activeId !== "" && refSt && typeof refSt.active_fp === "string" && refSt.active_fp &&
		mr_rendered_fps[activeId] && mr_rendered_fps[activeId] !== refSt.active_fp) {
		activeId = "";
	}

	if (!nodes.length) {
		$("#mr_node_table_wrap").hide();
		$("#mr_node_tbody").html("");
	} else {
		$("#mr_node_table_wrap").show();
		var html = "";
		for (var i = 0; i < nodes.length; i++) {
			var n = nodes[i] || {};
			var sel = (!mr_node_sync_inflight && activeId !== "" && String(n.id) === activeId);
			var actionHtml = "";
			if (mr_node_sync_inflight) {
				actionHtml = '<button type="button" class="mr-btn-sm" disabled="disabled" title="正在同步最新节点列表">刷新中</button>';
			} else if (sel) {
				actionHtml = isEnabled
					? '<span class="mr-tag-on">当前使用</span>'
					: '<span class="mr-tag-sel">已选定（未启用）</span>';
			} else if (!mr_has_reliable_ver) {
				actionHtml = '<button type="button" class="mr-btn-sm" disabled="disabled" title="请先点击立即同步订阅并校验节点">需先同步</button>';
			} else {
				var btnLabel = (needReselect || !activeId) ? "选择" : "切换";
				actionHtml = '<button type="button" class="mr-btn-sm" onclick="use_node(' + Number(n.id) + ')">' + btnLabel + '</button>';
			}
			html += '<tr class="' + (sel ? 'mr-row-active' : '') + '">';
			html += '<td>#' + esc(n.id) + '</td>';
			html += '<td><span class="mr-proto">' + esc(String(n.proto || "").toUpperCase()) + '</span></td>';
			html += '<td>' + esc(n.name) + '</td>';
			html += '<td>' + esc(n.host) + ':' + esc(n.port) + '</td>';
			html += '<td>' + actionHtml + '</td>';
			html += '</tr>';
		}
		$("#mr_node_tbody").html(html);
	}
}

function render_form() {
	mr_node_sync_inflight = true;
	mr_enable_dirty = false;
	render_form_inputs();
	render_node_section(null);
}

function reload_readonly_nodes(st) {
	var mySeq = ++mr_nodes_seq;
	mr_node_sync_inflight = true;
	render_node_section(st);
	$.ajax({
		type: "GET",
		url: "/_api/mr_",
		dataType: "json",
		async: true,
		cache: false,
		timeout: 12000,
		success: function(data) {
			if (mySeq !== mr_nodes_seq) return;
			var fresh = (data && data.result && data.result[0]) ? data.result[0] : null;
			mr_node_sync_inflight = false;
			if (fresh && typeof fresh === "object" && !Array.isArray(fresh)) {
				var roKeys = [
					"mr_node_list", "mr_node_list_ver", "mr_node_count",
					"mr_active_state", "mr_active_node", "mr_active_name", "mr_active_host", "mr_active_fp",
					"mr_reselect_required", "mr_last_sync", "mr_version",
					"mr_arch", "mr_enable"
				];
				for (var ki = 0; ki < roKeys.length; ki++) {
					var rk = roKeys[ki];
					if (Object.prototype.hasOwnProperty.call(fresh, rk)) {
						db_mr[rk] = fresh[rk];
					} else {
						delete db_mr[rk];
					}
				}
				if (!(st && (st.DNS_FRONT_OK === "1" || st.dns_restore_failed === "0"))) {
					if (Object.prototype.hasOwnProperty.call(fresh, "mr_dns_restore_failed")) {
						db_mr["mr_dns_restore_failed"] = fresh["mr_dns_restore_failed"];
					}
				}
			} else {
				db_mr["mr_node_list_ver"] = "";
			}
			render_node_section(mr_last_st || st);
		},
		error: function() {
			if (mySeq !== mr_nodes_seq) return;
			mr_node_sync_inflight = false;
			db_mr["mr_node_list_ver"] = "";
			render_node_section(mr_last_st || st);
		}
	});
}

function refresh_status(checkNet) {
	if (mr_form_pending) return;
	if (!mr_form_ready) return load_dbus();
	var sSeq = ++mr_status_seq;
	++mr_nodes_seq;
	mr_node_sync_inflight = true;
	render_node_section(mr_last_st);
	function failed() {
		if (sSeq === mr_status_seq) invalidate_nodes("状态未确认，已暂停选点。点击检测连通性重试。");
	}
	var id = parseInt(Math.random() * 100000000, 10);
	var postData = {"id": id, "method": "mr_status.sh", "params": [checkNet ? "net" : "fast"], "fields": {}};
	$.ajax({
		type: "POST",
		url: "/_api/",
		data: JSON.stringify(postData),
		dataType: "json",
		timeout: 20000,
		error: failed,
		success: function(res) {
			if (sSeq !== mr_status_seq) return;
			try {
				var st = typeof res.result === "string" ? JSON.parse(res.result) : res.result;
				if (!st || typeof st.running !== "boolean" || typeof st.degraded !== "boolean" ||
					(st.enabled !== "1" && st.enabled !== "0") || typeof st.table_ver !== "string" ||
					typeof st.node_list_ver !== "string" || typeof st.node_count !== "string" ||
					typeof st.active_node !== "string" || typeof st.active_name !== "string" ||
					(st.reselect_required !== "0" && st.reselect_required !== "1")) return failed();
				mr_node_sync_inflight = false;
				if (st) {
					mr_last_st = st;
					var curParsed = parse_nodes_and_ver();
					var curEffVer = curParsed.nodes.length === 0 ? "v1:empty" : String(db_mr["mr_node_list_ver"] || "");
					var stReq = (st.reselect_required === "1") ? "1" : "0";
					var curReq = (db_mr["mr_reselect_required"] === "1") ? "1" : "0";
					var reqDrift = stReq !== curReq;
					var verDrift = false;
					if (typeof st.node_list_ver === "string") {
						var stEffVer = (st.node_list_ver === "" && curParsed.nodes.length === 0) ? "v1:empty" : st.node_list_ver;
						verDrift = stEffVer !== curEffVer;
					}
					var actIdDrift = (typeof st.active_node === "string") && (st.active_node !== String(db_mr["mr_active_node"] || ""));
					var actNameDrift = (typeof st.active_name === "string") && (st.active_name !== String(db_mr["mr_active_name"] || ""));
					var runStopDrift = (!st.running && !st.degraded && db_mr["mr_enable"] === "1");
					var runStartDrift = (!!st.running && db_mr["mr_enable"] !== "1");

					if (stReq === "1") {
						db_mr["mr_reselect_required"] = "1";
						db_mr["mr_active_node"] = "";
						db_mr["mr_active_name"] = "";
					}
					if (runStopDrift) {
						db_mr["mr_enable"] = "0";
					} else if (runStartDrift) {
						db_mr["mr_enable"] = "1";
					}
					var enDrift = false;
					if (st.enabled === "0" || st.enabled === "1") {
						if (String(db_mr["mr_enable"] || "0") !== st.enabled) enDrift = true;
						db_mr["mr_enable"] = st.enabled;
					}
					if (!mr_enable_dirty) {
						$("#mr_enable").prop("checked", db_mr["mr_enable"] === "1");
					}

					if ((curParsed.nodes.length && !curParsed.reliable) || String(curParsed.nodes.length) !== (st.node_count || "0") || reqDrift || verDrift || actIdDrift || actNameDrift || runStopDrift || runStartDrift || enDrift) {
						reload_readonly_nodes(st);
					} else {
						render_node_section(st);
					}
				}
				if (st && st.running && !st.degraded) {
					$("#mr_run_state").html('<span class="mr-dot-ok"></span>运行中 · Xray ' + esc(st.xray_version || "") + ' (PID ' + esc(st.xray_pid) + ' / DNS PID ' + esc(st.cdns_pid) + ' / 前端 DNS ' + (st.DNS_FRONT_OK === "1" ? "正常" : esc(st.DNS_FRONT_OK || "已就绪")) + ')');
				} else if (st && st.degraded) {
					var frontPort = esc(st.dns_front_port || "53");
					var dnsBroken = (st.DNS_FRONT_OK === "0" || st.dns_restore_failed === "1" || db_mr["mr_dns_restore_failed"] === "1");
					if (runtime_keepalive_reselect(st) && !dnsBroken) {
						$("#mr_run_state").html('<span class="mr-dot-ok"></span>运行中（原节点已变更，待重新选择节点） (Xray:' + esc(st.xray_pid) + ' / DNS:' + esc(st.cdns_pid) + ')');
					} else if (runtime_node_unconfirmed(st) && st.cdns_pid && st.runtime_ready !== false && st.DNS_FRONT_OK !== "0" && !dnsBroken) {
						$("#mr_run_state").html('<span class="mr-dot-ok"></span>运行中（节点身份待确认） (Xray:' + esc(st.xray_pid) + ' / DNS:' + esc(st.cdns_pid) + ')');
					} else if ((st.running || st.runtime_ready) && st.DNS_FRONT_OK === "0") {
						$("#mr_run_state").html('<span class="mr-dot-off"></span>降级：前端 dnsmasq 入口无响应 (端口 ' + frontPort + ')');
					} else if (!st.running && dnsBroken) {
						var pendingNote = ((st.reselect_required === "1" || db_mr["mr_reselect_required"] === "1") ? " · 代理已停用且待重新选择合规节点" : " · 代理已停用");
						$("#mr_run_state").html('<span class="mr-dot-off"></span>故障：本地主 DNS 恢复失败，当前无法解析域名 (端口 ' + frontPort + ' 无响应' + pendingNote + ')');
					} else {
						$("#mr_run_state").html('<span class="mr-dot-off"></span>异常：代理或 DNS 子进程未就绪 (Xray:' + esc(st.xray_pid || "无") + ' / DNS:' + esc(st.cdns_pid || "无") + ')');
					}
				} else if ((st && st.reselect_required === "1") || db_mr["mr_reselect_required"] === "1") {
					$("#mr_run_state").html('<span class="mr-dot-off"></span>未启动（待重新选择合规节点）');
				} else {
					$("#mr_run_state").html('<span class="mr-dot-off"></span>未启动');
				}
				if (checkNet && st) {
					$("#mr_net_state").text("国内连通: " + (st.cn === "ok" ? "正常" : "异常") + " | 国际出口: " + (st.intl === "ok" ? "正常" : "未通"));
				}
			} catch (e) { failed(); }
		}
	});
}

function run_rpc(script, action, fields) {
	var id = parseInt(Math.random() * 100000000, 10);
	var postData = {"id": id, "method": script, "params": [action], "fields": fields || {}};
	$("#mr_log_modal").show();
	$("#mr_log_box").val("正在提交指令...\n");
	$.ajax({
		type: "POST",
		url: "/_api/",
		data: JSON.stringify(postData),
		dataType: "json",
		success: function() {
			poll_log();
		},
		error: function() {
			$("#mr_log_box").val("请求软件中心接口失败，请刷新页面重试。");
		}
	});
}

function poll_log() {
	if (logTimer) clearTimeout(logTimer);
	$.ajax({
		url: "/_temp/mr_log.txt",
		type: "GET",
		dataType: "text",
		cache: false,
		success: function(txt) {
			var clean = (txt || "").replace("XU6J03M6", "");
			var box = document.getElementById("mr_log_box");
			box.value = clean;
			box.scrollTop = box.scrollHeight;
			if ((txt || "").indexOf("XU6J03M6") !== -1) {
				load_dbus();
				return;
			}
			logTimer = setTimeout(poll_log, 900);
		},
		error: function() {
			logTimer = setTimeout(poll_log, 1200);
		}
	});
}

function save_and_apply() {
	if (!mr_form_ready) return;
	var fields = {
		"mr_enable": $("#mr_enable").is(":checked") ? "1" : "0",
		"mr_mode": $("#mr_mode").val(),
		"mr_auto_sync": $("#mr_auto_sync").is(":checked") ? "1" : "0",
		"mr_sources": encode_sources_val($("#mr_sources").val())
	};
	run_rpc("mr_config.sh", "apply", fields);
}

function sync_subscription() {
	if (!mr_form_ready) return;
	var fields = {
		"mr_sources": encode_sources_val($("#mr_sources").val()),
		"mr_auto_sync": $("#mr_auto_sync").is(":checked") ? "1" : "0"
	};
	run_rpc("mr_sub.sh", "sync", fields);
}

function use_node(id) {
	var key = String(id);
	var uid = mr_rendered_uids[key] || "";
	var fp = mr_rendered_fps[key] || "";
	if (!mr_has_reliable_ver || !/^v1:[0-9a-f]{16}$/.test(mr_rendered_ver || "") || !/^u1:[0-9a-f]{16}$/.test(uid)) {
		$("#mr_reselect_notice").html("<strong>节点列表需重新同步：</strong>当前页面缺少可靠的节点表版本校验信息，请先点击“立即同步订阅并校验节点”或刷新面板后再选择节点。").show();
		return;
	}
	var payload = {
		"mr_select_target": key,
		"mr_select_ver": mr_rendered_ver,
		"mr_select_uid": uid
	};
	if (fp) payload["mr_select_fp"] = fp;
	run_rpc("mr_sub.sh", "select", payload);
}

function upgrade_latest() {
	run_rpc("mr_update.sh", "upgrade", {});
}

function rollback_ver() {
	var v = $.trim($("#mr_target_ver").val());
	if (!v) {
		alert("请输入要回退的目标版本号，例如 1.0.0");
		return;
	}
	run_rpc("mr_update.sh", "rollback", {"mr_target_ver": v});
}
</script>
</head>
<body id="app" skin='<% nvram_get("sc_skin"); %>' onload="init();">
<div id="TopBanner"></div>
<div id="Loading" class="popup_bg"></div>
<table class="content" align="center" cellpadding="0" cellspacing="0">
<tr>
<td width="17">&nbsp;</td>
<td valign="top" width="202">
	<div id="mainMenu"></div>
	<div id="subMenu"></div>
</td>
<td valign="top">
	<div id="tabMenu" class="submenuBlock"></div>
	<table width="98%" border="0" align="left" cellpadding="0" cellspacing="0">
	<tr>
	<td align="left" valign="top">
		<div class="mr-wrap">
			<div class="mr-header">
				<div>
					<div class="mr-title">MerlinV2Ray <span id="mr_ver_badge" class="mr-badge">v1.0.15</span></div>
					<div class="mr-sub">纯净零广告 V2Ray / Xray 路由器透明代理（原生支持 VLESS Reality、VMess、Shadowsocks）</div>
				</div>
				<button type="button" class="mr-btn-ghost" onclick="location.href='Main_Soft_center.asp'">返回软件中心</button>
			</div>

			<div class="mr-card">
				<div class="mr-row">
					<span class="mr-label">运行状态</span>
					<div class="mr-val">
						<span id="mr_run_state">读取中...</span>
						<button type="button" class="mr-btn-sm" style="margin-left:10px" onclick="refresh_status(true)">检测连通性</button>
						<div id="mr_net_state" class="mr-hint"></div>
					</div>
				</div>
				<div class="mr-row">
					<span class="mr-label">启用透明代理</span>
					<div class="mr-val"><input type="checkbox" id="mr_enable" onchange="mr_enable_dirty = true;" /> <label for="mr_enable">开启全屋局域网透明代理</label></div>
				</div>
				<div class="mr-row">
					<span class="mr-label">分流模式</span>
					<div class="mr-val">
						<select id="mr_mode" class="mr-select">
							<option value="gfw">GFWList 智能分流（仅被屏蔽域名走代理）</option>
							<option value="chn">大陆白名单模式（国内 IP 直连，海外流量全走代理）</option>
							<option value="global">全局透明代理（除局域网外全部走代理）</option>
						</select>
					</div>
				</div>
				<div class="mr-actions">
					<button type="button" class="mr-btn-primary" onclick="save_and_apply()">保存并应用</button>
				</div>
			</div>

			<div class="mr-card">
				<div class="mr-card-title">订阅与节点管理 <span class="mr-muted">上次同步：<span id="mr_last_sync">尚未同步</span></span></div>
				<div id="mr_reselect_notice" class="mr-reselect-guide" style="display:none;"></div>
				<div id="mr_empty_guide" class="mr-empty-guide" style="display:none;">
					<strong>尚未添加订阅或节点：</strong>没有现成节点可直接选用搬瓦工官方直营
					<a href="https://justmysocks.store" target="_blank" rel="sponsored noopener noreferrer">Just My Socks (CN2 GIA / CMI 精品线)</a>，IP 被封免费自动更换，购买后复制后台订阅链接粘贴到下方即可一键导入全部 VLESS/Reality 节点；若有自有海外 VPS 也可直接部署标准 VLESS Reality 或 VMess 节点并导入链接。
				</div>
				<div class="mr-row">
					<span class="mr-label">节点来源（混贴）</span>
					<div class="mr-val">
						<textarea id="mr_sources" class="mr-textarea" rows="5" oninput="classify_sources_preview()" onchange="classify_sources_preview()" placeholder="可混贴订阅地址、节点链接与 JSON：支持多条 http/https 订阅地址、vless/vmess/ss 节点链接及以 { 开头的 Xray 出站 JSON（单个出站对象或 outbounds 数组）"></textarea>
						<div id="mr_sources_preview" class="mr-sources-preview" style="display:none;"></div>
						<div id="mr_sources_warn" class="mr-reselect-guide" style="display:none;margin-top:8px;margin-bottom:0;"></div>
						<div class="mr-hint"><input type="checkbox" id="mr_auto_sync" checked="checked" /> <label for="mr_auto_sync">每 6 小时自动静默同步订阅（上游换 IP 自动热切不断网）</label></div>
					</div>
				</div>
				<div class="mr-actions">
					<button type="button" class="mr-btn-primary" onclick="sync_subscription()">立即同步订阅并校验节点</button>
				</div>

				<div id="mr_node_table_wrap" style="display:none;margin-top:14px;">
					<table class="mr-table">
						<thead>
							<tr><th>序号</th><th>协议</th><th>节点名称</th><th>服务器地址</th><th>操作</th></tr>
						</thead>
						<tbody id="mr_node_tbody"></tbody>
					</table>
				</div>
			</div>

			<div class="mr-card">
				<div class="mr-card-title">在线更新与安全回退</div>
				<div class="mr-row">
					<span class="mr-label">在线升级</span>
					<div class="mr-val"><button type="button" class="mr-btn-sm" onclick="upgrade_latest()">检查并升级到最新正式版</button></div>
				</div>
				<div class="mr-row">
					<span class="mr-label">指定版本回滚</span>
					<div class="mr-val">
						<input type="text" id="mr_target_ver" class="mr-input-sm" placeholder="如 1.0.1" />
						<button type="button" class="mr-btn-sm" onclick="rollback_ver()">保配置回退到该版本</button>
					</div>
				</div>
			</div>

			<div id="mr_log_modal" class="mr-card" style="display:none;">
				<div class="mr-card-title">执行日志 <button type="button" class="mr-btn-sm" style="float:right" onclick="$('#mr_log_modal').hide()">收起</button></div>
				<textarea id="mr_log_box" class="mr-log" readonly="readonly"></textarea>
			</div>
		</div>
	</td>
	</tr>
	</table>
</td>
<td width="10" align="center" valign="top"></td>
</tr>
</table>
<div id="footer"></div>
</body>
</html>
