"""Run LuCI configuration handlers with a simulated UCI cursor and HTTP stream."""
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / 'luci-app-openclash'
LIB = (APP / 'luasrc/openclash.lua').read_text()
CONTROLLER = (APP / 'luasrc/controller/openclash.lua').read_text()


def function(name, source=CONTROLLER):
    start = source.index('function ' + name + '(')
    return source[start:source.index('\nend\n', start)] + '\nend\n'


def lua(code):
    with tempfile.TemporaryDirectory() as work:
        interpreter = shutil.which('luajit') or shutil.which('lua5.1') or shutil.which('lua') or 'lua5.1'
        subprocess.run([interpreter, '-'], input=code, cwd=work, text=True, check=True)


HTTP = r'''
local form, result = {}, nil
local HTTP = {formvalue=function(k) return form[k] end, prepare_content=function() end,
    status=function(code) result={code=code} end, write_json=function(data) result=data end}
local i18n = {translate=function(text) return text end}
local luci = {i18n=i18n}
''' + function('is_safe_filename', LIB)


UPLOAD = '''
local stat, chmod, unlink = fs.stat, fs.chmod, fs.unlink
local function isfile(path) return fs.stat(path) ~= nil end
''' + function('upload_path', LIB) + function('with_config_lock', LIB) + function('stage_upload', LIB) + '''
fs.upload_path, fs.stage_upload, fs.with_config_lock = upload_path, stage_upload, with_config_lock
'''


