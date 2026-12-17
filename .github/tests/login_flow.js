// Exercise the actual login handlers with a deterministic clock and no network.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const dir = __dirname + '/../../luci-app-openclash/root/www/luci-static/resources/openclash/js/';
const read = name => fs.readFileSync(dir + name + '.js', 'utf8');

function fixture() {
    let now = 0;
    const timers = new Set(), requests = [], messages = [];
    const later = (fn, ms, repeat) => {
        const t = {fn, at: now + ms, repeat};
        timers.add(t);
        return t;
    };
    const text = {textContent: 'Sign in'};
    const button = {dataset: {}, querySelector: s => s.startsWith('span') ? text : null};
    const ctx = {
        ocOixBoot: {}, document: {addEventListener() {}, querySelectorAll: () => [button]},
        location: {}, open: () => ({location: {replace() {}}, close() { this.closed = true; }}),
        BroadcastChannel: class { close() { this.closed = true; } },
        Date: {now: () => now},
        setTimeout: (fn, ms) => later(fn, ms), setInterval: (fn, ms) => later(fn, ms, ms),
        clearTimeout: t => timers.delete(t), clearInterval: t => timers.delete(t),
        XHR: {get(url, args, cb) { requests.push(cb); }},
        XMLHttpRequest: class {
            open() {} setRequestHeader() {}
            send() { ctx.xhr = this; this.status = 200; this.responseText = ''; }
        }
    };
    ctx.window = ctx;
    const common = read('common');
    vm.runInNewContext(common.slice(common.indexOf('function ocSetBtnLoading('),
        common.indexOf('\n}', common.indexOf('function ocSetBtnBusy(')) + 2) + '\n' + read('oix_login'), ctx);
    ctx.OixMsg = {clearAll() {}, hide() {}, show(msg, level) { messages.push({msg, level}); }};
    const login = ctx.OixCloud;
    for (const name of ['clearAccountInfo', 'loadAccountInfo', 'showLoggedIn', 'startPolling',
                        'stopPolling', 'showLoggedOut', 'pollAccountUntilReady']) login[name] = () => {};
    return {login, button, requests, messages, timers, ctx,
        tick(ms) {
            const end = now + ms;
            for (;;) {
                const next = [...timers].sort((a,b) => a.at - b.at)[0];
                if (!next || next.at > end) break;
                now = next.at;
                if (next.repeat) next.at += next.repeat; else timers.delete(next);
                next.fn();
            }
            now = end;
        },
        google(state) {
            login.googleLogin();
            requests.shift()({status: 200}, {state, url: 'https://example.org'});
            return login.googleChannel;
        },
        line(stage, more) {
            ctx.xhr.responseText += JSON.stringify({stage, ...more}) + '\n';
            ctx.xhr.onprogress();
        }
    };
}

{
    const {login, ctx, requests} = fixture();
    const fields = {};
    ctx.document.getElementById = id => fields[id] ||= {};
    login.origCheckinInterval = '12';
    login.origCheckinMultiple = '2';
    fields['oix-show-info-page'] = {checked: true};
    login.clearForm();
    assert.equal(fields['oix-show-info-page'].checked, false);
    login.saveCheckin();
    assert.equal(requests.length, 0);
    fields['oix-checkin-interval'].value = '12';
    fields['oix-checkin-multiple'].value = '2';
    login.saveCheckin();
    assert.equal(requests.length, 1);
    login.accountSession++;
    login.clearForm();
    requests.shift()({status: 200}, {status: 'success'});
    assert.equal(login.origCheckinInterval, '1');
    assert.equal(login.origCheckinMultiple, '1');
}

{
    const f = fixture(), codes = [];
    f.login.streamLogin = data => codes.push(data.google_code);
    const old = f.google('first');
    f.login.googlePopup.closed = true;
    f.tick(1000);
    assert.equal(f.button.disabled, false);
    const current = f.google('second');
    old.onmessage({data: {state: 'first', code: 'stale'}});
    assert.equal(f.button.disabled, true);
    // A browser can detach the window before its callback reaches the router.
    f.login.googlePopup.closed = true;
    f.tick(1000);
    for (const state of ['wrong', 'second', 'second']) current.onmessage({data: {state, code: 'ok'}});
    assert.deepEqual(codes, ['ok']);
    assert.equal(f.timers.size, 0);
}
for (const closed of [true, false]) {
    const f = fixture(), channel = f.google('attempt');
    f.login.googlePopup.closed = closed;
    f.tick(600000);
    assert.equal(channel.closed, true);
    assert.equal(f.button.disabled, false);
    assert.equal(f.messages.at(-1).level, closed ? 'info' : 'error');
    assert.equal(f.timers.size, 0);
}

// A new login has committed its token by downloading_config, but not its profile.
for (const login of [{email: 'demo'}, {token: 'mock'}, {google_code: 'mock'}]) {
    for (const event of ['onload', 'onerror', 'silent']) {
        const f = fixture();
        f.login.streamLogin(login, [f.button]);
        f.line('logging_in');
        f.line('downloading_config');
        if (event === 'silent') f.tick(11000); else f.ctx.xhr[event]();
        assert.equal(f.requests.length, 1);
        f.requests.shift()({status: 200}, {result: {}});
        if (event === 'silent') f.tick(180000);
        assert.equal(f.login.loggedIn, true);
        assert.equal(f.button.disabled, false);
        assert.equal(f.messages.at(-1).level, 'info');
        assert.match(f.messages.at(-1).msg, /Signed in/);
        assert.doesNotMatch(f.messages.at(-1).msg, /Configuration saved|nodes are reachable/);
        assert.equal(f.timers.size, 0);
    }
}
for (const [data, stage] of [[{token: 'mock'}, 'logging_in'], [{refresh: '1'}, 'downloading_config']]) {
    const f = fixture();
    f.login.streamLogin(data, [f.button]);
    f.line(stage);
    f.ctx.xhr.onerror();
    assert.equal(f.requests.length, 0);
    assert.equal(f.messages.at(-1).level, 'error');
}
for (const response of ['auth', 'late']) {
    const f = fixture();
    f.login.streamLogin({token: 'mock'}, [f.button]);
    f.line('downloading_config');
    f.tick(11000);
    const cb = f.requests.shift();
    if (response === 'late') f.line('done', {result: 200, warning: 'late warning'});
    else f.ctx.xhr.onerror();
    cb({status: 200}, {code: 'auth'});
    assert.equal(f.messages.length, 1);
    if (response === 'late') assert.equal(f.messages[0].msg, 'late warning');
    else assert.equal(f.login.loggedIn, false);
    assert.equal(f.timers.size, 0);
}

