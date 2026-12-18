'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname,
    '../../luci-app-openclash/root/www/luci-static/resources/openclash/js/config_upload.js'), 'utf8');
const method = source.slice(source.indexOf('    saveAgeConfig: function('), source.indexOf('    processSubscription: function()'));

async function submit({file, edit, keys, previous, success, name = 'sample'}) {
    const requests = [];
    const events = [];
    const fields = {
        'config-filename-input': name,
        'age-secret-input': ' test ',
        'age-public-input': ' age-test ',
        'age-algo-select': 'pq'
    };
    const ctx = {
        document: {getElementById(id) {
            return {value: fields[id], checked: !!keys, classList: {remove() {}}};
        }},
        FormData: class {
            constructor() { this.parts = {}; }
            append(key, value, name) { this.parts[key] = value; if (name) this.parts.uploadName = name; }
        },
        XHR: {get(url) { requests.push({url}); }},
        ocProgressBarUpdater() { return () => {}; },
        fetch(url, options) {
            assert.equal(options.method, 'POST');
            requests.push({url, ...options.body.parts});
            return Promise.resolve({ok: true, json: () => ({
                status: success ? 'success' : 'error', filename: edit ? 'sample.YML' : 'sample.yaml'
            })});
        }
    };
    ctx.ocPostFormWithProgress = (url, formData) => ctx.fetch(url, {method: 'POST', body: formData})
        .then(async response => ({ok: response.ok, status: 200, data: await response.json()}));
    const ui = vm.runInNewContext('({' + method + '})', ctx);
    Object.assign(ui, {
        selectedFile: file, editFilename: edit, editConfigFile: edit && '/etc/openclash/config/sample.YML', editHasAge: previous,
        setFilenameError(error) { if (error) events.push('invalid'); }, progressBar: {start() {}, done() {}},
        finishUpload(name) { events.push(name); },
        handleError() { events.push('error'); }
    });
    ui.uploadFile();
    if (edit && !file && name !== edit) {
        assert.deepEqual(events, ['invalid']);
        assert.equal(requests.length, 0);
        return;
    }
    if (file || keys || previous) assert.deepEqual(events, []);
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(requests.length, 1);
    const sent = requests[0];
    if (!file && !edit && !keys) {
        assert.match(sent.url, /create_file/);
        return;
    }
    assert.match(sent.url, file ? /upload_config/ : /add_age_config/);
    if (!file && !edit) {
        assert.equal(sent.name, 'sample.yaml');
        assert.equal(sent.create, '1');
    }
    if (file) {
        assert.equal(sent.config_file, file);
        assert.equal(sent.uploadName, edit === 'sample' ? 'sample.YML' : name);
    }
    if (keys) {
        assert.equal(sent.age_secret, 'test');
        assert.equal(sent.age_public, 'age-test');
        assert.equal(sent.age_algo, 'pq');
    } else if (file) {
        assert(!('age_secret' in sent));
    } else {
        assert.equal(sent.age_secret, '');
    }
    assert.deepEqual(events, [success ? (edit ? 'sample.YML' : 'sample.yaml') : 'error']);
}

function checkSummary(file, alias) {
    const requests = [];
    const noop = () => {};
    const ctx = {
        document: {getElementById() { return {}; }},
        XHR: {get(url, params, callback) {
            requests.push(params);
            if (url.includes('get_subscribe_data')) callback({status: 200}, {});
        }}
    };
    function extract(start, end) {
        return source.slice(source.indexOf('    ' + start + ': function('), source.indexOf('    ' + end + ': function(', source.indexOf('    ' + start + ': function(')));
    }
    const input = {};
    ctx.ocSetUploadZoneFile = noop;
    ctx.document.getElementById = id => id === 'config-filename-input' ? input : {classList: {remove: noop}};
    const select = vm.runInNewContext('({' + extract('handleFileSelect', 'updateSubmitButton') + '})', ctx);
    Object.assign(select, {setFilenameError: noop, updateSubmitButton: noop});
    select.handleFileSelect({name: file});
    assert.equal(input.value, file);
    select.editFilename = 'target';
    select.handleFileSelect({name: file});
    assert.equal(input.value, 'target');
    const suffix = {classList: {toggle(cls, hidden) { suffix.hidden = hidden; }}};
    ctx.document.getElementById = id => id === 'config-filename-input' ? input
        : id === 'config-filename-extension' ? suffix : {};
    const controls = vm.runInNewContext('({' + extract('updateSubmitButton', 'validateSubscribeUrl') + '})', ctx);
    input.value = file;
    controls.currentMode = 'file';
    controls.updateSubmitButton();
    assert.equal(suffix.hidden, true);
    assert.equal(input.readOnly, false);
    input.value = alias;
    Object.assign(controls, {editFilename: alias, editConfigFile: file});
    input.value = 'discarded';
    controls.updateSubmitButton();
    assert.equal(input.value, alias);
    assert.equal(input.readOnly, true);
    assert.equal(suffix.hidden, false);
    assert.equal(input.value + suffix.textContent, file);
    const summary = extract('showSummary', 'showEditSubscribe');
    const result = extract('showResult', 'startResultLoading');
    const actions = extract('openPendingResult', 'autoFillConfigName');
    const ui = vm.runInNewContext('({' + summary + result + actions + '})', ctx);
    ctx.SubPanel = Object.assign({}, ui, {
        overlay: {classList: {add: noop}}, clearError: noop, clearResult: noop, setView: noop, el: noop,
        startResultLoading: noop, renderKernelResult: noop, renderChips: noop,
        refreshSubInfo(params) { assert.equal(params.name, alias); assert.equal(params.config_file, file); }
    });
    ui.overlay = ctx.SubPanel.overlay;
    ui.showSummary('/etc/openclash/config/' + file);
    assert.equal(requests[0].filename, alias);
    assert.equal(requests[0].config_file, file);
    assert.equal(requests[1].filename, file);
    ctx.CoreStartFlow = {run(name) { requests.push({switched: name}); }};
    if (file !== alias + '.yaml') return;
    for (const plain of [false, true]) {
        ui.lastParams = {name: alias, sub_convert: '1'};
        ui.runSubscription = params => { ui.pendingResult = {params}; };
        ui.retryOperation(plain);
        ui.openPendingResult();
        ui.refreshResult();
        ui.switchCurrent();
        assert.equal(requests.at(-2).filename, file);
        assert.equal(requests.at(-1).switched, file);
        assert.equal(ui.lastParams.sub_convert, plain ? '0' : '1');
    }
}

