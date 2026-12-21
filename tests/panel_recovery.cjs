// Run with node tests/panel_recovery.cjs. No npm install or router needed.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const asp = fs.readFileSync(process.argv[2] || path.join(__dirname, '../plugin/merlinray/webs/Module_merlinray.asp'), 'utf8');
const code = asp.split('<script type="text/javascript">')[1].split('</script>')[0];

function testPanel(win, ui, assert, report) {
  const sent = [];
  win.$.ajax = opt => sent.push(opt);
  const v = 'v1:aaaaaaaabbbbbbbb', other = 'v1:ccccccccdddddddd';
  const rows = [1, 2].map(id => ({
    id,
    name: 'row' + id,
    fp: String(id).repeat(64),
    uid: 'u1:' + String(id).repeat(16),
    port: 443
  }));
  const form = {mr_node_list:JSON.stringify(rows), mr_node_count:'2', mr_node_list_ver:v,
    mr_active_node:'1', mr_active_name:'row1', mr_active_fp:rows[0].fp, mr_enable:'1', mr_sub_url:'example'};
  const st = {running:true, degraded:false, enabled:'1', node_count:'2', table_ver:v,
    node_list_ver:v, active_node:'1', active_name:'row1', active_fp:rows[0].fp, reselect_required:'0', DNS_FRONT_OK:'1'};
  const queue = type => {
    const o = sent.shift();
    assert(o && o.type === type, 'expected '+type);
    return o;
  };
  const get = changes => queue('GET').success({result:[{...form, ...changes}]});
  const post = changes => queue('POST').success({result:JSON.stringify({...st,...changes})});
  function blocked(key) {
    const n = sent.length;
    const html = ui('mr_node_tbody').innerHTML;
    win.use_node(2);
    assert(!/mr-row-active|onclick="use_node/.test(html) && !win.mr_has_reliable_ver && sent.length === n, key);
    report(key);
  }
  function ready(key) {
    const html = ui('mr_node_tbody').innerHTML;
    assert(win.mr_has_reliable_ver && /mr-row-active/.test(html) && /use_node\(2\)/.test(html), key);
    report(key);
  }
  win.load_dbus();
  get();
  blocked('first GET, status pending');
  post();
  ready('validated initial list');
  win.refresh_status(false);
  post({running:false, degraded:true, xray_pid:'123', cfg_synced:false});
  const unknown = ui('mr_node_tbody').innerHTML;
  assert(!/mr-row-active/.test(unknown) && /use_node\(1\)/.test(unknown) &&
    /use_node\(2\)/.test(unknown), 'no false current node, allow explicit recovery');
  report('no false current node, allow explicit recovery');
  const pending = {running:false, degraded:true, xray_pid:'123', cdns_pid:'456',
    cfg_synced:false, runtime_ready:true};
  win.refresh_status(false);
  post(pending);
  const state = () => ui('mr_run_state').innerHTML;
  assert(/运行中（节点身份待确认）/.test(state()) && /123/.test(state()) &&
    /456/.test(state()) && !/未就绪/.test(state()), 'unknown identity with live daemons');
  report('unknown identity with live daemons');

  // S8(a): Live Xray kept running when active node was removed during subscription sync
  win.refresh_status(false);
  post({running:false, degraded:true, enabled:'1', xray_pid:'123', cdns_pid:'456',
    cfg_synced:false, runtime_ready:true, reselect_required:'1', active_node:'', active_name:'', active_fp:''});
  get({mr_reselect_required:'1', mr_active_node:'', mr_active_name:'', mr_active_fp:''});
  const s8Html = ui('mr_node_tbody').innerHTML;
  assert(/运行中（原节点已变更，待重新选择节点）/.test(state()) &&
    !/mr-row-active/.test(s8Html) && /use_node\(1\)/.test(s8Html) && /use_node\(2\)/.test(s8Html) &&
    /保持不断流/.test(ui('mr_reselect_notice').innerHTML), 'S8a keep-alive reselect banner and selectable rows');
  report('S8a keep-alive reselect state');

  // Restore steady state
  win.refresh_status(false);
  post();
  get();
  ready('restored steady state after S8a');

  win.refresh_status(false);
  post({...pending, runtime_ready:false});
  assert(/未就绪/.test(state()), 'unavailable ports cannot claim running');
  report('unavailable ports cannot claim running');
  win.refresh_status(false);
  post({...pending, DNS_FRONT_OK:'0'});
  assert(/dnsmasq/.test(state()) && !/代理已停用/.test(state()), 'frontend failure takes precedence');
  report('frontend failure takes precedence');
  win.refresh_status(false);
  post({xray_pid:'123', cfg_synced:true});
  ready('highlight after configuration confirmed');
  win.use_node(2);
  const request = JSON.parse(queue('POST').data);
  assert(request.method === 'mr_sub.sh' && request.params[0] === 'select' &&
    request.fields.mr_select_ver === v && request.fields.mr_select_uid === rows[1].uid &&
    request.fields.mr_select_fp === rows[1].fp &&
    request.fields.mr_select_target === '2', 'selection payload carries fp+ver+uid');
  report('verified S4 fp+ver+uid selection payload');
  win.refresh_status(true);
  const fail = queue('POST');
  assert(fail.timeout > 0, 'missing status timeout');
  fail.error(null, 'timeout');
  blocked('POST timeout');
  for (const [reason,result] of Object.entries({empty:null, invalidJSON:'{', incomplete:{},
    blankVersion:{...st,table_ver:''}, missingCount:{...st,node_count:null}, staleTable:{...st,table_ver:other}})) {
    win.refresh_status(false);
    queue('POST').success({result});
    blocked('bad status '+reason);
  }
  win.refresh_status(false);
  const stale = queue('POST');
  win.refresh_status(false);
  post();
  stale.error();
  ready('late failed status ignored');
  win.refresh_status(false);
  const lateGood = queue('POST');
  win.refresh_status(false);
  queue('POST').error();
  lateGood.success({result:st});
  blocked('late good status cannot undo failure');
  win.refresh_status(false);
  post({active_node:'2',active_name:'row2',active_fp:rows[1].fp});
  const oldGet = queue('GET');
  win.refresh_status(false);
  post();
  oldGet.success({result:[{...form,mr_active_node:'2',mr_active_name:'row2',mr_active_fp:rows[1].fp}]});
  ready('stale drift GET ignored after newer stable status');
  win.refresh_status(false);
  post({active_node:'2',active_name:'row2',active_fp:rows[1].fp});
  get();
  blocked('GET contradicts active ID');
  win.refresh_status(false);
  post({node_list_ver:other,table_ver:other});
  queue('GET').error();
  blocked('GET failure after drift');
  win.refresh_status(false);
  post();
  get();
  ready('next success recovers list');
  win.load_dbus();
  const first = queue('GET');
  win.load_dbus();
  get();
  post();
  first.success({result:[{...form,mr_node_list_ver:other}]});
  ready('older full GET ignored');
  ui('mr_sub_url').value = 'manual edit';
  ui('mr_enable').checked = false;
  win.mr_enable_dirty = true;
  win.refresh_status(false);
  post();
  assert(ui('mr_sub_url').value === 'manual edit' && !ui('mr_enable').checked, 'dirty fields');
  report('dirty switch and edited URL preserved');
  win.mr_enable_dirty = false;
  win.refresh_status(false);
  post();
  assert(ui('mr_enable').checked, 'untouched switch');
  report('untouched switch tracks router');
  win.load_dbus();
  queue('GET').error();
  win.save_and_apply();
  win.sync_subscription();
  assert(!sent.length, 'failed GET must not save a blank form');
  blocked('full GET failure');
  win.refresh_status(false);
  get();
  post();
  ready('retry after full GET failure');
  win.load_dbus();
  get();
  post({running:false, runtime_ready:false, degraded:true, cfg_synced:true,
    xray_pid:'', cdns_pid:''});
  const stopped = ui('mr_node_tbody').innerHTML;
  assert(!/当前使用|mr-row-active/.test(stopped) && /use_node\(1\)/.test(stopped) &&
    /use_node\(2\)/.test(stopped), 'dead pair must not mark a current row');
  report('no current row after both daemons die');
  const empty = {mr_node_list:'', mr_node_list_ver:'', mr_node_count:'0'};
  const emptyStatus = {...pending, node_list_ver:'', node_count:'0', table_ver:'v1:empty'};
  const hidden = el => el.hidden || (el.style && el.style.display === 'none');
  for (const label of ['subscription','manual']) {
    win.load_dbus();
    get({...empty, mr_sub_url: label==='subscription' ? 'example' : '',
      mr_manual_uris:label==='manual' ? 'dGVzdA==' : ''});
    post(emptyStatus);
    const notice = ui('mr_reselect_notice');
    assert(!hidden(notice) && /待确认/.test(notice.innerText) && /同步/.test(notice.innerText) &&
      hidden(ui('mr_empty_guide')), 'unconfirmed empty '+label);
    report('unconfirmed empty '+label);
  }
  win.load_dbus();
  get({...empty, mr_sub_url:'', mr_manual_uris:'', mr_enable:'0'});
  post({...emptyStatus, enabled:'0', degraded:false, xray_pid:'', cdns_pid:'', runtime_ready:false});
  assert(!hidden(ui('mr_empty_guide')), 'first use still shows setup');
  report('first use still shows setup');
  assert(!sent.length, 'unexpected queued requests');
}

if (require.main === module) {
  const elements = new Map();
  function ui(id) {
    if (!elements.has(id)) elements.set(id,{innerHTML:'', value:''});
    return elements.get(id);
  }
  const $ = sel => {
    const el = ui(sel.slice(1));
    return {
      val(v) { if (v === undefined) return el.value; el.value = v; return this; },
      prop(k,v) { el[k] = v; return this; },
      text(v) { el.innerText = v; return this; },
      html(v) { el.innerHTML = v; return this; },
      hide() { el.hidden = true; return this; },
      show() { el.hidden = false; return this; },
      is() { return el.checked; }
    };
  };
  $.trim = v => String(v).trim();
  const win = vm.createContext({$, atob, btoa});
  vm.runInContext(code, win);
  testPanel(win,ui,assert, key => console.log('PASS',key));
}
module.exports = {testPanel};
