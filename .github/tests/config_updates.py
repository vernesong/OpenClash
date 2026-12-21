"""Run the managed subscription check with simulated LuCI child processes."""
import shutil
import subprocess
import unittest
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / 'luci-app-openclash'
CONTROLLER = (APP / 'luasrc/controller/openclash.lua').read_text()


def function(name):
    start = CONTROLLER.index('function ' + name + '(')
    return CONTROLLER[start:CONTROLLER.index('\nend\n', start)] + '\nend\n'


def lua(code):
    subprocess.run([shutil.which('luajit') or 'lua5.1', '-'], input=code, text=True, check=True)


class ConfigUpdates(unittest.TestCase):
    def test_managed_subscription_core_validation(self):
        lua(r'''
local function ok() return true end
local oix_progress, oix_same_plan, oix_commit_account = ok, ok, ok
local function oix_quote(s) return "'" .. s .. "'" end
local meta_core_path = '/etc/openclash/core/clash_meta'
local tmp = '/etc/openclash/config/.oixCloud.TEST'
local saved, removed, warned, elapsed, killed, scenario
local uci = {set=ok, add=ok, foreach=ok}
local fs = {access=function() return scenario~='no-db' end, oix_cli=function() return {} end,
    chmod=ok, migrate_config=ok, rename_config_history=ok, append_log=function() warned=true end,
    rename=function(path) saved=path; return true end,
    unlink=function(path) if path==tmp then removed=true end end}
local SYS = {exec=function(cmd)
    if cmd:match('^mktemp ') then return tmp end
    if cmd:match('^ruby ') then return 'OK\n:0' end
    return 'mock key'
end}
local nixio = {
    fork=function() assert(scenario~='no-db'); if scenario~='fork-error' then return 42 end end,
    nanosleep=function(s,ns)
        if elapsed==0 and scenario=='slow' then
            elapsed=ns/2
            return false,0,ns/2  -- interrupted sleep, half the interval remains
        end
        elapsed=elapsed+s*1000000000+ns
        return true
    end,
    kill=function(pid,sig) assert(pid==42 and sig==9 and elapsed==30000000000); killed=true; return true end,
    waitpid=function(pid,mode)
        assert(pid==42)
        if killed then
            assert(not mode)
            if scenario=='race' then return pid,'exited',1 end
            return pid,'signaled',9
        end
        assert(mode=='nohang')
        if scenario=='slow' or scenario=='race' then return false end
        if scenario=='killed' then return pid,'signaled',9 end
        if scenario=='terminated' then return pid,'signaled',15 end
        if scenario=='wait-error' then return nil end
        if type(scenario)=='number' then return pid,'exited',scenario end
        return pid,'exited',0
    end}
''' + function('oix_test_config') + function('prepare_oix_sub') + r'''
local function check(case,seat)
    scenario,saved,removed,warned,elapsed,killed=case,nil,false,false,0,false
    return prepare_oix_sub('dummy',true,seat,seat)
end
for _,seat in ipairs({'','37'}) do
    for _,case in ipairs({'valid','no-db'}) do
        assert(check(case,seat).activate and saved==tmp and not removed and not warned and not killed)
    end
    -- A process that exits by itself never owns the timeout decision.
    for _,case in ipairs({1,124,137,143,'killed','terminated','fork-error','wait-error','race'}) do
        local bad=check(case,seat)
        assert(bad.error and bad.error:find('failed core validation') and removed and not saved and not warned)
        assert(killed==(case=='race'))
    end
    assert(check('slow',seat).activate and killed and saved==tmp and warned)
end

-- Capture the child arguments without launching a process or changing the test environment.
local env, args = {}, nil
nixio.fork=function() return 0 end
nixio.open=function() return {close=ok} end
nixio.dup=ok
nixio.setenv=function(k,v) env[k]=v; return true end
nixio.exec=function(...) args={...}; error('exec',0) end
for _,seat in ipairs({'','37'}) do
    local success,err=pcall(check,'valid',seat)
    assert(not success and err=='exec')
    assert(env.OIX_TOKEN=='dummy' and env.OIX_TEAM_MEMBER_ID==seat and env.OIX_CLIENT=='openclash')
    assert(table.concat(args,'|')==meta_core_path..'|-t|-d|/etc/openclash|-f|'..tmp..'|-age-secret-key|mock key')
end
''')


if __name__ == '__main__':
    unittest.main()
