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
		return window.btoa(unescape(encodeURIComponent(str)));
	} catch (e) {
		return "";
	}
}

function b64dec(str) {
	try {
		return decodeURIComponent(escape(window.atob(str)));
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

function load_dbus() {
	$.ajax({
		type: "GET",
		url: "/_api/mr_",
		dataType: "json",
		async: true,
		cache: false,
		success: function(data) {
			db_mr = (data && data.result && data.result[0]) ? data.result[0] : {};
			render_form();
			refresh_status(false);
		}
	});
}

function render_form() {
	$("#mr_ver_badge").text("v" + (db_mr["mr_version"] || "1.0.6") + " (" + (db_mr["mr_arch"] || "router") + ")");
	$("#mr_enable").prop("checked", db_mr["mr_enable"] === "1");
	$("#mr_mode").val(db_mr["mr_mode"] || "gfw");
	$("#mr_auto_sync").prop("checked", db_mr["mr_auto_sync"] !== "0");
	$("#mr_sub_url").val(db_mr["mr_sub_url"] || "");
	$("#mr_manual_uris").val(db_mr["mr_manual_uris"] ? b64dec(db_mr["mr_manual_uris"]) : "");
	$("#mr_last_sync").text(db_mr["mr_last_sync"] || "尚未同步");

	var nodes = [];
	try {
		if (db_mr["mr_node_list"]) nodes = JSON.parse(db_mr["mr_node_list"]);
	} catch (e) {
		nodes = [];
	}

	var activeId = String(db_mr["mr_active_node"] || "1");
	if (!nodes.length) {
		$("#mr_empty_guide").show();
		$("#mr_node_table_wrap").hide();
	} else {
		$("#mr_empty_guide").hide();
		$("#mr_node_table_wrap").show();
		var html = "";
		for (var i = 0; i < nodes.length; i++) {
			var n = nodes[i];
			var sel = String(n.id) === activeId;
			html += '<tr class="' + (sel ? 'mr-row-active' : '') + '">';
			html += '<td>#' + esc(n.id) + '</td>';
			html += '<td><span class="mr-proto">' + esc(String(n.proto || "").toUpperCase()) + '</span></td>';
			html += '<td>' + esc(n.name) + '</td>';
			html += '<td>' + esc(n.host) + ':' + esc(n.port) + '</td>';
			html += '<td>' + (sel ? '<span class="mr-tag-on">当前使用</span>' : '<button type="button" class="mr-btn-sm" onclick="use_node(' + Number(n.id) + ')">切换</button>') + '</td>';
			html += '</tr>';
		}
		$("#mr_node_tbody").html(html);
	}
}

function refresh_status(checkNet) {
	var id = parseInt(Math.random() * 100000000, 10);
	var postData = {"id": id, "method": "mr_status.sh", "params": [checkNet ? "net" : "fast"], "fields": {}};
	$.ajax({
		type: "POST",
		url: "/_api/",
		data: JSON.stringify(postData),
		dataType: "json",
		success: function(res) {
			try {
				var st = typeof res.result === "string" ? JSON.parse(res.result) : res.result;
				if (st && st.running && !st.degraded) {
					$("#mr_run_state").html('<span class="mr-dot-ok"></span>运行中 · Xray ' + esc(st.xray_version || "") + ' (PID ' + esc(st.xray_pid) + ' / DNS PID ' + esc(st.cdns_pid) + ' / 前端 DNS ' + (st.DNS_FRONT_OK === "1" ? "正常" : esc(st.DNS_FRONT_OK || "已就绪")) + ')');
				} else if (st && st.degraded) {
					if (st.running && st.DNS_FRONT_OK === "0") {
						$("#mr_run_state").html('<span class="mr-dot-off"></span>降级：前端 dnsmasq 入口无响应 (端口 ' + esc(st.dns_front_port || "53") + ')');
					} else {
						$("#mr_run_state").html('<span class="mr-dot-off"></span>异常：代理或 DNS 子进程未就绪 (Xray:' + esc(st.xray_pid || "无") + ' / DNS:' + esc(st.cdns_pid || "无") + ')');
					}
				} else {
					$("#mr_run_state").html('<span class="mr-dot-off"></span>未启动');
				}
				if (checkNet && st) {
					$("#mr_net_state").text("国内连通: " + (st.cn === "ok" ? "正常" : "异常") + " | 国际出口: " + (st.intl === "ok" ? "正常" : "未通"));
				}
			} catch (e) {}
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
	var fields = {
		"mr_enable": $("#mr_enable").is(":checked") ? "1" : "0",
		"mr_mode": $("#mr_mode").val(),
		"mr_auto_sync": $("#mr_auto_sync").is(":checked") ? "1" : "0",
		"mr_sub_url": $.trim($("#mr_sub_url").val()),
		"mr_manual_uris": b64enc($.trim($("#mr_manual_uris").val()))
	};
	run_rpc("mr_config.sh", "apply", fields);
}

function sync_subscription() {
	var fields = {
		"mr_sub_url": $.trim($("#mr_sub_url").val()),
		"mr_manual_uris": b64enc($.trim($("#mr_manual_uris").val())),
		"mr_auto_sync": $("#mr_auto_sync").is(":checked") ? "1" : "0"
	};
	run_rpc("mr_sub.sh", "sync", fields);
}

function use_node(id) {
	run_rpc("mr_sub.sh", "select", {"mr_active_node": String(id)});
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
					<div class="mr-title">MerlinV2Ray <span id="mr_ver_badge" class="mr-badge">v1.0.6</span></div>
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
					<div class="mr-val"><input type="checkbox" id="mr_enable" /> <label for="mr_enable">开启全屋局域网透明代理</label></div>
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
				<div id="mr_empty_guide" class="mr-empty-guide" style="display:none;">
					<strong>尚未添加订阅或节点：</strong>没有现成节点可直接选用搬瓦工官方直营
					<a href="https://justmysocks.store" target="_blank" rel="sponsored noopener noreferrer">Just My Socks (CN2 GIA / CMI 精品线)</a>，IP 被封免费自动更换，购买后复制后台订阅链接粘贴到下方即可一键导入全部 VLESS/Reality 节点；若有自有 VPS 也可用姊妹开源项目
					<a href="https://v2ray.now/" target="_blank" rel="noopener">v2ray.now</a> 一句话自建服务端。
				</div>
				<div class="mr-row">
					<span class="mr-label">Base64 订阅地址</span>
					<div class="mr-val">
						<input type="text" id="mr_sub_url" class="mr-input" placeholder="粘贴标准 Base64 订阅链接（含 Just My Socks 订阅）" />
						<div class="mr-hint"><input type="checkbox" id="mr_auto_sync" checked="checked" /> <label for="mr_auto_sync">每 6 小时自动静默同步订阅（上游换 IP 自动热切不断网）</label></div>
					</div>
				</div>
				<div class="mr-row">
					<span class="mr-label">手动导入单条链接</span>
					<div class="mr-val">
						<textarea id="mr_manual_uris" class="mr-textarea" rows="3" placeholder="可选：每行一条 vless:// 、vmess:// 或 ss:// 节点链接"></textarea>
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