class ConfigUpdates(unittest.TestCase):
    def test_import_reports_errors_without_redirect(self):
        server = (APP / 'luasrc/model/cbi/openclash/servers.lua').read_text()
        handler = server.split('o = a:option(Button,"Load_Config"', 1)[1].split('\nend\n', 1)[0]
        lua(HTTP + '''
local commit,rc,errors,redirects,reads=true,0,0,0,0
local uci={commit=function() return commit end}
local m={uci=uci,redirect='list'}
local o={add_error=function() errors=errors+1 end}
local file_path='router/config/sample.yaml'
local UTIL={shellquote=function(s) return s end}
local function translate(t) return t end
HTTP.redirect=function() redirects=redirects+1 end
luci.sys={call=function(cmd) reads=reads+1; return rc end}
''' + function('commit_all', server) + handler[handler.index('o.inputtitle'):] + '''
end
rc=1
o:write(1)
assert(errors==1 and redirects==0)
rc,commit=0,false
o:write(1)
assert(errors==2 and reads==1 and redirects==0)
commit=true
o:write(1)
assert(reads==2 and redirects==1)
''')

    def test_import_rejects_missing_and_empty_files(self):
        with tempfile.TemporaryDirectory() as work:
            Path(work, 'empty.yaml').touch()
            for name in ('groups', 'proxys'):
                script = (APP / f'root/usr/share/openclash/yml_{name}_get.sh').read_text()
                start = script.index('if [ ! -s "$CONFIG_FILE" ]')
                check = script[start:script.index('\nfi', start) + 3]
                for path in ('empty.yaml', 'missing.yaml'):
                    stub = 'LOG_OUT() { :; }\ndel_lock() { echo released; }\nCONFIG_FILE=$1\n'
                    run = subprocess.run(['sh', '-c', stub + check, 'sh', path], cwd=work, capture_output=True)
                    self.assertEqual(run.returncode, 1)
                    self.assertEqual(run.stdout, b'released\n')

    def test_subscription_schedule(self):
        lua(HTTP + r'''
local saved = {}
local fs = {IsYamlExt=function() return false end,
    config_file_path=function(name) return '/etc/openclash/config/'..name..'.yaml' end,
    sync_sub_overwrite_modules=function() end}
local uci = {add=function() return 'id' end, foreach=function() end, delete=function() end,
    set=function(_,_,_,key,value) saved[key]=value end, commit=function() return true end}
local SYS = {call=function() return 0 end}
''' + function('action_add_subscription') + r'''
form.name='sample'
action_add_subscription()
assert(result.status=='error')
form.address=''
action_add_subscription()
assert(result.status=='success')
form.address='https://example.invalid/sub'
for hour=0,23 do
    form.auto_update_time=string.format('%02d',hour)
    form.config_update_interval='525600'
    action_add_subscription()
    assert(result.status=='success' and saved.auto_update_time==tostring(hour))
    assert(saved.config_update_interval=='525600')
end
for _,bad in ipairs({'', '-1', '0.5', '1e2', '525601'}) do
    saved={}
    form.auto_update_time=bad
    form.config_update_interval=bad
    action_add_subscription()
    assert(not saved.auto_update_time and not saved.config_update_interval)
end
form.auto_update_time='24'
action_add_subscription()
assert(not saved.auto_update_time)
''')

    def test_selection_and_service_errors(self):
        lua(HTTP + r'''
local current = {enable='0', config_path='/etc/openclash/config/old.yaml'}
local calls,valid,commit,rc = {},true,true,0
local function is_running() return true end
local function isfile(name) return not name:find('missing') end
local UTIL={shellquote=function(x) return x end}
local SYS={call=function(cmd)
    if cmd:find('ruby') then return valid and 0 or 1 end
    calls[#calls+1]=cmd
    return rc
end}
local uci={get_all=function() return {enable=current.enable,config_path=current.config_path} end,
    get=function(_,_,_,k) return current[k] end,
    tset=function(_,_,_,values) for k,v in pairs(values) do current[k]=v end; return true end,
    set=function(_,_,_,k,v) current[k]=v end, commit=function() return commit end}
''' + function('validate_config_file', LIB) + function('save_config_selection', LIB) + '''
local fs={access=isfile, save_config_selection=save_config_selection}
''' + function('action_oc_action') + function('action_switch_config') + r'''
form.action='start'
for _,bad in ipairs({'../bad.yaml','missing.yaml'}) do
    form.config_file=bad
    action_oc_action()
    assert(result.status=='error' and #calls==0)
end
form.config_file='new.yaml'
valid=false
action_oc_action()
assert(result.status=='error' and #calls==0)
valid,commit=true,false
action_oc_action()
assert(result.status=='error' and current.enable=='0' and current.config_path:find('old.yaml') and #calls==0)
commit=true
action_oc_action()
assert(result.status=='success' and current.enable=='1' and current.config_path:find('new.yaml'))
assert(#calls==1 and calls[1]:find('openclash restart'))
form.action='stop'
rc=1
action_oc_action()
assert(result.code==500 and current.enable=='0' and calls[2]:find('openclash stop'))
form.config_file='/etc/openclash/config/missing.yaml'
action_switch_config()
assert(result.status=='error' and #calls==2)
''')

    def test_apply_editor_checks_config_before_restart(self):
        editor = (APP / 'luasrc/model/cbi/openclash/config.lua').read_text()
        apply = editor.split('o = a:option(Button, "Apply", " ")', 1)[1].split('\nend\n', 1)[0]
        lua(HTTP + r"""
local o, DISP = {}, {build_url=function() end}
HTTP.redirect=function() end
local conf='/etc/openclash/config/edited.yaml'
local current_config_path=conf
local saved={enable='0', config_path='/etc/openclash/config/original.yaml'}
local uci={get_all=function() return saved end,
    tset=function(_,_,_,v)
        if v.enable then saved.enable=v.enable end
        if v.config_path then saved.config_path=v.config_path end
        return true
    end,
    commit=function() return true end}
local exists,valid,restarts,errors=true,false,0,0
function o:add_error(_,kind) assert(kind=='invalid'); errors=errors+1 end
local function isfile(file) assert(file==conf); return exists end
local UTIL={shellquote=function(f) assert(f==conf); return f end}
local SYS={call=function(cmd)
    if cmd:find('YAML.valid_config_upload?',1,true) then return valid and 0 or 1 end
    assert(cmd:find('openclash restart')); restarts=restarts+1
end}
function translate(t) return t end
""" + function('validate_config_file', LIB) + function('save_config_selection', LIB) + """
local fs={isfile=isfile,validate_config_file=validate_config_file,save_config_selection=save_config_selection}
""" + apply + """
end
o:write(1)
assert(errors==1 and restarts==0 and saved.enable=='0')
exists=false
o:write(1)
assert(errors==2 and restarts==0 and saved.enable=='0')
exists,valid=true,true
o:write(1)
assert(errors==2 and restarts==1 and saved.enable=='1')
assert(saved.config_path=='/etc/openclash/config/original.yaml')
current_config_path,conf,exists=nil,'/etc/openclash/config/config.yaml',false
saved.config_path=nil
o:write(1)
assert(errors==2 and restarts==2 and not saved.config_path)
exists=true
o:write(1)
assert(errors==2 and restarts==3 and saved.config_path==conf)
""")

    def test_create_conflict_after_name_check(self):
        lua(HTTP + r"""
local fs={access=function() return false end}
local nixio={const={EEXIST=17},open_flags=function(...) return table.concat({...},',') end}
local errno=17
function nixio.open(_,flags)
    assert(flags:find('excl'))
    if errno then return nil,errno end
    return {close=function() end}
end
""" + function('create_new_file') + """
assert(not create_new_file('config.yaml') and result.code==409)
errno=5
assert(not create_new_file('config.yaml') and result.code==500)
errno=nil
assert(create_new_file('config.yaml'))
""")

    def test_remove_config_rolls_back_references_and_selection(self):
        model = (APP / 'luasrc/model/cbi/openclash/config.lua').read_text()
        lua(r'''
local CHIF='0'
local function dir() return {'other.yaml'} end
local name='sample.yaml'
local target='/etc/openclash/config/'..name
local staged='/etc/openclash/config/.temporary'
local function basename(path) return path:match('[^/]+$') end
local function filename(n) return n:gsub('%.yaml$','') end
local data,reloads,fail,pending,saved
local SYS={call=function() reloads=reloads+1 end}
local fs={upload_path=function() return staged end,uci_get_config=function() return target end,
    listdir=function() return {'other.yaml'} end,IsYamlExt=function() return true end,
    isfile=function() return true end,filename=filename,unlink=function(p) data[p]=nil end}
local os={rename=function(a,b)
    if fail=='rename' then return false end
    data[b],data[a]=data[a],nil
    return true
end}
local uci={get=function() return target end,changes=function() return fail=='pending' and {'other'} or {} end,
    revert=function() pending={} end,
    set=function(_,_,_,_,v) pending.selection=v; return fail~='set' end,
    delete=function(_,_,section) pending[section]=true; return fail~='delete' end,
    set_list=function(_,_,id,_,paths) pending[id]=paths; return fail~='list' end,
    foreach=function(_,_,kind,fn)
        if fail=='read' then return nil,'error' end
        if kind=='config_overwrite' then
            fn({['.name']='multi',config={'all',target,'other'}})
            fn({['.name']='single',config=target})
            fn({['.name']='unrelated',config={'other'}})
        else fn({['.name']=kind,name='sample',config=name}) end
    end,commit=function()
        if fail=='commit' then return false end
        if fail=='exception' then error('failed commit') end
        saved=pending
        return true
    end}
''' + function('age_config_name', LIB) + function('get_age_keys', LIB) + function('IsYamlExt', LIB) + function('config_refs', LIB) + function('detached_config_history', LIB) + function('commit_config_change', LIB) + '''
fs.config_refs,fs.commit_config_change=config_refs,commit_config_change
fs.detached_config_history=detached_config_history
''' + function('default_config_path', model) + function('remove_config', model) + '''
for _,scenario in ipairs({'rename','pending','set','read','delete','list','commit','exception','ok'}) do
    fail,pending,saved,reloads=scenario,{},nil,0
    data={[target]='old',['/etc/openclash/history/sample.db']='history',['/etc/openclash/sample.yaml']='runtime'}
    if fail=='ok' then
        assert(remove_config(name) and reloads==1 and not next(data))
        assert(saved.selection=='/etc/openclash/config/other.yaml')
        assert(saved.config_subscribe and saved.subscribe_info and saved.config_age_secret and saved.group_rename)
        assert(#saved.single==0 and table.concat(saved.multi,',')=='all,other' and not saved.unrelated)
    else
        assert(not remove_config(name) and reloads==0 and not saved and not next(pending),scenario)
        assert(data[target]=='old' and not data[staged] and data['/etc/openclash/history/sample.db']=='history')
        assert(data['/etc/openclash/sample.yaml']=='runtime')
    end
end
''')

    def test_rename_reverts_pending_changes_before_the_next_commit(self):
        lua(HTTP + r"""
local function dir() return {'B.yaml'} end
local folder='/etc/openclash/config/'
local old,new=folder..'A.yaml',folder..'B.yaml'
local plugin_file_dirs={[folder]=true}
form={file_path=folder,file_name='A.yaml',new_file_name='B.yaml'}
local pending,saved,files,fault,history,reloads
local subscription,has_keys=true,true
local function basename(path) return path:match('[^/]+$') end
local function create_new_file(p)
    if files[p] then HTTP.status(409); return false end
    files[p]=''
    return true
end
local os={rename=function(a,b)
    if fault=='move' then return false end
    assert(files[a]); files[b],files[a]=files[a],nil; return true
end}
local fs={with_config_lock=function(action) return fault~='lock' and action() end,
    isfile=function(p) return files[p]~=nil end, unlink=function(p) files[p]=nil end,
    rename_config_history=function() history=true end,rename=os.rename}
local SYS={call=function() reloads=reloads+1 end}
local uci={changes=function() return pending end,revert=function() pending={} end,
    get_all=function() return {config_path=old} end,
    foreach=function(_,_,kind,fn)
        if kind=='config_age_secret' and not has_keys then return end
        if kind=='config_subscribe' and subscription=='both' then fn({['.name']='pending',name='B'}) end
        local path=kind=='config_overwrite' and {old,'all'} or 'A.yaml'
        fn({['.name']=kind,name='A',config=path})
    end,
    set=function(_,_,kind,_,v) pending[kind]=v; return fault~='set' end,
    set_list=function(_,_,kind,_,v) pending[kind]=v[1]; return fault~='list' end,
    commit=function()
        if fault=='exception' then error('failed commit') end
        if fault=='commit' then return false end
        saved,pending=pending,{}
        return true
    end}
""" + ''.join(function(n, LIB) for n in ('filename', 'age_config_name', 'get_age_keys', 'IsYamlExt', 'config_refs', 'migrate_config', 'commit_config_change')) + """
fs.migrate_config,fs.commit_config_change=migrate_config,commit_config_change
fs.age_config_name,fs.IsYamlExt,fs.get_age_keys=age_config_name,IsYamlExt,get_age_keys
""" + function('rename_file') + """
for _,why in ipairs({'lock','pending','conflict','move','set','list','commit','exception','ok'}) do
    fault,files,history,reloads=why,{[old]='config',['/etc/openclash/A.yaml']='runtime'},false,0
    pending,saved,result={},nil,nil
    if why=='pending' then pending.other=true end
    if why=='conflict' then files[new]='other' end
    rename_file()
    if why=='ok' then
        assert(result.code==200 and files[new]=='config' and not files[old] and history and reloads==1)
        assert(files['/etc/openclash/B.yaml']=='runtime' and saved.config==new and saved.config_overwrite==new)
        assert(saved.config_subscribe=='B' and saved.config_age_secret=='B' and saved.group_rename=='B.yaml')
    else
        assert(result.code==(why=='conflict' and 409 or 500) and not saved and not history and reloads==0,why)
        assert(files[old]=='config' and files[new]==(why=='conflict' and 'other' or nil))
        assert(files['/etc/openclash/A.yaml']=='runtime')
        fault=nil
        assert(uci:commit() and not saved.config and not saved.config_subscribe and not saved.config_age_secret)
        assert(not saved.group_rename and not saved.config_overwrite and (not not saved.other)==(why=='pending'))
    end
end
fault,has_keys=nil,false
for _,target in ipairs({'B.yml','B.yaml'}) do
    form.new_file_name=target
    subscription=target=='B.yml' and true or 'both'
    files,pending,saved,result={[old]='original'},{},nil,nil
    if target=='B.yml' then files[new]='local' end
    rename_file()
    assert(result.code==409 and files[old]=='original' and not next(pending) and not saved)
    if target=='B.yml' then assert(files[new]=='local') end
end
""")

    def test_history_after_account_migration(self):
        start = CONTROLLER.index('if switching then fs.unlink("/tmp/oix_info")')
        finish = CONTROLLER.index('if not select_profile then', start)
        lua(r'''
local legacy_file,config_file='oixCloud - smart.yaml','oixCloud.yaml'
local old,new='/etc/openclash/history/oixCloud - smart.db','/etc/openclash/history/oixCloud.db'
local files
local function basename(p) return p end
local function dir()
    local result={}
    for f in pairs(files) do result[#result+1]=f end
    return result
end
local function isfile(p) return files[p] end
local fs={unlink=function(p) files[p]=nil end,rename=function(a,b) files[b],files[a]=files[a],nil end}
''' + ''.join(function(n, LIB) for n in ('filename','IsYamlExt','detached_config_history','rename_config_history')) + '''
fs.rename_config_history=rename_config_history
for _,kind in ipairs({'normal','shared','existing'}) do
    files={[legacy_file]=true,[old]='history'}
    if kind=='shared' then files['oixCloud - smart.yml']=true end
    if kind=='existing' then files[new]='current' end
''' + CONTROLLER[start:finish] + '''
    assert(not files[legacy_file])
    if kind=='normal' then assert(files[new]=='history' and not files[old])
    else assert(files[old]=='history' and files[new]==(kind=='existing' and 'current' or nil)) end
end
''')

    def test_migration_uses_callers_cursor(self):
        lua(r'''
local function basename(x) return x:match('([^/]+)$') end
local function filename(x) return x:gsub('%.yaml$','') end
local function isfile() return false end
local uci={}
local function dir() return {} end
local cursor={get_all=function() return {config_path='old.yaml'} end,
    foreach=function(self,_,kind,fn)
        fn({['.name']=kind,name='old',config='old.yaml'})
    end, set=function(self,_,section,k,v) self[section]=v; return not self.fail end,
    set_list=function(self,_,section,k,v) self[section]=v[1]; return true end}
''' + function('age_config_name', LIB) + function('get_age_keys', LIB) + function('IsYamlExt', LIB) + function('config_refs', LIB) + function('migrate_config', LIB) + r'''
assert(migrate_config(cursor,'old.yaml','new.yaml',false))
for _,kind in ipairs({'config_subscribe','subscribe_info','config_age_secret'}) do assert(cursor[kind]=='new') end
for _,kind in ipairs({'config','proxy_groups','proxy_providers','proxies','group_rename','config_overwrite'}) do
    assert(cursor[kind]=='new.yaml')
end
local deleted={}
function cursor:delete(_,section) deleted[section]=true; return true end
assert(config_refs('old.yaml',nil,cursor))
assert(deleted.group_rename)
cursor.fail=true
assert(not migrate_config(cursor,'old.yaml','new.yaml',false))
''')

    def test_overwrite_commit_and_rename(self):
        stubs = HTTP + r'''
local save, section, download, read_error = true, nil, 'download', nil
local uci = {
    foreach=function(_,_,_,callback) if section then callback(section) end; return true,read_error end,
    add=function() return 'sid' end,
    changes=function() return form.staged and {{'set','sid'}} or {} end,
    revert=function() form.staged=nil end,
    tset=function(_,_,_,data) form.staged=data; return true end,
    set=function(_,_,_,key,value) if form.staged then form.staged[key]=value end; return true end,
    delete=function(_,_,_,key) if form.staged then form.staged[key]=nil end; return true end,
    set_list=function() return true end,
    commit=function()
        if save=="throw" then error("storage unavailable") end
        if save then form.saved,form.staged=form.staged,nil end
        return save
    end
}
HTTP.getenv=function() return 'POST' end
local handler
HTTP.setfilehandler=function(callback) handler=callback end
HTTP.formvalue=function(k)
    if k=='config_file' then handler({file='local'},'replacement',true) end
    return form[k]
end
local UTIL={shellquote=function(x) return "'"..x.."'" end}
local SYS={exec=function(cmd)
    local f=assert(io.popen(cmd)); local result=f:read('*a'); f:close(); return result
end}
local function write(path,data)
    local f=assert(io.open(path,'w')); assert(f:write(data)); f:close(); return true
end
local function read(path)
    local f=io.open(path); if not f then return end
    local text=f:read('*a'); f:close(); return text
end
local function exists(path) return read(path)~=nil end
local fs={rename=os.rename,unlink=os.remove,isfile=exists,access=exists,filesize=tostring,
    chmod=function() return true end, writefile=write,
    link=function(src,dest) return os.execute('ln '..src..' '..dest)==0 end,
    stat=function(path,key)
        local text=read(path)
        if not text then return end
        if key=='size' then return #text end
        return {size=#text,type='regular',uid=0,gid=0,modestr='rw-r--r--'}
    end}
local locked=false
local nixio={fs={mkdir=function() end,readlink=function() end},open=function()
    return {lock=function(self)
        if locked then return false end
        locked=true
        self.held=true
        return true
    end,close=function(self) if self.held then locked=false end end}
end}
local function stream_curl_download(_,tmp,_,progress)
    assert(progress and tmp:match('^router/overwrite/%.openclash%-upload%.'))
    write(tmp,download); return 0
end
fs.parse_sub_overwrite_links=function(raw)
    local links,invalid={},0
    for line in tostring(raw or ''):gmatch('[^\r\n]+') do
        local value=line:match('^%s*(.-)%s*$')
        if value~='' then
            if value:match('^https?://') then links[#links+1]={url=value} else invalid=invalid+1 end
        end
    end
    return links,invalid
end
fs.fetch_sub_overwrite_content=function(raw,ua,name,progress)
    local tmp='router/overwrite/.openclash-upload.fixture'
    local rc=stream_curl_download(raw,tmp,name,progress)
    local content=read(tmp)
    if content then fs.unlink(tmp) end
    return rc,content or '','config'
end
local json={stringify=function(v) return v end}
local function stream_line(v) result=v end
''' + UPLOAD + function('install_file', LIB) + function('commit_config_change', LIB) + 'fs.install_file,fs.commit_config_change=install_file,commit_config_change\n' + ''.join(function(n) for n in ('install_module', 'receive_config',
                                   'action_upload_overwrite', 'action_overwrite_subscribe_info'))
        lua(stubs.replace('/etc/openclash/', 'router/') + r'''
assert(os.execute('mkdir -p router/overwrite')==0)
local a,b='router/overwrite/local','router/overwrite/b'
write(a,'original')
write('first','new')
write('second','later')
local finish=assert(install_module('first',a))
assert(locked and not install_module('second',a))
finish(false)
assert(not locked and read(a)=='original')
form={filename='b',old_filename='local',config='all',stream='1'}
read_error='read failed'
action_overwrite_subscribe_info()
assert(result.status=='error' and read(a)=='original' and not exists(b))
read_error=nil
save=false
action_overwrite_subscribe_info()
assert(result.status=='error' and read(a)=='original' and not exists(b))
save=true
action_overwrite_subscribe_info()
assert(result.status=='success' and not exists(a) and read(b)=='original')
write(a,'existing')
section={name='b',['.name']='sid'}
form.filename='local'
form.old_filename='b'
action_overwrite_subscribe_info()
assert(result.status=='error' and read(a)=='existing' and read(b)=='original')
form.old_filename=nil
form.type='http'
form.url='https://example.invalid/file'
save=false
action_overwrite_subscribe_info()
assert(result.status=='error' and read(a)=='existing' and not locked and not form.staged)
save="throw"
action_overwrite_subscribe_info()
assert(result.status=='error' and read(a)=='existing' and not locked and not form.staged)
save=true
action_overwrite_subscribe_info()
assert(result.status=='success' and read(a)=='download')
section={name='local',['.name']='sid',type='http',url=form.url}
save=false
action_upload_overwrite()
assert(result.status=='error' and read(a)=='download' and not form.staged)
save=true
assert(uci:commit() and not form.saved)
form.staged={unrelated=true}
action_upload_overwrite()
assert(result.status=='error' and form.staged.unrelated and read(a)=='download')
form.staged=nil
action_upload_overwrite()
assert(result.status=='success' and read(a)=='replacement')
assert(form.saved.type=='file' and form.saved.url=='' and not form.staged)
assert(SYS.exec("find router -name '.openclash-upload.*'")=='')
''')

    def test_form_uploads_and_editor_replace_only_complete_files(self):
        editor = (APP / 'luasrc/model/cbi/openclash/config.lua').read_text()
        other = (APP / 'luasrc/model/cbi/openclash/other-file-edit.lua').read_text()
        receive = other[other.index('local upload, failure'):other.index('m = Map(')]
        other_commit = other.split('o = a:option(Button, "Commit", " ")', 1)[1].split('o = a:option(Button,"Back"', 1)[0]
        upload = editor[editor.index('local dir, fd, clash'):editor.index('-- listdir sorts')]
        commit = editor.split('o = a:option(Button, "Commit", " ")', 1)[1].split('\nend\n', 1)[0]
        write = editor[editor.index('sev.write ='):editor.index('def = s:option')]
        apply = editor.split('o = a:option(Button, "Apply", " ")', 1)[1].split('\nend\n', 1)[0]
        code = HTTP + r"""
local function write(path,data)
    local f=assert(io.open(path,'wb')); assert(f:write(data)); assert(f:close())
end
local function read(path)
    local f=io.open(path,'rb'); if not f then return end
    local bytes=f:read('*a'); f:close(); return bytes
end
local function translate(t) return t end
local target='router/config/sample.yaml'
local original='mode: direct'
local UTIL={shellquote=function(p) return "'"..p.."'" end}
local function dir() return {} end
local restarts,selected,errors,commits=0,nil,0,0
local encryption
local function default_config_set(name) selected=name end
local SYS={exec=function(cmd)
    local f=assert(io.popen(cmd)); local out=f:read('*a'); f:close(); return out
end,call=function(cmd)
    if cmd:find('age encrypt',1,true) then
        assert(cmd:find("^/tmp/etc/openclash/core/clash_meta "))
        local src,dst=cmd:match("age encrypt 'public' '([^']+)' '([^']+)'")
        assert(src and dst)
        if encryption=='fail' then return 1 end
        if encryption=='plain' then write(dst,read(src))
        elseif encryption~='empty' then write(dst,'-----BEGIN AGE ENCRYPTED FILE----- '..read(src)) end
        return 0
    end
    assert(cmd:find('openclash restart')); restarts=restarts+1
end}
local function uci_get_config() return "1" end
local nixio={fs={readlink=function() end},open=function()
    return {lock=function() return true end, close=function() end}
end}
local fs={is_safe_filename=is_safe_filename, IsYamlExt=function(n) return n:lower():match('%.ya?ml$') end,
    uci_get_config=function() return target end,readfile=read,writefile=write,unlink=os.remove,
    rename=os.rename,chmod=function() return true end,save_config_selection=function() return true end,
    validate_config_file=function(name,stage)
        local content=read(stage or name)
        if encryption=='mismatch' and is_age_encrypted(content) then return false, 'unreadable' end
        return content and not content:find('invalid'), 'invalid'
    end,stat=function(path,key)
        local data=read(path); if not data then return end
        if key=='size' then return #data end
        return {type='regular',uid=0,gid=0,modestr='rw-r--r--'}
    end}
local function basename(path) return path:match('[^/]+$') end
local uci={commit=function() commits=commits+1 end,foreach=function(_,_,_,fn)
    if encryption=='read-error' then return nil,'read failed' end
    if fn({name='unrelated',public='other'})~=false and encryption then
        fn({name='sample',public='public'})
    end
end}
""" + UPLOAD + ''.join(function(n, LIB) for n in ('filename', 'age_config_name', 'get_age_keys', 'is_age_encrypted', 'meta_core_path', 'age_command', 'encrypt_config_edit')) + r"""
validate_config_file=fs.validate_config_file
""" + function('prepare_config_edit', LIB) + r"""
fs.prepare_config_edit=prepare_config_edit
fs.prepare_config_upload=prepare_config_edit
local restores=0
fs.backup_upload_path=function() return upload_path('router') end
fs.restore_backup=function(path)
    assert(read(path)=='complete')
    restores=restores+1
    return true
end
local DISP={build_url=function() end}
HTTP.redirect=function() end
local upload_name='Sample.YML'
local function submit(kind, failure, content)
    local CHIF, o, sev = '0', {}, {}
    function o:add_error() errors=errors+1 end
    sev.add_error=o.add_error
    local handler
    HTTP.setfilehandler=function(cb) handler=cb end
    HTTP.formvalue=function(key)
        if key=='file_type' then return kind end
        if key~='upload' or kind=='text' or kind=='missing' then return end
        local meta={name=kind=='editor' and 'oc_editor_content' or 'ulfile',file=upload_name}
        if kind=='proxy-provider' or kind=='rule-provider' then meta.file='list' end
        handler(meta,content:sub(1,3),false)
        if failure=='truncated' then return end
        handler(meta,content:sub(4),true)
        if failure=='parse' then error('broken multipart') end
        if failure=='duplicate' then handler(meta,'extra',true) end
        if kind~='editor' then return '1' end
    end
""" + upload + write + """
    if kind=='backup-file' then return o.value end
    if kind=='text' then sev:write(1,content)
    elseif kind=='editor' or kind=='missing' then sev:write(1,'oc-editor-streamed') end
    if kind=='editor' or kind=='text' or kind=='missing' then
        local current_config_path=conf
""" + commit + r"""
        end
        o:write(1)
""" + apply + r"""
        end
        o:write(1)
        assert(commits==restarts)
    end
end
assert(os.execute('mkdir -p router/config router/proxy_provider router/rule_provider')==0)
write(target,original)
for _,kind in ipairs({'editor','config','proxy-provider','rule-provider','backup-file'}) do
    local dest=kind=='proxy-provider' and 'router/proxy_provider/list' or
               kind=='rule-provider' and 'router/rule_provider/list' or target
    write(dest,original)
    for _,failure in ipairs({'truncated','parse','duplicate','rename','short','write','close'}) do
        local rename,open=os.rename,io.open
        io.open=function(path,mode)
            local f=open(path,mode)
            if not f or mode~='wb' then return f end
            return {write=function(_,bytes)
                if failure=='write' then return nil end
                return f:write(failure=='short' and bytes:sub(2) or bytes)
            end,close=function() return f:close() and failure~='close' end}
        end
        if failure=='rename' then os.rename=function() return nil end end
        if kind=='backup-file' then
            if failure~='rename' then
                assert(submit(kind,failure,'complete')=='Backup File Restore Failed!')
                assert(restores==0)
            end
        else
            submit(kind,failure,'mode: global')
        end
        os.rename,io.open=rename,open
        assert(read(dest)==original and restarts==0 and not selected, kind..' '..failure)
    end
end
assert(submit('backup-file',nil,'')=='Backup File Restore Failed!' and restores==0)
assert(submit('backup-file',nil,'complete')=='Backup File Restore Successful!' and restores==1)
for _,kind in ipairs({'missing','editor','config','text'}) do
    submit(kind,nil,'invalid')
    assert(read(target)==original and restarts==0 and not selected,kind)
end
submit('editor',nil,'mode: global')
assert(read(target)=='mode: global' and restarts==1)
submit('text',nil,'mode: rule'..string.char(13,10))
assert(read(target)=='mode: rule\n' and restarts==2)
for _,failure in ipairs({'fail','empty','plain','mismatch','read-error'}) do
    encryption=failure
    submit('editor',nil,'mode: direct')
    assert(read(target)=='mode: rule\n' and restarts==2)
end
encryption='ok'
submit('text',nil,'mode: direct')
assert(read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: direct' and restarts==3)
submit('editor',nil,'mode: global')
assert(read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: global' and restarts==4)
local function edit(file_path,scenario,content)
    local handler,redirect
    local m,o={redirect='back'}, {add_error=function() end}
    HTTP.redirect=function(url) redirect=url end
    HTTP.setfilehandler=function(cb) handler=cb end
    HTTP.formvalue=function()
        if scenario=='text' or scenario=='missing' then return end
        local meta={name='oc_editor_content'}
        handler(meta,content:sub(1,2),false)
        if scenario=='truncated' then return end
        handler(meta,content:sub(3),true)
        if scenario=='parse' then error('multipart') end
        if scenario=='duplicate' then handler(meta,'extra',true) end
    end
""" + receive + function('o.write', other) + """
    o:write(1,scenario=='text' and content or 'oc-editor-streamed')
""" + other_commit + r"""
    o:write(1)
    return redirect
end
for _,failure in ipairs({'missing','truncated','parse','duplicate'}) do
    assert(not edit(target,failure,'mode: direct'))
    assert(read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: global')
end
for _,failure in ipairs({'fail','mismatch','empty','read-error'}) do
    encryption=failure
    assert(not edit(target,'editor','mode: direct'))
    assert(not edit(target,'text','mode: direct'))
    assert(read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: global')
end
encryption='ok'
assert(edit(target,'editor','mode: rule')=='back' and read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: rule')
assert(edit(target,'text','mode: direct\r\n')=='back' and read(target)=='-----BEGIN AGE ENCRYPTED FILE----- mode: direct\n')
for _,path in ipairs({'router/proxy_provider/list','router/rule_provider/list'}) do
    assert(edit(path,'editor','invalid')=='back' and read(path)=='invalid')
end
encryption=nil
local target_before=read(target)
submit('config',nil,'mode: direct')
assert(read(target)==target_before and selected==upload_name and read('router/config/'..upload_name)=='mode: direct')
upload_name='Sample.conf'
submit('config',nil,'mode: direct')
assert(selected=='Sample.conf' and read('router/config/Sample.conf')=='mode: direct')
for _,kind in ipairs({'proxy-provider','rule-provider'}) do
    local data='binary'..string.char(0)..'provider'
    submit(kind,nil,data)
    assert(read('router/'..kind:gsub('-','_')..'/list')==data)
end
assert(SYS.exec("find router -name '.openclash-upload.*'")=='')
"""
        lua(code.replace('/etc/openclash/', 'router/'))

    def test_age_partial_output_is_never_published(self):
        lua(r'''
local paths,fail={},nil
local count=0
local function upload_path()
    count=count+1
    local p='oc-age-tmp-'..count
    local f=assert(io.open(p,'wb')); f:close()
    paths[#paths+1]=p
    return p
end
local function unlink(p) assert(os.remove(p)) end
local function stat(p)
    local f=assert(io.open(p,'rb'))
    local size=f:seek('end')
    f:close()
    return fail=='short' and size-1 or size
end
local function age_command(op,key,src,dst) return dst end
local SYS={call=function(path)
    local file=assert(io.open(path,'wb'))
    assert(file:write(fail and 'partial' or 'complete'))
    assert(file:close())
    return fail=='command' and 1 or 0
end}
''' + function('age_transform', LIB) + function('age_decrypt', LIB) + function('age_encrypt', LIB) + '''
for _,transform in ipairs({age_decrypt,age_encrypt}) do
    fail='command'; assert(not transform('test','source'))
    fail='short'; assert(not transform('test','source'))
    fail=nil; assert(transform('test','source')=='complete')
end
for _,path in ipairs(paths) do assert(not io.open(path)) end
''')

    def test_age_keys_for_startup_and_subscription_forms(self):
        script = (APP / 'root/usr/share/openclash/uci.sh').read_text()
        lookup = script[script.index('uci_age_keys_dump()'):script.index('uci_set_age_keys_by_name()')]
        lookup = lookup[:lookup.index('  [ -f')] + lookup[lookup.index('  uci -q show'):]
        init = (APP / 'root/etc/init.d/openclash').read_text()
        startup = init[init.index('      config_choose\n'):init.index('      do_run_mode\n', init.index('      config_choose\n'))]
        self.assertEqual(init.count('SECRET_KEY=$(uci_get_age_secret_keys'), 1)
        stub = r"""
uci() {
  echo "openclash.a=config_age_secret"
  echo "openclash.a.name='$key_name'"
  echo "openclash.a.secret='test'"
}
CONFIG_NAME=missing.yaml
config_choose() { CONFIG_NAME='A.b.yaml'; }
start_fail() { exit 1; }
"""
        for name in ('A.b', 'A.b.yaml', 'A.b.yml', 'A.b.other'):
            cmd = 'key_name=$1\n' + stub + lookup + startup + 'printf "%s" "$SECRET_KEY"'
            result = subprocess.check_output(['sh', '-c', cmd, 'sh', name], text=True)
            self.assertEqual(result, 'test' if name in ('A.b', 'A.b.yaml') else '')
        for suffix in ('yaml', 'YML'):
            name = 'A.b.' + suffix
            self.assertEqual(subprocess.check_output(['sh', '-c', cmd.replace('A.b.yaml', name + '.yaml'),
                                                     'sh', name], text=True), 'test')
        cmd = "active=A.b.yml\nkey_name=A.b.yml\n" + stub + lookup + 'uci_get_age_secret_keys A.b A.b.yaml'
        self.assertEqual(subprocess.check_output(['sh', '-c', cmd]), b'')
        pairs = """
uci() {
  echo "openclash.a=config_age_secret"
  echo "openclash.a.name='A.yaml'"
  echo "openclash.a.secret='one'"
  echo "openclash.b=config_age_secret"
  echo "openclash.b.name='A.yml'"
  echo "openclash.b.secret='two'"
}
"""
        for name, expected in [('A.yaml', 'one'), ('A.yml', 'two')]:
            cmd = pairs + lookup + 'uci_get_age_secret_keys A "$1"'
            self.assertEqual(subprocess.check_output(['sh', '-c', cmd, 'sh', name], text=True).strip(), expected)
        conflict = pairs + lookup + 'active=A.yaml; uci_get_age_secret_keys A.yaml A.yaml.yaml'
        self.assertNotEqual(subprocess.run(['sh', '-c', conflict], capture_output=True).returncode, 0)
        self.assertEqual(subprocess.check_output(['sh', '-c', conflict.replace('active=A.yaml;', 'active=A.yaml.yaml;')]),
                         b'one\n')
        pending = pairs.replace('uci() {', '''uci() {
  echo "openclash.sub=config_subscribe"
  echo "openclash.sub.name='A'"''') + lookup + 'uci_get_age_secret_keys A.yaml A.yaml.yaml'
        self.assertNotEqual(subprocess.run(['sh', '-c', pending], capture_output=True).returncode, 0)
        model = (APP / 'luasrc/model/cbi/openclash/config-subscribe-edit.lua').read_text()
        lua(HTTP + r"""
local function isfile() return false end
local function dir() return {} end
local entry={['.name']='key',name='A.b.yaml',secret='test',algo='pq'}
local function basename(n) return n end
local openclash='openclash'
local uci={get=function() return 'A.b' end,foreach=function(_,_,kind,fn)
    if kind=='config_age_secret' then fn(entry) end
    if kind=='config_subscribe' then
        for _,n in ipairs({'A','A.yaml'}) do
            if fn({['.name']=n,name=n,address=n})==false then break end
        end
    end
end,get_list=function() end,set=function(_,_,id,k,v) assert(id=='key'); entry[k]=v end}
local m={uci=uci}
local age_values={}
""" + function('age_config_name', LIB) + function('get_age_keys', LIB) + """
local fs={age_config_name=age_config_name,get_age_keys=get_age_keys}
""" + function('age_field', model) + function('action_get_subscribe_data') + """
local field={}
age_field(field,'secret')
form.filename='A.b'
action_get_subscribe_data()
assert(result.config_age_secret=='test' and result.config_age_algo=='pq')
assert(field:cfgvalue('sub')=='test')
field:write('sub','new')
assert(entry.secret=='test' and age_values.secret=='new')
entry.hidden='true'
action_get_subscribe_data()
assert(result.config_age_hidden and not result.config_age_secret and field:cfgvalue('sub')=='')
assert(entry.secret=='test')
fs.config_subscribe_schedule=function() return {} end
form.filename,form.config_file='A.yaml','/etc/openclash/config/A.yaml.yaml'
action_get_subscribe_data()
assert(result.address=='A.yaml')
form.filename,form.config_file='A','A.yml'
action_get_subscribe_data()
assert(result.address=='A')
form.config_file='A.yaml'
action_get_subscribe_data()
assert(result.address=='A')
""")

    def test_age_ref_identity(self):
        lua(r'''
local function basename(n) return n:match('[^/]+$') end
local function isfile(p)
    if p=='/etc/openclash/config/A.yaml.yaml' then return sibling end
    return p=='/etc/openclash/config/A.yaml' and parent
end
local names,changed,files,subscription,manual
local function dir() return files or {} end
local uci={
    get_all=function(_,_,id) return {secret=id} end,
    add=function() return 'copy' end,
    tset=function(_,_,id,entry) changed[id]=entry; return true end,
    foreach=function(_,_,kind,cb)
        if kind=='config_age_secret' then
            for _,name in ipairs(names) do cb({['.name']=name,name=name,secret=name}) end
        elseif kind=='config_subscribe' and subscription then
            cb({['.name']=kind,name=subscription})
        elseif kind=='subscribe_info' and manual then
            cb({['.name']=kind,name=manual})
        end
    end,
    delete=function(_,_,id) changed[id]=true; return true end,
    set=function(_,_,id,_,v) changed[id]=v; return true end
}
''' + ''.join(function(n, LIB) for n in ('filename','age_config_name','get_age_keys','IsYamlExt','config_refs','detached_config_history')) + r'''
names={'A','A.yaml'}
for _,file in ipairs({'A.YML','A.yaml'}) do
    changed={}
    assert(config_refs(file,nil,uci) and changed.A and not changed['A.yaml'])
    changed={}
    assert(config_refs(file,'B.yaml',uci) and changed.A=='B' and not changed['A.yaml'])
end
names={'A.yml','A.yaml'}
for _,file in ipairs(names) do
    local key=get_age_keys('A',uci,file)
    assert(key.secret==file and key.separate)
    changed={}
    assert(config_refs(file,nil,uci) and changed[file] and not next(changed,file))
end
changed={}
assert(config_refs('A.yml','A.YML',uci) and changed['A.yml']=='A.YML' and not changed['A.yaml'])
files,changed={'A.yaml'},{}
assert(not config_refs('A.yml','A.yaml',uci) and not next(changed))
assert(not detached_config_history('A.yml'))
subscription,manual='A','A'
for _,target in ipairs({'','B.yml'}) do
    files,changed={'A.yaml'},{}
    assert(config_refs('A.yml',target,uci))
    assert(changed['A.yml'] and not changed.config_subscribe and not changed.subscribe_info)
end
files,changed={},{}
assert(config_refs('A.yaml','B.yaml',uci) and changed.config_subscribe=='B' and changed.subscribe_info=='B')
names,files,changed={'A'},{'A.yml'},{}
assert(config_refs('A.yaml','A.yml',uci))
files,changed={},{}
assert(config_refs('A.yml',nil,uci) and not next(changed))
assert(config_refs('A.yml','B.yml',uci) and changed.copy.name=='B' and not changed.A)
assert(not changed.config_subscribe and not changed.subscribe_info)
subscription=nil
for _,target in ipairs({'','B.yml'}) do
    files,changed={},{}
    assert(config_refs('A.yml',target,uci))
    assert(not changed.config_subscribe and changed.subscribe_info==(target=='' and true or 'B'))
end
manual=nil
names,files,changed={'A','B'},{'B.yaml'},{}
assert(not config_refs('A.yml','B.yml',uci) and not next(changed))
names,files,changed={'A'},{'A.yaml'},{}
assert(config_refs('A.yml',nil,uci) and not next(changed))
assert(config_refs('A.yml','B.yml',uci) and not changed.A)
assert(changed.copy.name=='B' and changed.copy.secret=='A')
names,files,changed={'A.yaml'},{'A.yaml','A.yml'},{}
assert(get_age_keys('A',uci,'A.yaml').separate)
local other=get_age_keys('A',uci,'A.yml')
assert(other.separate and other.name=='A.yml' and not other.secret)
files={'A.yaml'}
assert(config_refs('A.yml','B.yml',uci) and not next(changed))
files,changed={'A.yml'},{}
assert(config_refs('A.yaml',nil,uci) and changed['A.yaml'])
changed={}
assert(config_refs('A.yaml','B.yaml',uci) and changed['A.yaml'] and not changed.copy)
names={}
local created=get_age_keys('A',uci,'A.yaml')
assert(created.separate and created.name=='A.yaml' and not created.secret)
names,files={'A.YAML'},{'A.YAML'}
assert(get_age_keys('A',uci,'A.YAML').secret=='A.YAML')
assert(not get_age_keys('A',uci).secret and get_age_keys('A',uci).separate)
names,files={'A.yml'},{'A.yml'}
assert(not get_age_keys('A',uci,'A.yaml').secret)
assert(get_age_keys('A',uci,'A.yml').secret=='A.yml')
assert(not get_age_keys('A',uci).secret and get_age_keys('A',uci).separate)
names={'A.yaml'}
assert(not get_age_keys('A',uci,'A.yml').secret)
assert(get_age_keys('A',uci).secret=='A.yaml')
subscription='A'
for _,target in ipairs({'','B.yml','A.yaml'}) do
    files,changed={},{}
    assert(config_refs('A.yml',target,uci)==(target~='A.yaml'))
    assert(not next(changed))
end
-- The first download has not happened yet. Its key is already reserved.
assert(select(2,get_age_keys('A.yaml',uci,'A.yaml.yaml')))
names,parent={'A.yaml','A.yml'},true
local _,err=get_age_keys('A.yaml',uci,'A.yaml.yaml')
assert(err and get_age_keys('A',uci,'A.yaml').secret=='A.yaml')
assert(select(2,get_age_keys('A.yaml',uci)))
names={'A','A.yaml'}
assert(get_age_keys('A.yaml',uci,'A.yaml.yaml').secret=='A.yaml')
subscription=nil
names,sibling,changed={'A.yaml'},true,{}
assert(config_refs('A.yaml',nil,uci) and not next(changed))
assert(get_age_keys('A.yaml',uci,'A.yaml.yaml').secret=='A.yaml')
sibling,files=false,{'A.yaml'}
for _,target in ipairs({'','B.yaml'}) do
    changed={}
    assert(config_refs('A.yaml.yaml',target,uci) and changed['A.yaml'])
end
names,files,changed={'oixCloud'},{'oixCloud.yaml'},{}
assert(config_refs('oixCloud - smart.yaml','oixCloud.yaml',uci) and not next(changed))
''')

    def test_subscription_public_header(self):
        scripts = APP / 'root/usr/share/openclash'
        source = (scripts / 'openclash.sh').read_text()
        curl = (scripts / 'openclash_curl.sh').read_text()
        lookup = source[source.index('   SECRET_KEY=$(uci_get_age_secret_keys'):source.index('   if [ "$udp"')]
        call = next(line for line in source.splitlines() if line.startswith('DOWNLOAD_FILE_CURL '))
        helper = curl[curl.index('DOWNLOAD_FAILURE_OUTPUT()'):curl.index('\n}',curl.index('DOWNLOAD_FILE_CURL()'))+2]
        with tempfile.TemporaryDirectory() as work:
            cmd = r'''
name=demo
DOWNLOAD_URL='https://example.invalid'
CFG_FILE=download
CONFIG_FILE=config
uci_get_age_secret_keys() { echo private; }
uci_age_key_lookup() { [ "$1" = public ] && echo age1test; }
GET_ETAG_BY_PATH() { :; }
curl() { printf '%s\n' "$@" > args; printf '\n503'; }
sleep() { :; }
LOG_OUT() { :; }
''' + helper.replace('/tmp/', './') + '\n' + lookup + call + r'''
test "$SECRET_KEY" = private || exit 1
grep -Fxq 'X-Age-Public-Key: age1test' args || exit 1
! grep -q private args || exit 1
DOWNLOAD_FILE_CURL "$DOWNLOAD_URL" "$CFG_FILE" "$CONFIG_FILE" "" "$SECRET_KEY" && exit 1
! grep -q private args
'''
            subprocess.run(['sh'], input=cmd, cwd=work, text=True, check=True)

    def test_create_with_age(self):
        lua(HTTP + r'''
local files,keys={},nil
local uci={}
local function create_new_file(path)
    if files[path] then return false end
    files[path]=true
    return true
end
local function requested_age_keys() return {secret='test'} end
local fs={with_config_lock=function(cb) return cb() end,
    unlink=function(path) files[path]=nil end,
    get_age_keys=function() return {} end,
    change_age_keys=function(_,name,proposed)
        assert(name=='item')
        if form.fail then return false end
        keys=proposed
        return true
    end}
''' + function('age_config_name',LIB) + function('IsYamlExt',LIB) + '''
fs.age_config_name,fs.IsYamlExt=age_config_name,IsYamlExt
''' + function('action_add_age_config') + '''
local path='/etc/openclash/config/item.YML'
form={create='1',name='item.YML',fail=true}
action_add_age_config()
assert(result.status=='error' and not files[path] and not keys)
form.fail=nil
action_add_age_config()
assert(result.status=='success' and files[path] and keys.secret=='test')
action_add_age_config()
assert(result.status=='error' and files[path])
keys=nil
form={name='other',config_file=path}
action_add_age_config()
assert(result.status=='error' and not keys)
''')

    def test_upload_completeness_and_permissions(self):
        model = (APP / 'luasrc/model/cbi/openclash/config-subscribe-edit.lua').read_text()
        fixtures = HTTP + r'''
local handler,content,eof,mode,link
local chunks={}
local function stream_chunk(data) chunks[#chunks+1]=data end
HTTP.header=function() end
local fault,stored,pending,locked
local function uci_get_config() return '0' end
local uci={
    foreach=function(_,_,_,cb)
        assert(locked)
        if fault=='read' then return nil,'read failed' end
        if fault=='hidden' then cb({name='sample',['.name']='visible'}) end
        if stored then cb(stored) end
    end,
    changes=function()
        assert(locked)
        if fault=='changes' then error('read failed') end
        if fault=='form' then return {{'set','subscription','address','test'}} end
        return fault=='pending' and {'other'} or {}
    end,
    get=function() return 'sample' end,
    delete=function() return fault~='delete' end,
    add=function() if fault~='add' then return 'keys' end end,
    set=function(_,_,id,key,value)
        pending=pending or {['.name']=id, name=stored and stored.name}
        pending[key]=value
        return fault~='write'
    end,
    revert=function() pending=nil; if fault=='revert' then error('rpc failed') end end,
    commit=function()
        if fault=='commit' or fault=='revert' then return false end
        stored,pending=pending,nil
        return true
    end
}
local function basename(path) return path:match('[^/]+$') end
HTTP.setfilehandler=function(cb) handler=cb end
HTTP.formvalue=function(key,query)
    if query then return form[key] end
    handler({file='sample.yaml'},content,eof)
end
local UTIL={shellquote=function(x) return "'"..x:gsub("'","'\\''").."'" end}
local SYS={exec=function(cmd)
    local f=assert(io.popen(cmd))
    local path=f:read('*a')
    f:close()
    return path
end, call=function(cmd) return os.execute(cmd) end}
local nixio={fs={mkdir=function(dir) assert(os.execute('mkdir -p '..dir)==0) end,
    readlink=function() return link end,realpath=function(p) return link or p end}}
local fs={stat=function(path,key)
    local f=io.open(path)
    if not f then return end
    local size=f:seek('end')
    f:close()
    if key=='size' then return size end
    return {uid=0,gid=0,type='regular',modestr='rwxr-x---',size=size}
end, filesize=tostring, chmod=function(_,m) mode=m; return true end, unlink=os.remove}
fs.access=fs.stat
fs.link=function(x,y) return fault~='link' and os.execute('ln '..x..' '..y)==0 end
nixio.open=function()
    assert(not locked)
    return {lock=function() locked=true; return true end, close=function() locked=false end}
end
local function read(path)
    local f=assert(io.open(path or 'router/config/sample.yaml'))
    local bytes=f:read('*a')
    f:close()
    return bytes
end
''' + UPLOAD + ''.join(function(n, LIB) for n in ('age_config_name', 'get_age_keys', 'filename', 'is_age_encrypted', 'meta_core_path', 'age_command',
    'encrypt_config_edit', 'prepare_config_upload', 'commit_config_change')) + r'''
fs.filename,fs.get_age_keys,fs.age_config_name=filename,get_age_keys,age_config_name
fs.prepare_config_upload,fs.commit_config_change=prepare_config_upload,commit_config_change
''' + function('prepare_config_edit', LIB) + function('IsYamlExt', LIB) + r'''
fs.prepare_config_edit,fs.IsYamlExt=prepare_config_edit,IsYamlExt
function validate_config_file(name,stage)
    assert(name=='router/config/sample.yaml' and stage~=name)
    return not fault, 'invalid'
end
function dir(path)
    local files={}
    local entries=assert(io.popen('ls -1 '..path))
    for name in entries:lines() do files[#files+1]=name end
    entries:close()
    return files
end
''' + ''.join(function(n, LIB) for n in ('install_file','change_age_keys','validate_age_keys')) + r'''
fs.install_file,fs.change_age_keys,fs.validate_age_keys=install_file,change_age_keys,validate_age_keys
fs.is_safe_filename=is_safe_filename
local age_values,openclash,sid,m={},'openclash','subscription',{uci=uci}
''' + function('save_subscription', model) + r'''
function age_public_key(key) if key=='test' or key=='next' then return 'age-'..key end end
local run=SYS.call
SYS.call=function(cmd)
    if cmd:find('age encrypt',1,true) then
        local src,dst=cmd:match("age encrypt 'age%-test' '([^']+)' '([^']+)'")
        assert(src and dst)
        return run("(echo '-----BEGIN AGE ENCRYPTED FILE-----'; cat "..src..") > "..dst)
    end
    return run(cmd:gsub('ruby %-ryaml %-rYAML ', 'ruby -ryaml -rYAML -r./decrypt '))
end
local fake=assert(io.open('decrypt.rb','w'))
fake:write([[
def YAML.decrypt_content_with_secret(key, text)
  raise unless key == 'test'
  text.lines.drop(1).join
end
]])
fake:close()
''' + ''.join(function(n) for n in ('receive_config', 'requested_age_keys',
            'action_upload_config', 'action_config_file_save', 'action_add_age_config', 'action_config_file_read'))
        fixtures = fixtures.replace('/usr/share/openclash', "'" + str(APP / 'root/usr/share/openclash') + "'")
        lua(fixtures.replace('/etc/openclash/', 'router/') + r'''
local original='proxies: [{name: 2024-01-02, type: direct}]'
content,eof=original,true
action_upload_config()
assert(result.status=='success' and read()==original)
for _,bad in ipairs({'', 'error: html', 'proxies: [', 'proxies: []\n---\nbroken: [',
    'proxies: []\n---\nmode: direct','proxies: bad','proxies: [bad]','proxy-providers: []',
    'proxies: [{name: demo}]','proxy-groups: bad','proxy-groups: [{type: select}]',
    'proxy-providers: {one: {}}','proxy-providers: {one: bad}', '-----BEGIN AGE ENCRYPTED FILE-----\nmode: direct'}) do
    content=bad
    action_upload_config()
    assert(result.status=='error' and read()==original)
end
content,eof='mode: direct',false
action_upload_config()
assert(result.status=='error' and read()==original)
eof,link=true,'elsewhere/sample.yaml'
action_upload_config()
assert(result.status=='error' and read()==original)
link=nil
form.age_secret,form.age_public,form.age_algo='test','age-test','pq'
for _,why in ipairs({'read','changes','pending','link','add','write','commit','revert'}) do
    fault=why
    action_upload_config()
    assert(result.status=='error' and read()==original and not stored and not pending and not locked,why)
end
fault=nil
form.age_public='wrong'
action_upload_config()
assert(result.status=='error' and read()==original and not stored)
form.age_public=nil
action_upload_config()
local encrypted='-----BEGIN AGE ENCRYPTED FILE-----\n'..content
assert(result.status=='success' and read()==encrypted and stored.secret=='test' and stored.algo=='pq')
local previous=stored
content='error: unavailable'
action_upload_config()
assert(result.status=='error' and read()==encrypted and stored==previous)
content='proxy-providers: {test: {type: http}}'
fault='commit'
action_upload_config()
assert(result.status=='error' and read()==encrypted and stored==previous and not pending)
fault,form.age_secret=nil,nil
stored.name,stored.hidden,fault='sample.yaml','true','hidden'
action_upload_config()
assert(result.status=='error' and read()==encrypted and stored==previous)
stored.hidden,fault=nil,nil
action_upload_config()
assert(result.status=='success' and read()=='-----BEGIN AGE ENCRYPTED FILE-----\n'..content and stored==previous)
content='-----BEGIN AGE ENCRYPTED FILE-----\nproxies: [bad]'
action_upload_config()
assert(result.status=='error' and not locked)
content='-----BEGIN AGE ENCRYPTED FILE-----\nproxies: [ &n {name: test, type: direct}, *n ]'
action_upload_config()
assert(result.status=='success' and read()==content and not locked)
content='# -----BEGIN AGE ENCRYPTED FILE-----\nmode: direct'
action_upload_config()
assert(result.status=='success' and read()=='-----BEGIN AGE ENCRYPTED FILE-----\n'..content)
form.config_file='router/config/sample.yaml'
action_config_file_save()
assert(result.status=='success' and read()=='-----BEGIN AGE ENCRYPTED FILE-----\n'..content and mode=='rwxr-x---')
local before,edited=read(),content
fault,content='invalid','invalid'
action_config_file_save()
assert(result.status=='error' and not locked and read()==before)
fault=nil
HTTP.formvalue=function(key) return form[key] end
form.name='sample'
fs.is_age_encrypted=is_age_encrypted
nixio.fs.readfile=read
function age_decrypt(key,bytes)
    if key=='test' and not bytes:find('NEXT:',1,true) then return bytes:match('^[^\n]+\n(.*)$') end
    if key=='next' then return bytes:match('^[^\n]+\nNEXT:(.*)$') end
end
fs.age_decrypt=age_decrypt
function age_encrypt(public,bytes)
    assert(public=='age-next')
    return '-----BEGIN AGE ENCRYPTED FILE-----\nNEXT:'..bytes
end
local function reopen(path, expected)
    chunks,result,form.config_file={},nil,path
    action_config_file_read()
    assert(not locked)
    if expected then assert(not result and table.concat(chunks)==expected)
    else assert(result.code==500 and #chunks==0) end
end
local source=form.config_file
reopen(source,edited)
stored.hidden='true'
reopen(source,nil)
stored.hidden,stored.secret=nil,'wrong'
reopen(source,nil)
stored.secret='test'
local f=assert(io.open(source,'wb'))
assert(f:write(encrypted)); f:close()
local runtime='router/sample.yaml'
local f=assert(io.open(runtime,'wb'))
assert(f:write(encrypted)); f:close()
reopen(runtime,'mode: direct')
form.config_file=source
local function read_runtime()
    local f=assert(io.open(runtime,'rb')); local result=f:read('*a'); f:close(); return result
end
for _,why in ipairs({'commit','delete','link'}) do
    fault=why
    action_add_age_config()
    assert(result.status=='error' and stored==previous and not locked and read()==encrypted and read_runtime()==encrypted,why)
end
fault=nil
action_add_age_config()
assert(result.status=='success' and not stored and not locked and read()=='mode: direct' and read_runtime()=='mode: direct')
local large=string.rep('x',131073)
local file=assert(io.open(source,'wb'))
assert(file:write(large)); file:close()
reopen(source,large)
assert(#chunks==3)
local function write(p,v)
    local f=assert(io.open(p,'wb')); assert(f:write(v)); assert(f:close())
end
stored={name='sample.yaml',secret='test',public='age-test',['.name']='key'}
write(source,encrypted)
write(runtime,encrypted)
age_values={secret='next',public='age-next'}
for _,why in ipairs({'link','write','pending','commit'}) do
    fault=why
    assert(not with_config_lock(save_subscription) and not locked and not pending)
    assert(stored.secret=='test' and read(source)==encrypted and read_runtime()==encrypted)
end
fault='form'
assert(with_config_lock(save_subscription) and stored.secret=='next' and stored.name=='sample')
assert(age_decrypt('next',read(source))=='mode: direct' and read(source)==read_runtime())
age_values={secret='',public=''}
write(runtime,encrypted)
local before=read(source)
assert(not with_config_lock(save_subscription))
assert(stored.secret=='next' and read(source)==before and read_runtime()==encrypted)
write(runtime,before)
assert(with_config_lock(save_subscription) and not stored and read(source)=='mode: direct' and read_runtime()=='mode: direct')
assert(SYS.exec("find router -name '.openclash-upload.*'")=='')
''')


if __name__ == '__main__':
    unittest.main()