// An account refresh while the confirmation dialog is open must preserve only valid choices.
for (const scenario of ['same', 'paused', 'removed', 'unsupported', 'team-token', 'switched']) {
    const {login, ctx, button} = fixture();
    let confirm, sent;
    const el = {classList: {toggle() {}}};
    const select = {...el, options: [], add(o) { this.options.push(o); },
        get selectedIndex() { return this.options.findIndex(o => o.value === this.value); }};
    ctx.document.getElementById = id => id === 'oix-connection-plan' ? select : el;
    ctx.Option = function(text, value) { this.value = value; };
    ctx.ocConfirm = () => ({then(fn) { confirm = fn; }});
    login.streamLogin = data => { sent = data.connection_plan; };
    login.loggedIn = true;
    const account = {team_supported: true, teams: [{team_member_id: 7, status: 'active'}]};
    login.renderAccountInfo(account);
    select.value = '7';
    login.switchPlan(button);
    if (scenario === 'paused') account.teams[0].status = 'paused';
    if (scenario === 'removed') account.teams = [];
    if (scenario === 'unsupported') account.team_supported = false;
    if (scenario === 'team-token') account.team_token = true;
    if (scenario === 'switched') account.selected_team_member_id = '8';
    login.renderAccountInfo(account);
    confirm(true);
    assert.equal(sent, scenario === 'same' ? '7' : undefined, scenario);
}

function switching(plan = '7', stage = 'restarting') {
    const f = fixture();
    f.login.streamLogin({refresh: '1', connection_plan: plan}, [f.button]);
    f.line(stage);
    return f;
}
for (const event of ['onload', 'onerror']) {
    const f = switching('7', 'downloading_config');
    f.ctx.xhr[event]();
    assert.equal(f.requests.length, 0);
    assert.equal(f.messages.at(-1).level, 'error');
    assert.equal(f.button.disabled, false);
}
const active = {selected_team_member_id: '7', teams: [{team_member_id: 7, status: 'active'}]};
for (const [plan, result, expected] of [
    ['7', active, 'info'], ['personal', {selected_team_member_id: ''}, 'info'],
    ['personal', {}, 'error'], ['personal', active, 'error'],
    ['7', {...active, selected_team_member_id: '4'}, 'error'],
    ['7', {...active, team_token: true}, 'error'],
    ['7', {...active, teams: [{team_member_id: 7, status: 'paused'}]}, 'error']
]) {
    const f = switching(plan, 'checking_connection');
    f.ctx.xhr.onerror();
    f.requests.shift()({status: 200}, {result});
    f.tick(181000);
    assert.equal(f.messages.at(-1).level, expected);
    assert.doesNotMatch(f.messages.at(-1).msg, /nodes are reachable/);
    assert.equal(f.button.disabled, false);
    assert.equal(f.timers.size, 0);
}
for (const stage of ['done', 'error']) {
    const f = switching('7', 'loading');
    f.tick(12000);
    const late = f.requests.shift();
    f.line(stage, {result: stage === 'done' ? 200 : 'failed'});
    late({status: 200}, {result: active});
    assert.equal(f.messages.length, 1);
    assert.equal(f.messages[0].level, stage === 'done' ? 'success' : 'error');
    assert.equal(f.timers.size, 0);
}
// Node loading can legitimately be silent for two minutes. A cached
// account response must not override a later activation warning or error.
for (const stage of ['done', 'error']) {
    const f = switching('7', 'loading');
    f.tick(12000);
    f.requests.shift()({status: 200}, {result: active});
    f.tick(107000);
    assert.equal(f.messages.length, 0);
    f.line(stage, {result: stage === 'done' ? 200 : 'storage', warning: 'activation warning'});
    assert.match(f.messages.at(-1).msg, stage === 'done' ? /activation warning/ : /storage/);
    assert.equal(f.timers.size, 0);
}
for (const eof of [false, true]) {
    const f = switching();
    f.tick(12000);
    f.requests.shift()({status: 200}, {result: active});
    if (eof) f.ctx.xhr.onload(); else f.tick(180000);
    assert.equal(f.messages.at(-1).level, 'info');
    assert.equal(f.button.disabled, false);
    assert.equal(f.timers.size, 0);
}
for (const changed of [false, true]) {
    const f = switching();
    f.ctx.xhr.onerror();
    if (changed) f.login.accountSession++;
    f.tick(181000);
    f.requests.shift()({status: 200}, {result: active});
    assert.equal(f.messages.length, changed ? 0 : 1);
    if (!changed) assert.equal(f.messages[0].level, 'error');
    assert.equal(f.button.disabled, false);
    assert.equal(f.timers.size, 0);
}
console.log('Google callbacks and streamed plan changes passed');