function checkUpdate(file, expected) {
    const status = fs.readFileSync(path.join(__dirname,
        '../../luci-app-openclash/root/www/luci-static/resources/openclash/js/status.js'), 'utf8');
    const start = status.indexOf('    function updateConfig() {');
    let updated;
    const ctx = {
        ConfigFileManager: {getSelectedConfig: () => '/etc/openclash/config/' + file},
        SubscriptionManager: {extractFilename: path => path.split('/').pop().replace(/\.ya?ml$/i, '')},
        ocAlert() {}, LogManager: {startLogDisplay() {}},
        XHR: {get(url, params) { updated = params; }}
    };
    vm.runInNewContext(status.slice(start, status.indexOf('\n    }', start) + 6) + '\nupdateConfig()', ctx);
    assert.equal(updated.filename, expected);
    assert.equal(updated.config_file, '/etc/openclash/config/' + file);
}

async function compareEditor(mode) {
    const script = fs.readFileSync(path.join(__dirname,
        '../../luci-app-openclash/root/www/luci-static/resources/openclash/js/config_edit.js'), 'utf8');
    const fields = {}, extension = () => ({}), of = {of: extension};
    const ctx = {
        window: {}, ocRegisterEditorHotkeys() {}, ocHideLoading() {}, ocEditorHelpHtml() {}, isDarkBackground() {},
        ocEditorIcons: () => ({SVG_COMPARE: '', SVG_RESTORE: ''}), ocMergeViewOptions: extra => extra || {},
        document: {readyState: 'loading', addEventListener() {}, getElementById(id) {
            return fields[id] ||= {classList: {add() {}, remove() {}}, setAttribute() {}, addEventListener(type, fn) { this[type] = fn; }};
        }},
        CM6: {themeExtension: extension, baseExtensions: extension, placeholderExtension: extension, yaml: extension,
            yamlLinter: extension, lintGutter: extension, autocompletion: extension, indentUnit: of,
            indentMarkerExtension: extension, parseAheadExtension: extension, EditorState: {readOnly: of},
            EditorView: {updateListener: of}, MergeView: class {
                constructor({a}) { this.a = new ctx.CM6.EditorView({state: a}); }
            }},
    };
    const posts = [], get = ctx.document.getElementById, tick = () => new Promise(setImmediate);
    const file = '/etc/openclash/config/sample.yaml', click = id => get(id).click();
    let release;
    Object.assign(ctx, {
        ocShowLoading() {}, setTimeout() {}, ocConfirm: async () => 'save',
        FormData: class { append(key, blob) { this.content = blob.text; } },
        Blob: class { constructor([text]) { this.text = text; } },
        async fetch(url, options) {
            const source = decodeURIComponent(url).endsWith('=' + file);
            if (options) {
                posts.push([source, options.body.content]);
                if (['typing', 'reopen', 'overwrite', 'readError'].includes(mode)) await new Promise(resolve => { release = resolve; });
                return {ok: true, json: async () => ({status: 'success'})};
            }
            if (!source && mode === 'race') await new Promise(resolve => { release = resolve; });
            return {ok: source || (mode !== 'failure' && mode !== 'readError'), text: async () => source ? 'saved' : 'runtime'};
        }
    });
    ctx.CM6.keymap = of;
    ctx.CM6.EditorState.create = state => state;
    ctx.CM6.EditorView = class {
        static updateListener = {of: fn => fn};
        constructor({state}) { this.state = state; this.dom = {style: {}}; }
        destroy() {}
        dispatch({changes}) {
            this.state.doc = changes.insert;
            for (const fn of this.state.extensions) if (typeof fn === 'function') fn({state: this.state, docChanged: true});
        }
    };
    vm.runInNewContext(script, ctx);
    const editor = ctx.ConfigEditor;
    Object.assign(editor, {overlay: get('overlay'), model: get('model'), bindOverwriteListEvents() {},
        makeDraggable() {}, makeResizable() {}, resetModelStyles() {}, finishOverwriteDrag() {}});
    editor.bindEvents();
    editor.show(file);
    click('config-editor-layout');
    assert.equal(editor.mergeViewActive, false);
    await tick();
    const current = editor.editorInstance;
    current.dispatch({changes: {insert: 'edited'}});
    if (mode === 'overwrite' || mode === 'readError') {
        editor.isOverwrite = true;
        editor.overwriteTarget = editor.currentConfigFile;
        click('config-editor-save');
        editor.currentConfigFile = '/etc/openclash/overwrite/second.yaml';
        editor.loadConfigContent();
        assert.equal(editor.editorInstance, null);
        await tick();
        release();
        await tick();
        assert.equal(editor.isModified, false);
        assert.equal(editor.sourceDraft, null);
        assert.equal(editor.originalContent, mode === 'overwrite' ? 'runtime' : null);
        click('config-editor-save');
        assert.deepEqual(posts, [[true, 'edited']]);
        return;
    }
    if (mode === 'typing' || mode === 'reopen') {
        click('config-editor-save');
        if (mode === 'reopen') {
            editor.hide();
            editor.show(file);
            await tick();
        }
        editor.editorInstance.dispatch({changes: {insert: 'later'}});
        release();
        await tick();
        assert.equal(editor.isModified, true);
        assert.equal(editor.sourceDraft, 'later');
        assert.equal(editor.originalContent, mode === 'typing' ? 'edited' : 'saved');
        return;
    }
    if (mode === 'race') {
        click('config-editor-save');
        click('config-editor-layout');
        await tick();
        release();
    } else {
        if (mode === 'runtime' || mode === 'close') {
            click('tab-runtime-config');
            await tick();
            assert.equal(editor.editorInstance.state.doc, 'runtime');
        }
        if (mode === 'close') {
            click('config-editor-close');
            await tick();
            assert.deepEqual(posts, [[true, 'edited']]);
            return;
        }
        click('config-editor-layout');
    }
    await tick();
    assert.equal(editor.originalContent, mode === 'race' ? 'edited' : 'saved');
    if (mode === 'failure') {
        assert.equal(editor.isModified, true);
        assert.equal(editor.editorInstance, current);
        assert.equal(current.state.doc, 'edited');
        assert.match(fields['config-editor-status-text'].textContent, /Load failed/);
        return;
    }
    assert.equal(editor.editorInstance.a.state.doc, 'edited');
    if (mode === 'compare') editor.editorInstance.a.dispatch({changes: {insert: 'changed in compare'}});
    click('config-editor-layout');
    await tick();
    const expected = mode === 'compare' ? 'changed in compare' : 'edited';
    assert.equal(editor.editorInstance.state.doc, expected);
    assert.equal(editor.isModified, mode !== 'race');
    if (mode !== 'race') { click('config-editor-save'); await tick(); }
    assert.deepEqual(posts, [[true, expected]]);
}

(async () => {
    checkSummary('A.yaml.yaml', 'A.yaml');
    checkSummary('A.YML', 'A');
    checkUpdate('A.yml', 'A');
    checkUpdate('A.yaml.yaml', 'A.yaml');
    checkUpdate('A.b.yaml', 'A.b');
    checkUpdate('sample.conf', 'sample.conf');
    for (const mode of ['compare', 'failure', 'runtime', 'race', 'close', 'typing', 'reopen', 'overwrite', 'readError']) await compareEditor(mode);
    for (const success of [true, false]) {
        await submit({keys: true, success});
        await submit({file: {}, success});
        await submit({file: {}, name: 'sample.conf', success});
        await submit({file: {}, edit: 'sample', previous: true, success});
        await submit({file: {}, keys: true, success});
        await submit({edit: 'sample', keys: true, success});
        await submit({edit: 'sample', previous: true, success});
    }
    await submit({edit: 'sample', previous: true, name: 'other'});
    await submit({});
    console.log('Local uploads, AGE edits and empty creation passed');
})().catch(error => { console.error(error); process.exitCode = 1; });
