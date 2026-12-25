const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const base = '../luci-app-openclash/root/www/luci-static/resources/openclash/js/';
const load = file => fs.readFileSync(require('node:path').join(__dirname, base, file), 'utf8')
    .replace(/<%=[\s\S]*?%>/g, '/update_config').replace(/<%:([\s\S]*?)%>/g, '$1');
const helper = load('common.js').split('function ocUpdateConfigRow(btn) {')[1].split('\nocInitTheme();')[0];
const requests = [], errors = [];
let allowed = true, reloads = 0, responseOK = true, credentialsValid = true, authFailure = false;
const context = vm.createContext({
    ApiCredentialManager: {
        isValid: () => credentialsValid,
        isAuthFailure: () => authFailure,
    },
    XHR: {get: (url, params, done) => {
        requests.push({...params});
        done({status: 200}, {status: responseOK ? 'success' : 'error'});
    }},
    location: {reload: () => reloads++},
    ocToast: (message, type) => errors.push([message, type]),
    setTimeout: callback => callback(),
});
context.window = context;
context.confirm = () => allowed;
vm.runInContext('function ocUpdateConfigRow(btn) {' + helper, context);
vm.runInContext(load('config_actions.js'), context);

const row = () => ({ value: 'update', type: 'select-one', dataset: {
    file: 'example.yaml', noRestart: '1', confirmOverwrite: '1', reloadAfterUpdate: '1'
}});
allowed = false;
context.configRowAction(row(), 'action');
assert.equal(requests.length, 0);
allowed = true;
context.configRowAction(row(), 'action');
assert.deepEqual(requests[0], {filename: 'example', config_file: '/etc/openclash/config/example.yaml', no_restart: '1'});
assert.equal(reloads, 1);
responseOK = false;
const failed = row();
context.configRowAction(failed, 'action');
assert.equal(failed.disabled, false);
assert.equal(reloads, 1);
assert.deepEqual(errors, [['Update Failed', 'error']]);
context.ocUpdateConfigRow({type: 'button', value: 'Update', dataset: {filename: 'legacy'}});
assert.deepEqual(requests.at(-1), {filename: 'legacy'});
credentialsValid = false;
const before = requests.length;
context.configRowAction(row(), 'action');
assert.equal(requests.length, before);
credentialsValid = true;
authFailure = true;
const expired = {type: 'button', value: 'Update', dataset: {filename: 'legacy'}};
context.ocUpdateConfigRow(expired);
assert.equal(expired.disabled, false);
assert.equal(expired.value, 'Update');
assert.equal(reloads, 1);
console.log('PASS confirm/cancel, exact target without restart, failure recovery, legacy update and API credentials');
