"""Exercise both dashboard views and the real Lua cache logic using synthetic data."""
from pathlib import Path
import shutil
import subprocess

root = Path(__file__).resolve().parents[2] / 'luci-app-openclash'
source = (root / 'luasrc/controller/openclash.lua').read_text()
logic = source[source.index('local function oix_plan_view'):source.index('function oix_checkin()')]
fixture = """
local now, stamp, cached, reply, seat, result, calls = 57599, 57599, nil, nil, "", nil, 0
local os = {time=function() return now end}
local uci = {load=function() end, get=function(_,_,_,key)
    if key == "oix_token" then return "fixture" else return seat end
end}
local fs = {unlink=function() cached=nil end, readfile=function() return cached end, mtime=function() return stamp end,
    oix_cli=function() calls = calls + 1; return reply end}
local HTTP = {prepare_content=function() end, header=function() end,
    write_json=function(out) result=out.result; code=out.code end}
local json = {parse=function(x) return x end}
local luci = {i18n={translate=function(s) return s end}}
local function oix_team_label() return "member" end
local function oix_with_google_flow(fn) return fn() end
local function oix_same_plan() return true end
local function oix_valid_token() return true end
local function oix_ensure_core() return true end
local function oix_team_supported() return true end
local function is_running() return false end
local function oix_write_private(_,info) cached=info; stamp=now end
""" + logic + """
reply = {information={plan="demo",today_used="9G"}}
oix_info()
assert(result.today_used=="9G" and calls==1 and result.usage_now==now)
oix_info()
assert(calls==1)
now,reply=57600,nil
oix_info()
assert(calls==2 and result.plan=="demo" and result.today_used==nil)
reply={information={team_token=true,today_used="10G",member_usage={today_used="2M"}}}
oix_info()
assert(calls==3 and result.today_used=="2M")
now,reply=58499,nil
oix_info()
assert(result.today_used=="2M" and calls==3)
now,reply=58500,{code="rate_limited"}
oix_info()
assert(result.today_used==nil and result.member_usage==nil and calls==4)
now,reply=58501,{code="team_unavailable"}
oix_info()
assert(cached==nil and result=="error" and code=="team_unavailable")
reply=nil
oix_info()
assert(result=="error")
reply={code="rejected",error="expired"}
oix_info()
local rejectedCalls=calls
oix_info()
assert(calls==rejectedCalls and result=="error")
local token={team_token=true,today_used="10G"}
oix_plan_view(token,"")
assert(token.today_used==nil)
local selected={today_used="90G",teams={{team_member_id=2,status="active",pool={used="8G"},member_usage={today_used="1M"}}}}
cached,seat,reply=nil,"2",{information=selected}
oix_info()
assert(result.team_supported and result.selected_team_member_id=="2")
assert(result.used=="8G" and result.today_used=="1M")
now,reply=now+900,nil
oix_info()
assert(result.used==nil and result.today_used==nil)
assert(result.teams[1].pool.used==nil and result.teams[1].member_usage==nil)
local missing={today_used="90G",teams=selected.teams}
assert(not oix_plan_view(missing,"9") and missing.today_used==nil)
now,cached,seat=143999,nil,""
fs.oix_cli=function() now=144000; return {information={today_used="old"}} end
oix_info()
assert(result.today_used==nil)
print("PASS UTC+8 cache, failure, in-flight rollover, personal and team usage")
"""
subprocess.run([shutil.which("luajit") or shutil.which("lua5.1") or shutil.which("lua") or "lua", "-"], input=fixture, text=True, check=True)

js = root / 'root/www/luci-static/resources/openclash/js'
subprocess.run(['node', '-'], cwd=js, text=True, check=True, input=r"""
const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm');
const read=file=>fs.readFileSync(file+'.js','utf8');
let time=57599000, callbacks=[], els={};
const document={addEventListener(){},getElementById(id){
  return els[id] ||= {classList:{toggle(){},add(){},remove(){}},options:[],style:{},add(){}};
}};
const ctx={window:{ocOixBoot:{loggedIn:true}},document, Date:class extends Date { static now(){ return time; } },Option:function(){},
  setTimeout(){},clearTimeout(){},XHR:{get(url,args,cb){callbacks.push(cb);}},bytesToSize:String};
vm.createContext(ctx);
vm.runInContext(read('oix_login'),ctx);
const login=ctx.OixCloud;
login.renderAccountInfo({usage_day:0,usage_updated:57599,team_token:true,today_used:'1M',member_usage:{used:'9M'}});
assert.equal(els['oix-today-used'].textContent,'1M');
assert.match(els['oix-member-usage'].textContent,/9M/);
time+=1000;
login.loadAccountInfo();
assert.equal(els['oix-today-used'].textContent,'--');
vm.runInContext(read('oixcloud'),ctx);
ctx.renderOixFields({usage_day:1,usage_updated:57600,used:'9M',today_used:'0B'});
assert.equal(els['oix-today-used'].textContent,'0B');
let scheduled;
ctx.setTimeout=(fn,ms)=>{scheduled=ms;return 1;};
login.usageUpdated=57600;
time+=600000;
login.startPolling();
assert.equal(scheduled,300000);
time+=300000;
login.startPolling();
assert.equal(scheduled,600000);
ctx.oixPollRefresh();
assert.equal(els['oix-used'].textContent,'--');
assert.equal(els['oix-today-used'].title,'--');
time+=86400000;
ctx.oixPollRefresh();
assert.equal(els['oix-today-used'].title,'--');
for (const skew of [-3600000, 3600000]) {
  time=57599000+skew;
  const sample={usage_day:0,usage_now:57599,usage_updated:57599,today_used:0,used:0,unused:0,team_token:true,member_usage:{used:0,month_used:0}};
  login.renderAccountInfo(sample);
  assert.match(els['oix-member-usage'].textContent,/0.*0/);
  assert.equal(els['oix-today-used'].textContent,'0');
  assert.equal(els['oix-used'].textContent,'0');
  login.startPolling();
  assert.equal(scheduled,1000);
  ctx.renderOixFields(sample);
  assert.equal(els['oix-today-used'].title,'0');
  assert.equal(scheduled,1000);
  time+=1000;
  login.expireUsage();
  assert.equal(els['oix-member-usage'].textContent,'');
  ctx.expireOixUsage();
  assert.equal(els['oix-today-used'].title,'--');
}
login.renderAccountInfo({selected_team_member_id:'1'});
assert.match(els['oix-member-usage'].textContent,/Update the oixCloud core/);
const status=read('status');
ctx.StateManager={batchUpdateDOM(){}};
ctx.StatsChart={metric:'traffic',feed(){},updateLegendValues(){}};
ctx.ocStatHtml=String;
vm.runInContext(status.slice(status.indexOf('var NetworkStatsManager ='),status.indexOf('var SettingsManager =')),ctx);
const methods=ctx.NetworkStatsManager;
methods.updateNetworkStats({sample_valid:true,up_total:11,down_total:0});
assert.equal(ctx.StatsChart.totals.up,11);
assert.equal(ctx.StatsChart.totals.down,0);
let rates=[];
ctx.StatsChart.feed=(name,rate)=>{ if (name==='up') rates.push(rate); };
for (const bad of [
  {sample_valid:false,up_total:0,down_total:0}, {up_total:0,down_total:0}, {sample_valid:null,up_total:0,down_total:0},
  {sample_valid:true,up_total:'0',down_total:0}, {sample_valid:true,up_total:null,down_total:0},
  {sample_valid:true,up_total:Infinity,down_total:0}, {sample_valid:true,up_total:0,down_total:-1}, {}
]) {
  methods.updateNetworkStats(bad);
  assert.equal(methods.lastTotals,null);
  assert.equal(rates.at(-1),null);
  assert.equal(ctx.StatsChart.totals.up,null);
  time+=1000;
  methods.updateNetworkStats({sample_valid:true,up_total:11000000,down_total:0});
  assert.equal(rates.at(-1),0);
}
time+=1000;
methods.updateNetworkStats({sample_valid:true,up_total:12048576,down_total:0});
assert.equal(rates.at(-1),1);
methods.start();
const delayed=callbacks.pop();
methods.stop();
methods.resetStats();
methods.start();
const current=callbacks.pop();
assert.notEqual(current,delayed);
delayed({status:200,responseText:'ok'},{sample_valid:true,up_total:99,down_total:100});
assert.equal(methods.lastTotals,null);
assert.equal(methods.lastTime,0);
assert.equal(ctx.StatsChart.totals.up,null);
current({status:200,responseText:'ok'},{sample_valid:true,up_total:10,down_total:11});
assert.equal(ctx.StatsChart.totals.up,10);
console.log('PASS login, overview, zero bytes and legacy core');
""")
