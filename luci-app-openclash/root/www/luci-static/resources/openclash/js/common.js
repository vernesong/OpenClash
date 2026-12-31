// OpenClash shared utilities

// Version/language read from this file's own URL (translate_js?f=common&v=&l=); shared by all page scripts.
var ocScriptUrl = (document.currentScript && document.currentScript.src) || '';
window.ocPluginVer = (ocScriptUrl.match(/[?&]v=([^&]*)/) || [])[1] || '';
window.ocLang = (ocScriptUrl.match(/[?&]l=([^&]*)/) || [])[1] || '';
if (!window.ocCM6Url) window.ocCM6Url = '/luci-static/resources/openclash/js/cm6.min.js?v=' + window.ocPluginVer;

// Load CodeMirror 6 on demand (pages that only need it after a user action)
function ocRequireCM6(cb) {
    if (window.CM6) { if (cb) cb(); return; }
    if (!window.ocCM6Waiters) window.ocCM6Waiters = [];
    if (cb) window.ocCM6Waiters.push(cb);
    if (window.ocCM6State === 1 || window.ocCM6State === 2) return;
    window.ocCM6State = 1;
    // CM6 styles travel with the bundle (pages that never open an editor never fetch it)
    if (!window.ocCM6CssInjected) {
        window.ocCM6CssInjected = true;
        var l = document.createElement('link');
        l.rel = 'stylesheet';
        l.href = (window.ocCM6Url || '/luci-static/resources/openclash/js/cm6.min.js').replace('/js/cm6.min.js', '/css/oc-cm6.css');
        document.head.appendChild(l);
    }
    var s = document.createElement('script');
    s.src = window.ocCM6Url || '/luci-static/resources/openclash/js/cm6.min.js';
    s.onload = function() {
        window.ocCM6State = 2;
        var waiters = window.ocCM6Waiters;
        window.ocCM6Waiters = [];
        for (var i = 0; i < waiters.length; i++) {
            try { waiters[i](); } catch (e) {}
        }
    };
    s.onerror = function() {
        window.ocCM6State = 0;
        // wake the waiters anyway so editors fall back to their textarea instead of keeping the overlay
        var failed = window.ocCM6Waiters;
        window.ocCM6Waiters = [];
        for (var i = 0; i < failed.length; i++) {
            try { failed[i](); } catch (e) {}
        }
    };
    document.head.appendChild(s);
}

// Chart.js loader shared by stats, access-control sparklines and the config dialogs:
// concurrent callers share one script tag, callbacks get true/false, failure stays retryable
function ocRequireChart(cb) {
    if (typeof Chart !== 'undefined') { if (cb) cb(true); return; }
    if (window.ocChartLoadState === 1) {
        if (cb) window.ocChartWaiters.push(cb);
        return;
    }
    window.ocChartLoadState = 1;
    window.ocChartWaiters = cb ? [cb] : [];
    var url = window.ocChartUrl || ('/luci-static/resources/openclash/js/chart.umd.min.js?v=' + (window.ocPluginVer || ''));
    ocRequireScript(url, function() {
        var ok = typeof Chart !== 'undefined';
        window.ocChartLoadState = 0;
        var waiters = window.ocChartWaiters || [];
        window.ocChartWaiters = [];
        for (var i = 0; i < waiters.length; i++) {
            try { waiters[i](ok); } catch (e) {}
        }
    });
}

// YAML extension stack shared by the editor factory and the merge editor; callers append
// their own read-only/update compartments after these.
function ocYamlEditorExtensions(isDark) {
    var exts = [CM6.baseExtensions(), CM6.themeExtension(isDark), CM6.placeholderExtension('<%:Enter YAML configuration...%>')];
    var topSearch = (CM6 && CM6.topSearchExtension) ? CM6.topSearchExtension() : null;
    if (topSearch) exts.push(topSearch);
    exts.push(CM6.yaml());
    exts.push(CM6.yamlLinter());
    exts.push(CM6.lintGutter());
    exts.push(CM6.autocompletion({ override: [CM6.mihomoCompletion] }));
    exts.push(CM6.indentUnit.of('  '));
    exts.push(CM6.indentMarkerExtension());
    return exts;
}

// Drops stream markers, the leading log timestamp and blank lines (both log viewers).
// the leading date column is what the line cursor and the dialog keep; only the 10-row
// box drops it, so a log opened mid-run reads the same as one streamed from this page
function ocStripLogTime(line) {
    return String(line || '').replace(/^\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}\s*/, '');
}

// Phrase translation moved to the browser: the router only sends raw log lines, so a
// poll costs a read and the page does the catalog lookups. The catalog is the plugin's
// compiled .lmo served by translate_lmo: a values block, a 16-byte index per phrase
// (key hash, value hash, offset, length, big-endian) and the index start as the last
// u32. Phrases are found with sfh_hash over their whitespace-collapsed form, the same
// function tools/po2lmo and template_lmo.c use.
var ocI18nMap = null;
var ocI18nState = 0;
var ocI18nWaiters = [];

function ocUtf8Encode(text) {
    if (window.TextEncoder) return new TextEncoder().encode(text);
    var raw = unescape(encodeURIComponent(text));
    var bytes = new Array(raw.length);
    for (var i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
    return bytes;
}

function ocUtf8Decode(bytes) {
    if (window.TextDecoder) return new TextDecoder('utf-8').decode(bytes);
    var raw = '';
    for (var i = 0; i < bytes.length; i++) raw += String.fromCharCode(bytes[i]);
    try { return decodeURIComponent(escape(raw)); } catch (e) { return raw; }
}

// Whitespace runs collapse to one space and a trailing space is dropped before hashing.
function ocI18nCanon(bytes) {
    var out = [];
    var prevSpace = true;
    for (var i = 0; i < bytes.length; i++) {
        var b = bytes[i];
        if (b === 32 || (b >= 9 && b <= 13)) {
            if (!prevSpace) out.push(32);
            prevSpace = true;
        } else {
            out.push(b);
            prevSpace = false;
        }
    }
    return out;
}

// Paul Hsieh's sfh_hash with little-endian 16-bit reads, kept bit-for-bit with the C one.
function ocSfhHash(bytes) {
    var len = bytes.length;
    if (len <= 0) return 0;
    var hash = len >>> 0;
    var rem = len & 3;
    var words = len >>> 2;
    var off = 0;
    function readUint16(at) {
        return ((bytes[at] | (bytes[at + 1] << 8)) >>> 0);
    }
    for (var i = 0; i < words; i++) {
        hash = (hash + readUint16(off)) >>> 0;
        var tmp = (((readUint16(off + 2) << 11) >>> 0) ^ hash) >>> 0;
        hash = ((((hash << 16) >>> 0) ^ tmp)) >>> 0;
        off += 4;
        hash = (hash + (hash >>> 11)) >>> 0;
    }
    if (rem === 3) {
        hash = (hash + readUint16(off)) >>> 0;
        hash = (hash ^ ((hash << 16) >>> 0)) >>> 0;
        hash = (hash ^ ((bytes[off + 2] << 18) >>> 0)) >>> 0;
        hash = (hash + (hash >>> 11)) >>> 0;
    } else if (rem === 2) {
        hash = (hash + readUint16(off)) >>> 0;
        hash = (hash ^ ((hash << 11) >>> 0)) >>> 0;
        hash = (hash + (hash >>> 17)) >>> 0;
    } else if (rem === 1) {
        hash = (hash + bytes[off]) >>> 0;
        hash = (hash ^ ((hash << 10) >>> 0)) >>> 0;
        hash = (hash + (hash >>> 1)) >>> 0;
    }
    hash = (hash ^ ((hash << 3) >>> 0)) >>> 0;
    hash = (hash + (hash >>> 5)) >>> 0;
    hash = (hash ^ ((hash << 4) >>> 0)) >>> 0;
    hash = (hash + (hash >>> 17)) >>> 0;
    hash = (hash ^ ((hash << 25) >>> 0)) >>> 0;
    hash = (hash + (hash >>> 6)) >>> 0;
    return hash;
}

function ocI18nParse(buffer) {
    var bytes = new Uint8Array(buffer);
    var view = new DataView(buffer);
    var size = bytes.length;
    var map = {};
    if (size < 24) return map;
    var indexOffset = view.getUint32(size - 4);
    if (indexOffset >= size - 4) return map;
    var count = (size - indexOffset - 4) / 16;
    for (var i = 0; i < count; i++) {
        var at = indexOffset + i * 16;
        var offset = view.getUint32(at + 8);
        var length = view.getUint32(at + 12);
        if (offset + length > size) continue;
        map[view.getUint32(at)] = ocUtf8Decode(bytes.subarray(offset, offset + length));
    }
    return map;
}

function ocI18nSettled() {
    ocI18nState = 2;
    var waiters = ocI18nWaiters;
    ocI18nWaiters = [];
    for (var i = 0; i < waiters.length; i++) {
        try { waiters[i](); } catch (e) {}
    }
}

// Log viewers call this before their first line; the catalog is cached per (version,
// language) like the rendered bundles, so only a cold first open pays for the fetch.
function ocI18nReady(cb) {
    if (ocI18nState === 2) { if (cb) cb(); return; }
    if (cb) ocI18nWaiters.push(cb);
    if (ocI18nState === 1) return;
    ocI18nState = 1;
    var xhr = ApiCredentialManager.xhr({ ocAllowInvalid: true, ocPriority: 3 });
    var settled = false;
    function finish() {
        if (settled) return;
        settled = true;
        if (xhr.status === 200 && xhr.response) {
            try { ocI18nMap = ocI18nParse(xhr.response); } catch (e) { ocI18nMap = {}; }
        }
        ocI18nSettled();
    }
    xhr.open('GET', '/cgi-bin/luci/admin/services/openclash/translate_lmo?l=' +
        encodeURIComponent((window.ocLang || '').toLowerCase()) + '&v=' + encodeURIComponent(window.ocPluginVer || ''), true);
    xhr.responseType = 'arraybuffer';
    xhr.timeout = 5000;
    xhr.onload = finish;
    xhr.onerror = finish;
    xhr.ontimeout = finish;
    xhr.onabort = finish;
    try { xhr.send(); } catch (e) { finish(); }
}

function ocTranslate(text) {
    if (!text || !ocI18nMap) return text;
    var key = ocSfhHash(ocI18nCanon(ocUtf8Encode(text)));
    return ocI18nMap[key] || text;
}

// Mirrors the server-side rule that used to live in trans_line(): keep the timestamp
// column, translate the [Level] tag and every run of text outside 【】, keep 【】 verbatim.
function ocTranslateLogLine(line) {
    var text = String(line == null ? '' : line);
    if (!text || !ocI18nMap) return text;
    var out = '';
    var rest = text;
    if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/.test(text)) {
        out = text.slice(0, 20);
        rest = text.slice(20);
        var level = /^\[([^\]]+)\] /.exec(rest);
        if (level) {
            out += '[' + ocTranslate(level[1]) + '] ';
            rest = rest.slice(level[0].length);
        }
    }
    var i = 0;
    while (true) {
        var open = rest.indexOf('\u3010', i);
        if (open < 0) {
            out += ocTranslate(rest.slice(i));
            break;
        }
        out += ocTranslate(rest.slice(i, open));
        var close = rest.indexOf('\u3011', open + 1);
        if (close < 0) {
            out += rest.slice(open);
            break;
        }
        out += rest.slice(open, close + 1);
        i = close + 1;
    }
    return out;
}

function ocCleanLogLines(text, keepTime) {
    var lines = String(text || '').split('\n');
    var all = [];
    for (var i = 0; i < lines.length; i++) {
        var t = lines[i].trim();
        if (keepTime !== true) t = ocStripLogTime(t);
        if (t) all.push(t);
    }
    return all;
}

// The error note names the reason the script logged last; a generic sentence alone
// leaves the user digging through the console for the actual cause. Levels are shown
// translated, so every shipped wording is matched.
function ocLastIssueLine(lines) {
    var pat = /\[(Error|Warning|错误|警告|失败)\]|\b(failed|Failed)\b|失败/i;
    var list = lines || [];
    for (var i = list.length - 1; i >= 0; i--) {
        var t = ocStripLogTime(String(list[i] || '')).trim();
        if (t && pat.test(t)) return t;
    }
    return '';
}

// Key/value editor row shared by the subscribe headers and the overwrite parameters.
function ocKeyValueRow(container, opts) {
    opts = opts || {};
    var row = document.createElement('div');
    row.className = 'form-row ' + (opts.rowClass || '');
    row.style.cssText = 'align-items: center; gap: 6px; margin-bottom: 6px;';

    var keyInput = document.createElement('input');
    keyInput.type = 'text';
    keyInput.className = 'form-input';
    keyInput.placeholder = opts.keyPlaceholder || '';
    keyInput.value = opts.key || '';
    keyInput.style.cssText = 'flex: 1; height: 32px;';

    var valueInput = document.createElement('input');
    valueInput.type = 'text';
    valueInput.className = 'form-input';
    valueInput.placeholder = opts.valuePlaceholder || '';
    valueInput.value = opts.value || '';
    valueInput.style.cssText = 'flex: 1.5; height: 32px;';

    var removeBtn = ocIconButton('close', '<%:Remove%>', function() {
        row.parentNode.removeChild(row);
        if (container.children.length === 0) container.classList.add('oc-hidden');
        if (opts.onRemove) opts.onRemove(row);
    });
    removeBtn.style.cssText = 'flex-shrink: 0;';

    row.appendChild(keyInput);
    row.appendChild(valueInput);
    row.appendChild(removeBtn);
    container.appendChild(row);
    container.classList.remove('oc-hidden');
    return row;
}

// The sprite reference and the 14px size are the component contract: keep them in one place so
// icon-only buttons built in JS match the ones written in templates.
function ocIconSvg(icon) {
    return '<svg width="14" height="14"><use href="#oc-icon-' + icon + '"/></svg>';
}

function ocIconButton(icon, title, onClick) {
    var btn = document.createElement('button');
    btn.className = 'icon-btn';
    btn.type = 'button';
    btn.title = title;
    btn.innerHTML = ocIconSvg(icon);
    if (onClick) btn.onclick = onClick;
    return btn;
}

function ocIconButtonHtml(icon, title, attrs) {
    return '<button type="button" class="icon-btn"' + (attrs ? ' ' + attrs : '') + ' title="' + title + '">' + ocIconSvg(icon) + '</button>';
}

function ocAddRowButtonHtml(id, label) {
    return '<button type="button" id="' + id + '" class="add-row-btn"><svg><use href="#oc-icon-add"/></svg><span>' + label + '</span></button>';
}

function ocLuminanceFromColor(color) {
    var r, g, b;

    if (color.indexOf('lab(') === 0) {
        var labM = color.match(/[\d.]+%?/g);
        if (labM && labM.length >= 1) {
            var L = parseFloat(labM[0]);
            return L * 2.55;
        }
        return 128;
    }

    if (color[0] === '#') {
        if (color.length === 4) {
            r = parseInt(color[1] + color[1], 16);
            g = parseInt(color[2] + color[2], 16);
            b = parseInt(color[3] + color[3], 16);
        } else {
            r = parseInt(color.substr(1, 2), 16);
            g = parseInt(color.substr(3, 2), 16);
            b = parseInt(color.substr(5, 2), 16);
        }
    } else {
        var m = color.match(/[\d.]+/g);
        if (!m || m.length < 3) return 128;
        r = parseInt(m[0]); g = parseInt(m[1]); b = parseInt(m[2]);
    }
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

// Dark detection order: HTML data-* attributes, HTML class names, theme localStorage keys,
// CSS background luminance, then the system preference
function ocDetectInitialAutoDark() {
    var html = document.documentElement,
        v, cls, lum;
    var bs = html.getAttribute('data-bs-theme'),
        th = html.getAttribute('data-theme'),
        dm = html.getAttribute('data-darkmode');
    v = bs || th || dm;
    if (v === 'dark' || v === 'dim' || v === 'true') return true;
    if (v === 'light' || v === 'false') return false;
    cls = ' ' + (html.className || '') + ' ';
    if (cls.indexOf(' dark ') >= 0 || cls.indexOf(' dark-mode ') >= 0 ||
        cls.indexOf(' theme-dark ') >= 0 || cls.indexOf(' night-mode ') >= 0) return true;
    var keys = [['mode', 'dark'], ['dark_mode', '1'], ['argon_dark_mode', '1'],
                ['theme', 'dark'], ['luci-theme-mode', 'dark']];
    for (var i = 0; i < keys.length; i++) {
        v = localStorage.getItem(keys[i][0]);
        if (v === keys[i][1]) return true;
        if (v === 'light' || v === '0' || v === 'false') return false;
    }
    var style = getComputedStyle(html),
        checkBg = style.getPropertyValue('--bs-body-bg').trim()
               || style.getPropertyValue('--body-bg').trim()
               || style.getPropertyValue('--theme-bg').trim();
    if (checkBg && checkBg !== 'transparent' && checkBg !== 'rgba(0, 0, 0, 0)')
        return ocLuminanceFromColor(checkBg) < 128;

    return window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
}

function ocIsDarkBackground(element) {
    var cachedTheme = localStorage.getItem('oc-theme');
    if (cachedTheme === 'dark') return true;
    if (cachedTheme === 'light') return false;

    var style = window.getComputedStyle(element);
    var bgColor = style.backgroundColor;
    if (!bgColor || bgColor === 'transparent' || bgColor === 'rgba(0, 0, 0, 0)') {
        bgColor = window.getComputedStyle(document.documentElement).backgroundColor;
    }
    var lum = ocLuminanceFromColor(bgColor);
    if (lum > 100 && lum < 156 && window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches) return true;
    return lum < 128;
}

/* palette ids, kept in sync with the panel list in status.js */
var ocThemeNames = ['classic', 'cyan', 'indigo', 'graphite', 'amber', 'imperial', 'rose', 'smoky', 'custom'];

// non-null while the colour picker shows an unsaved preview (set/cleared by the theme panel)
var ocCustomPreviewHex = null;

function ocApplyRootTheme() {
    var t = localStorage.getItem('oc-theme') || 'auto',
        d;
    if (t === 'dark') {
        d = true;
    } else if (t === 'light') {
        d = false;
    } else {
        d = document.body ? ocIsDarkBackground(document.body) : ocDetectInitialAutoDark();
    }
    document.documentElement.setAttribute('data-darkmode', d ? 'true' : 'false');
    var n = localStorage.getItem('oc-theme-name') || 'classic';
    if (ocThemeNames.indexOf(n) < 0) n = 'classic';
    document.documentElement.setAttribute('data-oc-theme', n);
    ocApplyCustomAccent();
    var m = document.querySelector('meta[name="color-scheme"]');
    if (!m) {
        m = document.createElement('meta');
        m.name = 'color-scheme';
        document.head.appendChild(m);
    }
    m.content = d ? 'dark' : 'light';
}

function ocHexToRgb(hex) {
    return [parseInt(hex.slice(1, 3), 16), parseInt(hex.slice(3, 5), 16), parseInt(hex.slice(5, 7), 16)];
}

// amt > 0 mixes towards white, amt < 0 towards black
function ocShadeHex(hex, amt) {
    var rgb = ocHexToRgb(hex).map(function(v) {
        return Math.max(0, Math.min(255, Math.round(amt >= 0 ? v + (255 - v) * amt : v * (1 + amt))));
    });
    return '#' + rgb.map(function(v) {
        return ('0' + v.toString(16)).slice(-2);
    }).join('');
}

function ocHexToHsl(hex) {
    var rgb = ocHexToRgb(hex).map(function(v) { return v / 255; }),
        max = Math.max(rgb[0], rgb[1], rgb[2]),
        min = Math.min(rgb[0], rgb[1], rgb[2]),
        l = (max + min) / 2,
        d = max - min,
        h = 0,
        s = 0;
    if (d) {
        s = d / (1 - Math.abs(2 * l - 1));
        if (max === rgb[0]) h = (rgb[1] - rgb[2]) / d + (rgb[1] < rgb[2] ? 6 : 0);
        else if (max === rgb[1]) h = (rgb[2] - rgb[0]) / d + 2;
        else h = (rgb[0] - rgb[1]) / d + 4;
        h *= 60;
    }
    return [h, s * 100, l * 100];
}

function ocHslHex(h, s, l) {
    s /= 100;
    l /= 100;
    var c = (1 - Math.abs(2 * l - 1)) * s,
        x = c * (1 - Math.abs(h / 60 % 2 - 1)),
        m = l - c / 2,
        rgb = h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] : h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x];
    return '#' + rgb.map(function(v) {
        return ('0' + Math.round((v + m) * 255).toString(16)).slice(-2);
    }).join('');
}

function ocAccentVars(hex, dark) {
    var base = dark ? ocShadeHex(hex, 0.25) : hex,
        rgb = ocHexToRgb(base),
        lum = rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722,
        hsl = ocHexToHsl(hex),
        hue = hsl[0],
        sat = hsl[1],
        vars = '--primary-color:' + base + ';'
            + '--btn-primary-hover:' + ocShadeHex(base, dark ? -0.15 : -0.12) + ';'
            + '--text-on-primary:' + (lum > 170 ? '#1f2937' : '#ffffff') + ';'
            + '--announcement-end:' + ocShadeHex(base, -0.35) + ';'
            + '--radio-hover-bg:rgba(' + rgb.join(', ') + ',' + (dark ? '0.2' : '0.1') + ');'
            + '--primary-a5:rgba(' + rgb.join(', ') + ',0.05);'
            + '--primary-a10:rgba(' + rgb.join(', ') + ',0.1);'
            + '--primary-a20:rgba(' + rgb.join(', ') + ',0.2);'
            + '--primary-a30:rgba(' + rgb.join(', ') + ',0.3);'
            + '--primary-a40:rgba(' + rgb.join(', ') + ',0.4);'
            + '--primary-a50:rgba(' + rgb.join(', ') + ',0.5);'
            + '--primary-a60:rgba(' + rgb.join(', ') + ',0.6);';
    // surfaces and texts tinted by the accent hue, mirroring the named palettes
    if (dark) {
        vars += '--primary-bright:' + ocShadeHex(base, 0.15) + ';--primary-soft:' + ocShadeHex(base, 0.35) + ';'
            + '--bg-white:' + ocHslHex(hue, Math.min(sat, 30), 11) + ';'
            + '--bg-light:' + ocHslHex(hue, Math.min(sat, 30), 14) + ';'
            + '--bg-gray:' + ocHslHex(hue, Math.min(sat, 28), 18) + ';'
            + '--text-primary:' + ocHslHex(hue, Math.min(sat, 35), 94) + ';'
            + '--text-secondary:' + ocHslHex(hue, Math.min(sat, 18), 70) + ';'
            + '--text-title:' + ocHslHex(hue, Math.min(sat, 35), 92) + ';'
            + '--border-light:' + ocHslHex(hue, Math.min(sat, 26), 24) + ';'
            + '--switch-off-bg:' + ocHslHex(hue, Math.min(sat, 24), 28) + ';'
            + '--tab-text-dark:' + ocHslHex(hue, Math.min(sat, 18), 70) + ';'
            + '--tab-hover-dark-bg:' + ocHslHex(hue, Math.min(sat, 28), 18) + ';';
    } else {
        vars += '--bg-light:' + ocHslHex(hue, Math.min(sat, 35), 98) + ';'
            + '--bg-gray:' + ocHslHex(hue, Math.min(sat, 35), 95) + ';'
            + '--text-primary:' + ocHslHex(hue, Math.min(sat, 18), 16) + ';'
            + '--text-secondary:' + ocHslHex(hue, Math.min(sat, 12), 44) + ';'
            + '--text-title:' + ocHslHex(hue, Math.min(sat, 20), 14) + ';'
            + '--border-light:' + ocHslHex(hue, Math.min(sat, 28), 90) + ';'
            + '--switch-off-bg:' + ocHslHex(hue, Math.min(sat, 30), 92) + ';';
    }
    return vars;
}

function ocSafeHex(hex) {
    hex = (hex || '').toLowerCase();
    return /^#[0-9a-f]{6}$/.test(hex) ? hex : '#3b82f6';
}

function ocApplyCustomAccent() {
    var styleEl = document.getElementById('oc-custom-theme'),
        name = localStorage.getItem('oc-theme-name') || 'classic',
        hex = ocCustomPreviewHex;
    if (!hex && name !== 'custom') {
        if (styleEl) styleEl.parentNode.removeChild(styleEl);
        return;
    }
    hex = ocSafeHex(hex || localStorage.getItem('oc-theme-custom'));
    if (!styleEl) {
        styleEl = document.createElement('style');
        styleEl.id = 'oc-custom-theme';
        document.head.appendChild(styleEl);
    }
    styleEl.textContent = 'html[data-oc-theme="custom"] .oc{' + ocAccentVars(hex, false) + '}'
        + 'html[data-darkmode="true"][data-oc-theme="custom"] .oc{' + ocAccentVars(hex, true) + '}';
}

// the router-side copy (uci theme_mode/theme_name/theme_custom) wins on load so every
// browser follows the theme that was saved once
function ocSyncThemeFromUci() {
    var xhr = ApiCredentialManager.xhr({ ocAllowInvalid: true, ocPriority: 3 });
    xhr.open('GET', '/cgi-bin/luci/admin/services/openclash/theme_get', true);
    xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
    xhr.onreadystatechange = function() {
        if (xhr.readyState !== 4 || xhr.status !== 200) return;
        var d = null;
        try { d = JSON.parse(xhr.responseText); } catch (e) { return; }
        if (!d) return;
        var changed = false;
        if (d.mode && d.mode !== (localStorage.getItem('oc-theme') || 'auto')) { localStorage.setItem('oc-theme', d.mode); changed = true; }
        if (d.name && d.name !== (localStorage.getItem('oc-theme-name') || 'classic')) { localStorage.setItem('oc-theme-name', d.name); changed = true; }
        if (d.custom && /^#[0-9a-f]{6}$/i.test(d.custom) && d.custom !== localStorage.getItem('oc-theme-custom')) { localStorage.setItem('oc-theme-custom', d.custom); changed = true; }
        if (!changed) return;
        ocUpdateTheme();
        if (typeof DarkModeDetector !== 'undefined') DarkModeDetector.init();
        if (typeof StatsChart !== 'undefined' && StatsChart.refresh) StatsChart.refresh();
    };
    xhr.send();
}

function ocSaveThemeToUci() {
    var xhr = ApiCredentialManager.xhr({ ocAllowInvalid: true, ocPriority: 2 });
    xhr.open('POST', '/cgi-bin/luci/admin/services/openclash/theme_save', true);
    xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
    xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
    xhr.send('mode=' + encodeURIComponent(localStorage.getItem('oc-theme') || 'auto')
        + '&name=' + encodeURIComponent(localStorage.getItem('oc-theme-name') || 'classic')
        + '&custom=' + encodeURIComponent(localStorage.getItem('oc-theme-custom') || ''));
}

function ocInitTheme() {
    if (window.ocThemeInited) {
        ocUpdateTheme();
        return;
    }
    window.ocThemeInited = true;

    ocApplyRootTheme();
    ocSyncThemeFromUci();

    var needsCorrection = (localStorage.getItem('oc-theme') || 'auto') === 'auto';

    function ocDomReady() {
        if (needsCorrection) ocApplyRootTheme();
        ocApplyEditorTheme();
        ocHideEmptyCbiElements();
        ocWrapCbiActions();
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', ocDomReady);
    } else {
        ocDomReady();
    }
}

function ocUpdateTheme() {
    ocApplyRootTheme();
    ocApplyEditorTheme();
}

// React to OS light/dark changes while the theme is on auto (register once per page)
if (window.matchMedia && !window.ocThemeMediaBound) {
    window.ocThemeMediaBound = true;
    window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', function() {
        if ((localStorage.getItem('oc-theme') || 'auto') === 'auto') {
            ocApplyRootTheme();
            if (document.body) ocUpdateTheme();
        }
    });
}

// Level tag text shown in logs, used to colour whole lines by their [Info]/[Warning]/...
// tag. Lines arrive raw and are translated in the browser, so both spellings match.
function ocHasLogLevel(text, tag, raw) {
    return text.indexOf('[' + tag + ']') >= 0 || text.indexOf('[' + raw + ']') >= 0;
}

function ocGetLogColor(log) {
    var text = String(log || '');
    if (ocHasLogLevel(text, '<%:Info%>', 'Info')) return 'var(--primary-color)';
    if (ocHasLogLevel(text, '<%:Warning%>', 'Warning')) return 'var(--warning-color)';
    if (ocHasLogLevel(text, '<%:Error%>', 'Error')) return 'var(--error-color)';
    if (ocHasLogLevel(text, '<%:Debug%>', 'Debug')) return 'var(--debug-color)';
    if (ocHasLogLevel(text, '<%:Tip%>', 'Tip')) return 'var(--tip-color)';
    if (ocHasLogLevel(text, '<%:Watchdog%>', 'Watchdog')) return 'var(--watchdog-color)';
    if (ocHasLogLevel(text, '<%:Fatal%>', 'Fatal')) return 'var(--fatal-color)';
    return 'var(--primary-color)';
}

function ocLogLevelText(level) {
    if (level === 'info') return '<%:Info%>';
    if (level === 'warning') return '<%:Warning%>';
    if (level === 'error') return '<%:Error%>';
    if (level === 'debug') return '<%:Debug%>';
    if (level === 'tip') return '<%:Tip%>';
    if (level === 'watchdog') return '<%:Watchdog%>';
    if (level === 'fatal') return '<%:Fatal%>';
    return level;
}

// ocWindowOpen is called from inline onclick markup generated by Lua models (config-overwrite,
// config-subscribe-edit, servers, settings) and status.htm, so it lives in common.js.
function ocWindowOpen(url) {
    var win = window.open(url);
    if (win == null) {
        window.location.href = url;
    }
    return false;
}

function ocImageErrorFallback(imgobj, imgSrc) {
    setTimeout(function() {
        imgobj.src = imgSrc;
        imgobj.loading = "lazy";
    }, 1000 * 10);
}

// Scroll to the bottom, centring the last line (upstream behaviour). A new call cancels the
// running animation and restarts from the current position.
// Critically damped glide (mobile smooth scroll): no start jerk, decelerating landing, and a glide
// time scaled by the distance. rows > 0 first rewinds that many rows, so streamed lines slide in
// like a ticker instead of being swapped in place while the box stands still (which flashes).
function ocAnimateScroll(element, rows) {
    if (!element) return;

    // one read pass so the animation never touches layout again
    var lastChild = element.lastElementChild || element.lastChild;
    var lastLineH = (lastChild && lastChild.offsetHeight) ? lastChild.offsetHeight : 0;
    var scrollHeight = element.scrollHeight;
    var clientHeight = element.clientHeight;
    var maxScroll = Math.max(0, scrollHeight - clientHeight);
    var target = Math.max(0, scrollHeight - (clientHeight + lastLineH) / 2);
    if (target > maxScroll) target = maxScroll;
    var from = element.scrollTop;

    if (element.ocScrollAnimId) {
        if (element.ocScrollTarget === target) return;
        cancelAnimationFrame(element.ocScrollAnimId);
        element.ocScrollAnimId = null;
    }

    function settle() {
        element.scrollTop = target;
        element.ocScrollAnimId = null;
        element.ocScrollTarget = null;
        element.style.willChange = '';
    }

    // parked on the newest line: make room for the rows this update added
    if (rows > 0 && lastLineH > 0 && from >= target - 0.5) {
        from = Math.max(0, target - rows * lastLineH);
        element.scrollTop = from;
    }

    var distance = Math.abs(target - from);
    if (distance <= 0.5) {
        settle();
        return;
    }

    var FRAME_MS = 16.6667;
    var MAX_SPEED = 1.2;                        // px per ms, keeps long jumps from flying off
    // glide time grows with the distance: a one-line tick still takes ~430ms so it can be followed,
    // a full window roll takes 800ms
    var glide = Math.min(800, 380 + distance * 1.5);  // ms
    var omega = 6.64 / glide;                         // spring rate in 1/ms
    // a capped top speed needs a slower rate, which makes long distances glide for longer
    if (0.368 * distance * omega > MAX_SPEED) omega = MAX_SPEED / (0.368 * distance);
    var maxElapsed = 6.64 / omega;
    var dir = target > from ? 1 : -1;
    var elapsed = 0;
    var lastTime = null;

    function step(timestamp) {
        elapsed += lastTime === null ? FRAME_MS : Math.min(timestamp - lastTime, 3 * FRAME_MS);
        lastTime = timestamp;
        var moved = distance * (1 - (1 + omega * elapsed) * Math.exp(-omega * elapsed));
        if (elapsed >= maxElapsed || distance - moved <= 0.5) {
            settle();
            return;
        }
        element.scrollTop = from + dir * moved;
        element.ocScrollAnimId = requestAnimationFrame(step);
    }
    element.ocScrollTarget = target;
    element.ocScrollAnimId = requestAnimationFrame(step);
}

function ocPad2(n) {
    return (n < 10 ? '0' : '') + n;
}

function ocRandomInterval(min, max) {
    return Math.floor(Math.random() * (max - min + 1) + min);
}

function ocGetCustomDashboardURL(status) {
    var raw = status && status.dashboard_custom_url ? String(status.dashboard_custom_url).trim() : '';
    if (!raw) return '';
    if (/[\x00-\x20\\<>"{}|^`\x7f-\uffff]/.test(raw) || /%(?![0-9a-f]{2})/i.test(raw)) return '';
    try {
        var parsed = new URL(raw);
        if ((parsed.protocol !== 'http:' && parsed.protocol !== 'https:') || !parsed.hostname || parsed.username || parsed.password) return '';
        return raw;
    } catch (e) {
        return '';
    }
}

function ocGetDashboardBaseURL(status) {
    var publicHost = status.db_foward_domain ? String(status.db_foward_domain).trim() : '';
    var embeddedPortMatch = publicHost.match(/\]:(\d+)(?:[\/?#]|$)/) || publicHost.match(/^(?:https?:\/\/)?[^:\/?#]+:(\d+)(?:[\/?#]|$)/i);
    var embeddedPort = embeddedPortMatch ? embeddedPortMatch[1] : '';
    var publicPort = status.db_foward_port ? String(status.db_foward_port).trim() : '';
    var validPublicPort = /^\d+$/.test(publicPort) && Number(publicPort) > 0 && Number(publicPort) <= 65535;
    var usePublic = !!(status.daip && window.location.hostname !== status.daip && publicHost);
    var rawHost = usePublic ? publicHost : window.location.hostname;
    var proto = usePublic && status.db_forward_ssl != 0 ? 'https:' : 'http:';
    var configuredPort = usePublic ? publicPort : status.cn_port;
    var parsed;

    try {
        parsed = new URL(/^https?:\/\//i.test(rawHost) ? rawHost : 'http://' + rawHost);
        if (!parsed.hostname || parsed.username || parsed.password) throw new Error('invalid dashboard host');
        var legacyPort = embeddedPort || parsed.port;
        parsed.protocol = proto;
        parsed.pathname = '/';
        parsed.search = '';
        parsed.hash = '';
        if (usePublic && validPublicPort) {
            parsed.port = String(configuredPort);
        } else if (usePublic && legacyPort) {
            parsed.port = legacyPort;
        } else if (usePublic) {
            parsed.port = proto === 'https:' ? '443' : '80';
        } else if (!usePublic && configuredPort && /^\d+$/.test(String(configuredPort)) && Number(configuredPort) > 0 && Number(configuredPort) <= 65535) {
            parsed.port = String(configuredPort);
        }
    } catch (e) {
        parsed = new URL('http://' + window.location.hostname);
        if (status.cn_port) parsed.port = status.cn_port;
        usePublic = false;
    }

    var effectivePort = parsed.port || (parsed.protocol === 'https:' ? '443' : '80');
    return { host: parsed.hostname, port: effectivePort, proto: parsed.protocol + '//', origin: parsed.origin, secret: status.dase || '', isPublic: usePublic };
}

// LuCI over https: the control panel API needs the same-origin proxy (nginx /oc-api/),
// the controller has no TLS listener and plain ws:// would be mixed content.
function ocGetDashboardApiOrigin(status) {
    var base = ocGetDashboardBaseURL(status);
    if (!base.isPublic && window.location.protocol === 'https:') {
        return 'https://' + window.location.host + '/oc-api';
    }
    return base.origin;
}

function ocGetDashboardWebSocketOrigin(status) {
    return ocGetDashboardApiOrigin(status).replace(/^http/, 'ws');
}

function ocGetDashboardLoginParams(base, clashCompatible) {
    var params = new URLSearchParams();
    params.set(clashCompatible ? 'host' : 'hostname', base.host);
    params.set('port', base.port);
    if (base.secret) params.set('secret', base.secret);
    return params;
}

function ocBuildExternalDashboardURL(status) {
    var customURL = ocGetCustomDashboardURL(status);
    if (!customURL) return '';

    var base = ocGetDashboardBaseURL(status);
    var clashCompatible = String(status.dashboard_custom_clash_compatible) === '1';
    var parsed = new URL(customURL);
    var params = ocGetDashboardLoginParams(base, clashCompatible);

    if (clashCompatible) {
        var compatHash = parsed.hash.substring(1);
        var compatSeparator = compatHash.indexOf('?');
        var compatParams = new URLSearchParams(compatSeparator === -1 ? '' : compatHash.substring(compatSeparator + 1));
        compatParams.delete('hostname');
        params.forEach(function(value, key) { compatParams.set(key, value); });
        parsed.hash = '#/?' + compatParams.toString();
    } else if (!parsed.hash) {
        parsed.searchParams.delete('host');
        params.forEach(function(value, key) { parsed.searchParams.set(key, value); });
    } else {
        var hash = parsed.hash.substring(1);
        var separator = hash.indexOf('?');
        var route = separator === -1 ? hash : hash.substring(0, separator);
        var hashParams = new URLSearchParams(separator === -1 ? '' : hash.substring(separator + 1));
        hashParams.delete('host');
        params.forEach(function(value, key) { hashParams.set(key, value); });
        parsed.hash = '#' + route + '?' + hashParams.toString();
    }
    return parsed.toString();
}

function ocBuildDashboardURL(status, uiPath, needsSetup) {
    var base = ocGetDashboardBaseURL(status);
    var url = base.origin + '/ui/' + uiPath;
    var params = ocGetDashboardLoginParams(base, uiPath === 'dashboard').toString();
    if (needsSetup) {
        url += '/#/setup?' + params;
    } else if (uiPath === 'yacd') {
        url += '/?' + params;
    } else if (uiPath === 'dashboard') {
        url += '/#/?' + params;
    }
    return url;
}

window.ocFullscreenActive = false;
window.ocMergeShowDifferences = true;
window.ocEditorHotkeysBound = false;
window.ocFullscreenPatch = null;

window.ocZoomLevels = [75, 90, 100, 110, 125, 150, 200];
window.ocCurrentZoom = 100;

// Enter fullscreen: patch ancestor stacking contexts so position:fixed can break
// out (clear the closest backdrop-filter, raise the outermost positioned z-index)
function ocEnterFullscreen(dom) {
    ocExitFullscreen();
    var patch = window.ocFullscreenPatch = {};
    var el = dom.parentNode;
    while (el && el !== document.body && el !== document.documentElement) {
        var cs = window.getComputedStyle(el);
        if (!patch.bfEl) {
            var bf = cs.backdropFilter || cs.webkitBackdropFilter;
            if (bf && bf !== 'none') {
                patch.bfEl = el;
                patch.bfOld = el.style.backdropFilter;
                el.style.backdropFilter = 'none';
            }
        }
        var pos = cs.position;
        var zi = cs.zIndex;
        if ((pos === 'relative' || pos === 'absolute' || pos === 'fixed' || pos === 'sticky') && zi !== 'auto') {
            patch.zEl = el;
            patch.zOld = el.style.zIndex;
        }
        el = el.parentNode;
    }
    if (patch.zEl) {
        patch.zEl.style.setProperty('z-index', '999999', 'important');
    }
}

function ocExitFullscreen() {
    var p = window.ocFullscreenPatch;
    if (!p) return;
    if (p.zEl) {
        if (p.zOld !== undefined && p.zOld !== '') {
            p.zEl.style.zIndex = p.zOld;
        } else {
            p.zEl.style.removeProperty('z-index');
        }
    }
    if (p.bfEl) {
        if (p.bfOld !== undefined && p.bfOld !== '') {
            p.bfEl.style.backdropFilter = p.bfOld;
        } else {
            p.bfEl.style.removeProperty('backdrop-filter');
        }
    }
    window.ocFullscreenPatch = null;
}

// Return the active editor: merge editor state, then the ConfigEditor modal,
// then CM6's own active editor
function ocGetActiveEditorInstance() {
    if (window.mergeEditorState && window.mergeEditorState.instance) {
        return window.mergeEditorState.instance;
    }
    if (window.ConfigEditor && window.ConfigEditor.editorInstance) {
        return window.ConfigEditor.editorInstance;
    }
    if (typeof CM6 !== 'undefined' && CM6.getActiveEditor) {
        return CM6.getActiveEditor();
    }
    return null;
}

// Apply the zoom-{level} class to .cm-editor elements (both panels of a MergeView)
function ocApplyZoom(instance, zoomLevel) {
    var doms = [];
    if (instance) {
        if (instance.a && instance.a.dom && instance.b && instance.b.dom) {
            doms = [instance.a.dom, instance.b.dom];
        } else if (instance.dom) {
            doms = [instance.dom];
        } else if (instance.classList && instance.classList.contains('cm-editor')) {
            doms = [instance];
        }
    }

    if (!doms.length) {
        var activeEl = document.activeElement;
        if (activeEl) {
            var ed = activeEl.closest('.cm-editor');
            if (ed) doms = [ed];
        }
    }
    if (!doms.length) return;

    doms.forEach(function(dom) {
        window.ocZoomLevels.forEach(function(level) {
            dom.classList.remove('zoom-' + level);
        });
        if (zoomLevel !== 100) {
            dom.classList.add('zoom-' + zoomLevel);
        }
    });
    window.ocCurrentZoom = zoomLevel;
}

// Zoom step helpers: return the new level without applying it
function ocZoomIn(currentZoom) {
    var cur = typeof currentZoom === 'number' ? currentZoom : window.ocCurrentZoom;
    var idx = window.ocZoomLevels.indexOf(cur);
    if (idx < window.ocZoomLevels.length - 1) {
        return window.ocZoomLevels[idx + 1];
    }
    return cur;
}

function ocZoomOut(currentZoom) {
    var cur = typeof currentZoom === 'number' ? currentZoom : window.ocCurrentZoom;
    var idx = window.ocZoomLevels.indexOf(cur);
    if (idx > 0) {
        return window.ocZoomLevels[idx - 1];
    }
    return cur;
}

function ocResetZoom() {
    return 100;
}

// Apply the CM6 editor themes and the highlight.js theme for the current dark mode
function ocApplyEditorTheme() {
    var isDark = document.documentElement.getAttribute('data-darkmode') === 'true';
    if (typeof CM6 !== 'undefined' && CM6.dispatchTheme) {
        var editors = document.querySelectorAll('.cm-editor');
        for (var j = 0; j < editors.length; j++) {
            var view = editors[j].cmView && editors[j].cmView.view;
            if (view) {
                try { CM6.dispatchTheme(view, isDark); } catch(e) {}
            }
        }
    }
    if (typeof CM6 !== 'undefined' && CM6.mirrorThemeScrollbar) {
        try { CM6.mirrorThemeScrollbar(); } catch(e) {}
    }
    if (typeof CM6 !== 'undefined' && CM6.switchHljsTheme) {
        CM6.switchHljsTheme(isDark);
    }
}

// Register the editor hotkeys once, in the capture phase so they beat CM6's own key
// handling. Ctrl+Wheel zoom needs a separate non-passive wheel listener.
function ocRegisterEditorHotkeys() {
    if (window.ocEditorHotkeysBound) return;
    window.ocEditorHotkeysBound = true;

    document.addEventListener('keydown', function(e) {
        if ((e.ctrlKey || e.metaKey) && (e.key === '=' || e.key === '+')) {
            var inst = ocGetActiveEditorInstance();
            if (inst) {
                e.preventDefault();
                var newZoom = ocZoomIn();
                ocApplyZoom(inst, newZoom);
            }
            return;
        }

        if ((e.ctrlKey || e.metaKey) && e.key === '-') {
            var inst = ocGetActiveEditorInstance();
            if (inst) {
                e.preventDefault();
                var newZoom = ocZoomOut();
                ocApplyZoom(inst, newZoom);
            }
            return;
        }

        if ((e.ctrlKey || e.metaKey) && e.key === '0') {
            var inst = ocGetActiveEditorInstance();
            if (inst) {
                e.preventDefault();
                var newZoom = ocResetZoom();
                ocApplyZoom(inst, newZoom);
            }
            return;
        }

        if (e.key === 'F11') {
            e.preventDefault();
            if (window.ocFullscreenActive) {
                var fsEl = document.getElementById('oc-fullscreen-active');
                if (fsEl && typeof CM6 !== 'undefined' && CM6.toggleFullscreen) {
                    CM6.toggleFullscreen(fsEl);
                }
                ocExitFullscreen();
                window.ocFullscreenActive = false;
                if (window.ConfigEditor) window.ConfigEditor.isFullscreen = false;
            } else {
                if (typeof CM6 !== 'undefined' && CM6.getActiveEditor && CM6.toggleFullscreen) {
                    var target = CM6.getActiveEditor();
                    if (target) {
                        ocEnterFullscreen(target);
                        window.ocFullscreenActive = !!CM6.toggleFullscreen(target);
                        if (window.ConfigEditor) window.ConfigEditor.isFullscreen = window.ocFullscreenActive;
                    }
                }
            }
            ocApplyEditorTheme();
            return;
        }

        if (e.key === 'F10' && window.mergeViewInstance && window.mergeViewInstance.reconfigure) {
            e.preventDefault();
            window.ocMergeShowDifferences = !window.ocMergeShowDifferences;
            window.mergeViewInstance.reconfigure({
                highlightChanges: window.ocMergeShowDifferences,
                gutter: window.ocMergeShowDifferences
            });
            if (window.mergeViewInstance.dom) {
                window.mergeViewInstance.dom.classList.toggle('oc-diff-hidden', !window.ocMergeShowDifferences);
            }
            return;
        }

        if (e.key === 'Escape' && window.ocFullscreenActive) {
            e.preventDefault();
            e.stopPropagation();
            var fsEl = document.getElementById('oc-fullscreen-active');
            if (fsEl && typeof CM6 !== 'undefined' && CM6.toggleFullscreen) {
                CM6.toggleFullscreen(fsEl);
            }
            ocExitFullscreen();
            window.ocFullscreenActive = false;
            if (window.ConfigEditor) window.ConfigEditor.isFullscreen = false;
            ocApplyEditorTheme();
        }
    }, true);

    document.addEventListener('wheel', function(e) {
        if (e.ctrlKey || e.metaKey) {
            if (e.target.closest && e.target.closest('#config-editor-overlay')) return;
            var inst = ocGetActiveEditorInstance();
            if (inst) {
                e.preventDefault();
                var newZoom = e.deltaY < 0 ? ocZoomIn() : ocZoomOut();
                ocApplyZoom(inst, newZoom);
            }
        }
    }, { passive: false });
}

function ocHideEmptyCbiElements() {
    var emptyEls = document.querySelectorAll('.cbi-section-table-titles, .cbi-section-table-descr, .cbi-section-descr');
    for (var i = 0; i < emptyEls.length; i++) {
        if (emptyEls[i].textContent.trim() === '') { emptyEls[i].style.display = 'none'; }
    }
}

// Tags the legacy cbi action buttons (.cbi-button inside the known id cells) with .oc so
// the shared variables and the footer-btn look in oc-common.css (.oc.cbi-button) apply;
// the host table also gets .oc-cbi-table so its fixed layout gives every button one width.
function ocWrapCbiActions() {
    var ids = ['Commit', 'Apply', 'Create', 'Back', 'Load_Config', 'Refresh',
        'Delete_Unused_Servers', 'Delete_Servers', 'Delete_Proxy_Provider', 'Delete_Groups', 'Delete_all',
        'proxy_mg', 'rule_mg', 'pro_mg'];
    for (var i = 0; i < ids.length; i++) {
        var btns = document.querySelectorAll('[id$="-' + ids[i] + '"] .cbi-button');
        for (var j = 0; j < btns.length; j++) {
            btns[j].classList.add('oc');
            var tbl = btns[j].closest('table');
            if (tbl) tbl.classList.add('oc-cbi-table');
        }
    }
}

// The add/remove tables are built as map-level CBI sections (tabs cannot hold a section),
// so they render below every tab; move each into the tab it belongs to. CBI keeps the
// active tab across add/remove/sort submits, so nothing else is needed to stay on it.
var ocTabSections = [
    ['lan_ac_traffic', 'lan_ac'],
    ['dns_servers', 'dns'],
    ['authentication', 'settings']
];

function ocMoveTabSections() {
    for (var i = 0; i < ocTabSections.length; i++) {
        var sec = document.getElementById('cbi-openclash-' + ocTabSections[i][0]);
        if (!sec || !sec.parentNode) continue;
        var scope = sec.closest('.cbi-map') || document;
        var tab = ocTabSections[i][1];
        var pane = document.getElementById('container.openclash.config.' + tab)
            || scope.querySelector('.cbi-tabcontainer[data-tab="' + tab + '"]');
        if (!pane || sec.parentNode === pane) continue;
        pane.appendChild(sec);
        // a pane whose only content was hidden options is dropped from the tab menu
        var item = scope.querySelector('.cbi-tabmenu li[data-tab="' + tab + '"]');
        if (item && item.style.display === 'none') item.style.display = '';
    }
}

function ocInitTabSections() {
    // other pages keep the stock behaviour: no DOM moves
    var found = false;
    for (var i = 0; i < ocTabSections.length; i++) {
        if (document.getElementById('cbi-openclash-' + ocTabSections[i][0])) { found = true; break; }
    }
    if (!found) return;

    ocMoveTabSections();
    // CBI builds the tab menu after this script runs, so repeat once it is in place
    setTimeout(ocMoveTabSections, 0);
}

var ocLoadingMap = typeof WeakMap !== 'undefined' ? new WeakMap() : (function(){
    var m = {};
    return {
        get: function(k) { return m[k.ocLid]; },
        set: function(k, v) { var id = '_ocl' + Math.random(); k.ocLid = id; m[id] = v; },
        delete: function(k) { delete m[k.ocLid]; }
    };
})();

function ocSpinner(className) {
    var el = document.createElement('span');
    el.className = 'loading-spinner' + (className ? ' ' + className : '');
    return el;
}

function ocSpinnerHtml(className) {
    return ocSpinner(className).outerHTML;
}

function ocSpinnerRow(text) {
    return '<span class="oc-spinner-row">' + ocSpinnerHtml() + '<span>' + text + '</span></span>';
}

function ocShowLoading(container, message, minHeight) {
    if (!container) return;
    if (ocLoadingMap.get(container)) return;
    var prevPos = container.style.position;
    var prevMinH = container.style.minHeight;
    container.style.position = 'relative';
    if (minHeight) container.style.minHeight = minHeight;
    var el = document.createElement('div');
    el.className = 'config-editor-loading';
    var label = document.createElement('span');
    label.textContent = message || 'Loading\u2026';
    el.appendChild(ocSpinner());
    el.appendChild(label);
    container.appendChild(el);
    ocLoadingMap.set(container, { el: el, prevPos: prevPos, prevMinH: prevMinH });
}

function ocHideLoading(container) {
    if (!container) return;
    var handle = ocLoadingMap.get(container);
    if (!handle) return;
    if (handle.el && handle.el.parentNode) handle.el.remove();
    container.style.position = handle.prevPos || '';
    if (handle.prevMinH !== undefined) {
        container.style.minHeight = handle.prevMinH;
    }
    ocLoadingMap.delete(container);
}

// Injects a stylesheet once; links already stamped by the template are kept as-is.
function ocLoadCss(url) {
    if (!url) return;
    if (!window.ocCssState) window.ocCssState = {};
    if (window.ocCssState[url]) return;
    var links = document.head.querySelectorAll('link[rel="stylesheet"]');
    for (var i = 0; i < links.length; i++) {
        if (links[i].getAttribute('href') === url) { window.ocCssState[url] = true; return; }
    }
    window.ocCssState[url] = true;
    var link = document.createElement('link');
    link.rel = 'stylesheet';
    link.href = url;
    document.head.appendChild(link);
}

function ocRequireScript(url, cb) {
    if (!url) return;
    if (!window.ocScriptState) { window.ocScriptState = {}; window.ocScriptWaiters = {}; }
    var state = window.ocScriptState[url];
    if (state === 2) { if (cb) cb(); return; }
    if (!window.ocScriptWaiters[url]) window.ocScriptWaiters[url] = [];
    if (cb) window.ocScriptWaiters[url].push(cb);
    if (state === 1) return;
    window.ocScriptState[url] = 1;
    var s = document.createElement('script');
    s.src = url;
    s.onload = function() {
        window.ocScriptState[url] = 2;
        var waiters = window.ocScriptWaiters[url] || [];
        window.ocScriptWaiters[url] = [];
        for (var i = 0; i < waiters.length; i++) {
            try { waiters[i](); } catch (e) {}
        }
    };
    s.onerror = function() {
        window.ocScriptState[url] = 0;
        // wake the waiters anyway so editors fall back to their textarea instead of keeping the overlay
        var failed = window.ocScriptWaiters[url] || [];
        window.ocScriptWaiters[url] = [];
        for (var i = 0; i < failed.length; i++) {
            try { failed[i](); } catch (e) {}
        }
    };
    document.head.appendChild(s);
}

// The theme wraps page content in a z-index stacking context, so every fixed overlay rendered
// inside it stays below the sidebar; re-host them directly under body (same host the AC dialogs use).
// Re-portalizing always moves the node to the end: equal z-index means the dialog opened last wins.
function ocPortalize(target) {
    var host = document.getElementById('oc-portal');
    if (!host) {
        host = document.createElement('div');
        host.id = 'oc-portal';
        host.className = 'oc';
        document.body.appendChild(host);
    }
    var list = target ? [target] : document.querySelectorAll('.config-upload-model-overlay, .select-popup:not(.select-popup-tab)');
    for (var i = 0; i < list.length; i++) {
        if (list[i]) host.appendChild(list[i]);
    }
    return host;
}

if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function() { ocPortalize(); });
} else {
    ocPortalize();
}

// Helpers shared by the config upload dialog and the overwrite module wizard.

function ocFormatSize(bytes) {
    var value = parseFloat(bytes);
    if (isNaN(value) || value < 0) return '—';
    var units = ['B', 'KB', 'MB', 'GB'];
    var i = 0;
    while (value >= 1024 && i < units.length - 1) {
        value = value / 1024;
        i++;
    }
    return (i === 0 ? String(Math.round(value)) : value.toFixed(1)) + ' ' + units[i];
}

var OC_DEFAULT_SUB_UA = 'auto';

// Escapes text for HTML text nodes and quoted attributes; shared by dialogs, guide and status views.
function ocEscapeHtml(value) {
    return String(value === undefined || value === null ? '' : value)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
}

// Single http(s) link: no whitespace and no "|" (multiple subscription links are joined with it).
function ocIsHttpUrl(url) {
    return /^https?:\/\/[^ \n|]+$/.test(String(url || '').trim());
}

// ocIsHttpUrl plus a dotted hostname, so half-typed hosts like "https://exa" do not pass.
function ocIsCompleteHttpUrl(url) {
    var value = String(url || '').trim();
    if (!ocIsHttpUrl(value)) return false;
    var host = value.slice(value.indexOf('//') + 2).split(/[/?#]/)[0];
    return host.indexOf('.') > 0;
}

// Parses one dedicated-module link line: url[#name=...][&ua=...].
function ocParseOverwriteLink(line) {
    var raw = String(line || '').trim();
    if (!raw) return null;
    var url = raw;
    var name = '';
    var ua = '';
    var hash = raw.indexOf('#');
    if (hash !== -1) {
        var candidate = raw.substring(0, hash);
        var parts = raw.substring(hash + 1).split('&');
        var found = false;
        for (var i = 0; i < parts.length; i++) {
            var eq = parts[i].indexOf('=');
            if (eq <= 0) continue;
            var key = parts[i].substring(0, eq);
            var value = parts[i].substring(eq + 1);
            if (!value) continue;
            if (key === 'name') {
                name = value;
                found = true;
            } else if (key === 'ua') {
                ua = value;
                found = true;
            }
        }
        if (found) {
            url = candidate;
        } else {
            name = '';
            ua = '';
        }
    }
    if (!url || /[\s|]/.test(url) || !/^https?:\/\//i.test(url)) return null;
    var rest = url.replace(/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//, '');
    if (!rest || rest.charAt(0) === '/') return null;
    return { url: url, name: name, ua: ua, raw: raw };
}

// Parses a multiline dedicated-module input into valid links and invalid lines.
function ocParseOverwriteLinks(text) {
    var result = { links: [], invalid: [] };
    if (!text) return result;
    var lines = String(text).replace(/\r/g, '').split('\n');
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (!line) continue;
        var parsed = ocParseOverwriteLink(line);
        if (parsed) result.links.push(parsed);
        else result.invalid.push(line);
    }
    return result;
}

// Extracts HTTP(S) URLs from a subscription address or dedicated-module input.
// Handles provider prefixes ("provider:HK,https://..."), newline/pipe/comma separated
// links and percent-encoded addresses while leaving pipes inside query values intact.
function ocExtractDedicatedUrls(input) {
    var out = [];
    if (!input) return out;

    function extractFromText(text) {
        var protocolRe = /https?:\/\//gi;
        var positions = [];
        var match;
        while ((match = protocolRe.exec(text)) !== null) positions.push(match.index);
        if (!positions.length) return false;
        for (var i = 0; i < positions.length; i++) {
            var start = positions[i];
            var end = i + 1 < positions.length ? positions[i + 1] : text.length;
            var url = text.substring(start, end).replace(/[\s|,]+$/, '').trim();
            if (url) out.push(url);
        }
        return true;
    }

    function appendChunk(chunk) {
        var text = String(chunk || '').trim();
        if (!text) return;
        var comma = text.indexOf(',');
        if (comma > 0) {
            var prefix = text.substring(0, comma);
            var rest = text.substring(comma + 1).trim();
            if (prefix && !/\s/.test(prefix) && !/:\/\//.test(prefix) && /^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//.test(rest)) {
                text = rest;
            }
        }
        if (!extractFromText(text) && /%[23][aA]/.test(text)) {
            try {
                var decoded = decodeURIComponent(text);
                if (decoded !== text) extractFromText(decoded);
            } catch (e) {}
        }
    }

    var lines = String(input).split(/\r?\n/);
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (!line) continue;
        var parts = line.split('|');
        var chunk = parts[0];
        for (var p = 1; p < parts.length; p++) {
            if (/^\s*(?:[^,\s]+,)?[a-zA-Z][a-zA-Z0-9+.-]*:\/\//.test(parts[p])) {
                appendChunk(chunk);
                chunk = parts[p];
            } else {
                chunk += '|' + parts[p];
            }
        }
        appendChunk(chunk);
    }
    return out;
}

// Derives a module name from the last path segment of a URL.
function ocDeriveModuleNameFromUrl(url) {
    var path = String(url || '').replace(/[?#].*$/, '').replace(/\/+$/, '');
    var name = path.substring(path.lastIndexOf('/') + 1);
    if (!name) return '';
    if (/%[0-9a-f]{2}/i.test(name)) {
        try { name = decodeURIComponent(name); } catch (e) {}
    }
    return name.trim();
}

// Global dedicated-module name resolution order:
// explicit #name= → subscription UCI/form name → subscription URL path → module URL path.
function ocResolveDedicatedModuleName(options) {
    var opts = options || {};
    var name = String(opts.explicit || '').trim();
    if (name) return name;
    name = String(opts.subscriptionName || '').trim();
    if (name) return name;
    var subscriptionUrl = String(opts.subscriptionUrl || '').trim();
    if (subscriptionUrl) {
        var urls = ocExtractDedicatedUrls(subscriptionUrl);
        name = ocDeriveModuleNameFromUrl(urls.length ? urls[0] : subscriptionUrl);
        if (name) return name;
    }
    return ocDeriveModuleNameFromUrl(opts.url || '');
}

function ocResolveSubscribeUa(selected, custom) {
    var ua = String(selected === undefined || selected === null ? '' : selected).trim();
    if (ua === 'custom') ua = String(custom || '').trim();
    return ua || OC_DEFAULT_SUB_UA;
}

// Builds url#name=<name>&ua=<ua>; values are kept raw because the shell/parser
// consumes the fragment fields directly and module names may contain spaces/CJK.
function ocBuildDedicatedLink(url, name, ua) {
    var cleanUrl = String(url || '').trim().split('#')[0];
    if (!cleanUrl) return '';
    var parts = [];
    if (name) parts.push('name=' + String(name).trim());
    if (ua) parts.push('ua=' + String(ua).trim());
    return parts.length ? cleanUrl + '#' + parts.join('&') : cleanUrl;
}

// Default backfill for the dedicated-module textarea: every extracted subscription
// URL carries #name= (page/UCI name or URL-derived) and &ua= (page UA or default).
function ocBuildDefaultDedicatedLinks(rawAddress, options) {
    var opts = options || {};
    var raw = String(rawAddress || '').trim();
    if (!raw) return '';
    var urls = ocExtractDedicatedUrls(raw);
    if (!urls.length) return raw;
    var subscriptionName = String(opts.subscriptionName || '').trim();
    var ua = ocResolveSubscribeUa(opts.ua, opts.customUa);
    var subscriptionUrl = opts.subscriptionUrl !== undefined ? opts.subscriptionUrl : raw;
    var lines = [];
    for (var i = 0; i < urls.length; i++) {
        var name = ocResolveDedicatedModuleName({
            subscriptionName: subscriptionName,
            subscriptionUrl: subscriptionUrl,
            url: urls[i]
        });
        lines.push(ocBuildDedicatedLink(urls[i], name, ua));
    }
    return lines.join('\n');
}

// MergeView options shared by the config editor and merge editor; defaults come from CM6.
function ocMergeViewOptions(extra) {
    var defaults = (window.CM6 && window.CM6.mergeDefaultConfig) || {};
    var options = {
        diffConfig: defaults.diffConfig || { scanLimit: 5000 },
        gutter: defaults.gutter !== false,
        revertControls: defaults.revertControls || 'b-to-a',
        collapseUnchanged: defaults.collapseUnchanged || false
    };
    if (extra) {
        for (var key in extra) {
            if (Object.prototype.hasOwnProperty.call(extra, key)) options[key] = extra[key];
        }
    }
    return options;
}

// Wires a .upload-zone: click opens the picker, drag&drop selects, both hand the file to onSelect.
// canPick blocks picking while busy or on the other tab and also gates the dragover highlight.
function ocBindUploadZone(zone, input, options) {
    if (!zone || !input) return;
    var opts = options || {};
    function canPick() {
        return !opts.canPick || opts.canPick();
    }
    function pick(file) {
        if (opts.onSelect) opts.onSelect(file);
    }
    zone.addEventListener('click', function() {
        if (canPick()) input.click();
    });
    input.addEventListener('change', function(e) {
        if (e.target.files.length > 0) pick(e.target.files[0]);
    });
    zone.addEventListener('dragover', function(e) {
        e.preventDefault();
        if (canPick()) zone.classList.add('dragover');
    });
    zone.addEventListener('dragleave', function(e) {
        e.preventDefault();
        zone.classList.remove('dragover');
    });
    zone.addEventListener('drop', function(e) {
        e.preventDefault();
        zone.classList.remove('dragover');
        if (canPick() && e.dataTransfer && e.dataTransfer.files.length > 0) pick(e.dataTransfer.files[0]);
    });
}

// Shows the chosen file on a .upload-zone or resets it to the idle state; opts.empty is the
// idle secondary text (the zone itself is styled per source kind).
function ocSetUploadZoneFile(zone, file, opts) {
    if (!zone) return;
    var options = opts || {};
    var primary = zone.querySelector('.upload-primary');
    var secondary = zone.querySelector('.upload-secondary');
    if (file) {
        zone.classList.add('has-file');
        if (primary) primary.textContent = '<%:File selected:%> ' + file.name;
        if (secondary) secondary.textContent = '<%:Size:%> ' + ocFormatSize(file.size);
    } else {
        zone.classList.remove('has-file');
        if (primary) primary.textContent = options.pick || '<%:Click to select file or drag and drop%>';
        if (secondary && options.empty) secondary.textContent = options.empty;
    }
}

function ocCreateProgressBar(container, fill, text) {
    var timer = null;
    var value = 0;
    function stop() {
        if (timer) {
            clearInterval(timer);
            timer = null;
        }
    }
    function render(label, percent) {
        if (fill) fill.style.width = percent + '%';
        if (text) text.textContent = label + ' ' + percent + '%';
    }
    return {
        start: function(label) {
            stop();
            value = 0;
            if (container) container.classList.remove('oc-hidden');
            render(label, 0);
            timer = setInterval(function() {
                if (value < 90) {
                    value += Math.random() * 15;
                    render(label, Math.floor(Math.min(value, 90)));
                }
            }, 100);
        },
        done: function(label) {
            stop();
            render(label, 100);
        },
        fail: function(label) {
            stop();
            render(label, 0);
        },
        set: function(label, percent) {
            stop();
            value = Math.max(0, Math.min(100, percent));
            render(label, Math.floor(value));
        },
        bytes: function(label, received) {
            if (text) text.textContent = label + ' ' + ocFormatSize(received);
        },
        hide: function() {
            stop();
            if (container) container.classList.add('oc-hidden');
            if (fill) fill.style.width = '0%';
        }
    };
}

// Feeds transfer progress to a progress bar: percent when Content-Length is known,
// otherwise cumulative byte text.
function ocProgressBarUpdater(bar, label) {
    return function(received, total) {
        if (!bar) return;
        received = Number(received) || 0;
        total = Number(total) || 0;
        if (total > 0) bar.set(label, received * 100 / total);
        else bar.bytes(label, received);
    };
}

// Posts a form and reads the NDJSON reply: progress lines feed onProgress, the first other
// object resolves the promise (a plain JSON reply resolves the same way).
function ocPostNdjson(url, formData, onProgress) {
    return new Promise(function(resolve) {
        var settled = false;
        function finish(data) {
            if (settled) return;
            settled = true;
            resolve(data);
        }
        function handleLine(line, xhr) {
            if (ApiCredentialManager.isAuthFailure(xhr)) return;
            var trimmed = line.trim();
            if (trimmed.charAt(0) !== '{') return;
            var data;
            try {
                data = JSON.parse(trimmed);
            } catch (e) {
                return;
            }
            if (data.type === 'progress') {
                if (onProgress) onProgress(data.received || 0, data.total || 0);
            } else {
                finish(data);
            }
        }
        ApiCredentialManager.stream('POST', url, formData, {
            onLine: handleLine,
            onLoad: function() { finish(null); },
            onError: function() { finish(null); },
            onTimeout: function() { finish(null); },
            onAbort: function() { finish(null); }
        }, { ocAllowInvalid: true, ocPriority: 1, ocLane: 'stream' });
    });
}

// Posts a form through XHR so upload.onprogress can drive the same progress bar as downloads.
// Resolves {status, ok, data} for any HTTP reply; rejects only on network failure.
function ocPostFormWithProgress(url, formData, onProgress, options) {
    return new Promise(function(resolve, reject) {
        options = options || {};
        var timeout = Number(options.timeout);
        if (!isFinite(timeout) || timeout <= 0) timeout = 300000;
        var opts = ocXhrRequestOptions({ ocAllowInvalid: true, ocPriority: 1, ocLane: 'stream', timeout: timeout });
        var opened = ocXhrOpenRequest(ApiCredentialManager, 'POST', url, formData, opts, { requestedWith: true });
        var req = opened.xhr;
        if (req.upload && onProgress) {
            req.upload.onprogress = function(e) {
                if (e.lengthComputable) onProgress(e.loaded, e.total);
                else onProgress(e.loaded || 0, 0);
            };
        }
        req.onload = function() {
            var data = null;
            try { data = JSON.parse(req.responseText || 'null'); } catch (e) {}
            resolve({
                status: req.status,
                ok: req.status >= 200 && req.status < 300,
                data: data,
                authBlocked: !!req.ocAuthBlocked
            });
        };
        req.onerror = function() { reject(new Error('Network error')); };
        req.onabort = function() { reject(new Error('Aborted')); };
        req.ontimeout = function() { reject(new Error('<%:Timeout%>')); };
        req.send(opened.body);
    });
}

// Contract: never-visible containers are never created and repeated queue
// calls for the same container are ignored. The fallback timer covers
// documents whose rendering is throttled while hidden (IntersectionObserver
// never fires there).
function ocQueueEditor(container, factory, onReady) {
    if (!container || typeof factory !== 'function') return;
    if (container.ocQueueStarted) return;
    container.ocQueueStarted = true;
    var started = false;
    function start() {
        if (started) return;
        started = true;
        ocRequireCM6(function() {
            var view = null;
            var failed = false;
            try { view = factory(); } catch (e) { failed = true; if (window.console) console.error(e); }
            if (failed) ocEditorFallback(container.querySelector('textarea'));
            if (view && typeof onReady === 'function') {
                try { onReady(view); } catch (e) {}
            }
        });
    }
    function fallbackCheck() {
        if (started || document.visibilityState !== 'visible') return;
        var cs = getComputedStyle(container);
        if (cs.display === 'none' || (container.offsetParent === null && cs.position !== 'fixed')) return;
        start();
    }
    if (!window.IntersectionObserver || !container.isConnected) { start(); return; }
    var io = new IntersectionObserver(function(entries) {
        for (var i = 0; i < entries.length; i++) {
            if (entries[i].isIntersecting) { io.disconnect(); start(); return; }
        }
    }, { rootMargin: '320px 0px' });
    io.observe(container);
    var fallbackTimer = setTimeout(function() {
        fallbackCheck();
        if (!started) document.addEventListener('visibilitychange', onVisibilityChange);
    }, 4000);
    function onVisibilityChange() {
        if (started) {
            document.removeEventListener('visibilitychange', onVisibilityChange);
            return;
        }
        fallbackCheck();
    }
}

// textarea fallback for a failed CM6 bundle or editor factory: show it again
// instead of leaving the loading overlay behind
function ocEditorFallback(id) {
    if (!id || !id.parentNode) return;
    var container = id.parentNode;
    id.style.display = '';
    if (!container.querySelector('.oc-editor-fallback')) {
        var box = document.createElement('div');
        box.className = 'oc-editor-fallback';
        box.textContent = '<%:Editor failed to load, showing the plain text box%>';
        container.insertBefore(box, id);
    }
    ocHideLoading(container);
}

var OC_EDITOR_STREAM_MARKER = 'oc-editor-streamed';

function ocStreamEditorOnSubmit(id) {
    if (!id || !id.form || id.form.ocStreamEditor) return;
    var form = id.form;
    form.ocStreamEditor = true;
    form.enctype = 'multipart/form-data';

    var input = document.createElement('input');
    input.type = 'file';
    input.name = 'oc_editor_content';
    input.style.display = 'none';
    form.appendChild(input);

    form.addEventListener('submit', function() {
        try {
            var dt = new DataTransfer();
            dt.items.add(new File([id.value], 'content.yaml', { type: 'text/plain' }));
            input.files = dt.files;
            id.value = OC_EDITOR_STREAM_MARKER;
        } catch (e) {
            input.parentNode.removeChild(input);
        }
    });
}

// Single source for the F10/F11/Esc key hint line shared by the config editors.
function ocEditorHelpHtml(withCompare) {
    var html = '<%:Press%>' + (withCompare ? ' <b class="oc-kbd">F10</b> <%:to toggle differences,%>' : '') +
        ' <b class="oc-kbd">F11</b> <%:for fullscreen,%> <b class="oc-kbd">Esc</b> <%:to exit fullscreen,%>' +
        ' <b class="oc-kbd">Ctrl + <%:Mouse Wheel%></b> <%:to zoom%>';
    return html;
}

// Compare/restore icon markup shared by the config and merge editor toolbars.
function ocEditorIcons(size) {
    var n = size || 18;
    return {
        SVG_COMPARE: '<svg width="' + n + '" height="' + n + '"><use href="#oc-icon-compare"/></svg>',
        SVG_RESTORE: '<svg width="' + n + '" height="' + n + '"><use href="#oc-icon-restore"/></svg>'
    };
}

// Load an external script (and its optional companion stylesheet) once the anchor
// element approaches the viewport (320px margin). Used for below-the-fold bundles
// whose UI lives further down the page.
function ocLazyScriptOnView(el, url, cssUrl) {
    if (!el || !url) return;
    if (!window.IntersectionObserver) { ocLoadCss(cssUrl); ocRequireScript(url); return; }
    var io = new IntersectionObserver(function(entries) {
        for (var i = 0; i < entries.length; i++) {
            if (entries[i].isIntersecting) { io.disconnect(); ocLoadCss(cssUrl); ocRequireScript(url); return; }
        }
    }, { rootMargin: '320px 0px' });
    io.observe(el);
}

// Log stream over Server-Sent Events. The server sends the run as named events:
// session (identity plus how old its first line is), line, end (duration) and done.
// Every line carries "<session token>-<line index>"; a reconnect replays the file from
// the top (uhttpd drops the Last-Event-ID header, nginx forwards it), so the index also
// lets this side skip what was already shown.
// opts: { url, script, probe, fresh, initialMessage, maxWaitMs, finishDelayMs,
//         display(text), onSession(info), onEnd(duration), onFinish(), onTimeout() }
function ocCreateLogStream(opts) {
    var source = null;
    var started = false;
    var stopped = false;
    var endStamp = 0;
    var doneTimer = null;
    var maxWaitTimer = null;
    var authProbeTried = false;
    var sessionSeen = false;
    var sessionToken = null;
    var sessionAge = 0;
    var sessionOrigin = 0;
    var sessionEnd = null;
    var shownIndex = -1;
    var params = ['sse=1'];
    if (opts.script) params.push('script=' + encodeURIComponent(opts.script));
    if (opts.probe) params.push('probe=1');
    if (opts.fresh) params.push('fresh=1');
    var streamUrl = opts.url + '?' + params.join('&');

    function teardown() {
        if (doneTimer) { clearTimeout(doneTimer); doneTimer = null; }
        if (maxWaitTimer) { clearTimeout(maxWaitTimer); maxWaitTimer = null; }
        if (source) {
            try { source.close(); } catch (e) {}
            source = null;
        }
    }

    function finish() {
        if (stopped) return;
        stopped = true;
        teardown();
        if (opts.onFinish) opts.onFinish();
    }

    function openStream() {
        if (stopped) return;
        if (!window.EventSource) { finish(); return; }
        var src = new EventSource(streamUrl);
        source = src;
        src.addEventListener('session', function(e) {
            if (stopped) return;
            var info = {};
            try { info = JSON.parse(e.data || '{}'); } catch (err) {}
            var token = String(info.token || '');
            var isNew = sessionToken !== token || !!info.reset;
            sessionToken = token;
            sessionAge = Number(info.age) || 0;
            sessionOrigin = Date.now() - sessionAge * 1000;
            sessionSeen = true;
            if (isNew) {
                sessionEnd = null;
                shownIndex = -1;
            }
            if (opts.onSession) opts.onSession({ token: token, age: sessionAge, reset: isNew });
        });
        src.addEventListener('line', function(e) {
            if (stopped) return;
            // a replayed line repeats an id the viewer already has
            var idMatch = String(e.lastEventId || '').match(/-(\d+)$/);
            var index = idMatch ? Number(idMatch[1]) : null;
            if (index !== null && index <= shownIndex) return;
            if (index !== null) shownIndex = index;
            // the server streams the script output verbatim, phrases are looked up here
            opts.display(ocTranslateLogLine(e.data));
        });
        src.addEventListener('end', function(e) {
            if (stopped) return;
            var info = {};
            try { info = JSON.parse(e.data || '{}'); } catch (err) {}
            sessionEnd = Number(info.duration) || 0;
            if (opts.onEnd) opts.onEnd(sessionEnd);
        });
        src.addEventListener('done', function() {
            if (stopped) return;
            if (!endStamp) endStamp = Date.now();
            // close first: the browser would otherwise reconnect while the callers settle,
            // and a finished run has nothing left to read
            if (source) {
                try { source.close(); } catch (e) {}
                source = null;
            }
            if (!doneTimer) doneTimer = setTimeout(finish, opts.finishDelayMs || 10000);
        });
        src.onopen = function() {
            authProbeTried = false;
        };
        src.onerror = function() {
            if (stopped || source !== src) return;
            // EventSource hides the HTTP status. Probe a tiny LuCI endpoint once per
            // connection so an expired session raises the shared toast and stops the
            // stream instead of reconnecting silently into a login page.
            if (!authProbeTried && typeof ApiCredentialManager !== 'undefined' && typeof ApiCredentialManager.probeSession === 'function') {
                authProbeTried = true;
                ApiCredentialManager.probeSession(function(authFailed) {
                    if (authFailed && !stopped) finish();
                });
            }
            // CLOSED means the server answered with an error status or a foreign content
            // type; retrying that would hammer the device, so stop instead of looping
            if (src.readyState === 2) finish();
        };
    }

    return {
        start: function() {
            if (stopped || started) return;
            started = true;
            if (opts.maxWaitMs && !maxWaitTimer) {
                maxWaitTimer = setTimeout(function() {
                    maxWaitTimer = null;
                    if (stopped) return;
                    stopped = true;
                    teardown();
                    if (opts.onTimeout) opts.onTimeout();
                }, opts.maxWaitMs);
            }
            // the first lines must not show up in the source language and then switch, so
            // the stream waits for the phrase catalog; a slow fetch only delays it briefly
            var began = false;
            function begin() {
                if (began || stopped) return;
                began = true;
                openStream();
                if (opts.initialMessage) opts.display(opts.initialMessage);
            }
            ocI18nReady(begin);
            if (!began) setTimeout(begin, 2000);
        },
        abort: function() {
            if (stopped) return;
            stopped = true;
            teardown();
        },
        isRunning: function() { return !stopped; },
        endTime: function() { return endStamp; },
        hasSession: function() { return sessionSeen; },
        sessionStart: function() { return sessionOrigin; },
        sessionAge: function() { return sessionAge; },
        sessionEnd: function() { return sessionEnd; }
    };
}

window.ocCopyToClipboard = function(text, btnElement, failMessage) {
    ocCopyText(text).then(function(ok) {
        if (ok) ocShowCopySuccess(btnElement);
        else if (failMessage) prompt(failMessage, text);
    });
};

// Shared clipboard helper: Promise<boolean>, clipboard API first with execCommand fallback.
function ocCopyText(text) {
    return new Promise(function(resolve) {
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).then(function() {
                resolve(true);
            }, function() {
                resolve(ocFallbackCopy(text));
            });
            return;
        }
        resolve(ocFallbackCopy(text));
    });
}

function ocShowCopySuccess(element) {
    if (!element) return;
    var origHTML = element.innerHTML;
    element.innerHTML = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"></polyline></svg>';
    element.classList.add('copy-success');
    setTimeout(function() {
        element.innerHTML = origHTML;
        element.classList.remove('copy-success');
    }, 1500);
}

function ocFallbackCopy(text) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.style.cssText = 'position:fixed;top:0;left:0;opacity:0';
    document.body.appendChild(ta);
    ta.select();
    var ok = false;
    try { ok = document.execCommand('copy'); } catch(e) {}
    document.body.removeChild(ta);
    return ok;
}

// Saves a blob through a throwaway anchor; callers that hand the browser a large file
// pass revokeDelayMs so the URL outlives the click.
function ocDownloadBlob(blob, filename, revokeDelayMs) {
    var url = URL.createObjectURL(blob);
    var link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.style.display = 'none';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    if (revokeDelayMs) {
        setTimeout(function() { URL.revokeObjectURL(url); }, revokeDelayMs);
        return;
    }
    URL.revokeObjectURL(url);
}

function ocSetBtnLoading(btn, loading) {
    var svg = btn.querySelector('svg');
    if (loading) {
        if (svg && !btn.dataset.ocSvgHtml) {
            btn.dataset.ocSvgHtml = svg.outerHTML;
            btn.replaceChild(ocSpinner('oc-btn-spinner'), svg);
        }
        btn.disabled = true;
    } else {
        btn.disabled = false;
        if (btn.dataset.ocSvgHtml) {
            var holder = document.createElement('span');
            holder.innerHTML = btn.dataset.ocSvgHtml;
            var newSvg = holder.firstChild;
            var cur = btn.querySelector('.loading-spinner');
            if (cur && newSvg) {
                btn.replaceChild(newSvg, cur);
            }
            delete btn.dataset.ocSvgHtml;
        }
    }
}

// Toggle a button's spinner and swap its label while an action runs; the original
// label is kept in ocBtnOriginalText so showing it again needs no second parameter.
function ocSetBtnBusy(btn, busy, busyText) {
    if (!btn) return;
    var btnText = btn.querySelector('span:not(.loading-spinner)');
    if (busy) {
        if (btnText && !btn.dataset.ocBtnOriginalText) {
            btn.dataset.ocBtnOriginalText = btnText.textContent;
        }
        if (btnText && busyText) { btnText.textContent = busyText; }
        ocSetBtnLoading(btn, true);
    } else {
        ocSetBtnLoading(btn, false);
        if (btnText && btn.dataset.ocBtnOriginalText) {
            btnText.textContent = btn.dataset.ocBtnOriginalText;
            delete btn.dataset.ocBtnOriginalText;
        }
    }
}

// bottom-right transient toasts; the stack element carries .oc itself so it keeps the
// theme variables on pages without a common .oc root wrapper.
// Toast whitelist: the client page (status.js/config_edit.js/oixcloud.htm) and the log page;
// other pages use inline status feedback instead
function ocToast(message, kind) {
    if (!message) return null;
    message = String(message).replace(/\s*[:：]\s*$/, '');
    var stack = document.getElementById('ocToastStack');
    if (!stack) {
        stack = document.createElement('div');
        stack.id = 'ocToastStack';
        stack.className = 'oc oc-toast-stack';
        stack.setAttribute('role', 'region');
        stack.setAttribute('aria-label', 'Notifications');
        document.body.appendChild(stack);
    }
    stack.style.bottom = ocToastClearance() + 'px';
    if (kind !== 'success' && kind !== 'error') kind = 'info';
    var icons = {
        success: '<polyline points="20 6 9 17 4 12"></polyline>',
        error: '<line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line>',
        info: '<circle cx="12" cy="12" r="9"></circle><line x1="12" y1="11" x2="12" y2="16"></line><line x1="12" y1="8" x2="12" y2="8.01"></line>'
    };
    var toast = document.createElement('div');
    toast.className = 'oc-toast oc-toast-' + kind;
    toast.setAttribute('role', 'status');
    toast.innerHTML = '<span class="oc-toast-badge"><svg class="oc-toast-icon" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">' + icons[kind] + '</svg></span><span class="oc-toast-text"></span>';
    toast.querySelector('.oc-toast-text').textContent = message;
    stack.appendChild(toast);
    while (stack.children.length > 4) stack.removeChild(stack.firstChild);
    var dismissed = false;
    function dismiss() {
        if (dismissed) return;
        dismissed = true;
        toast.classList.add('oc-toast-out');
        setTimeout(function() {
            if (toast.parentNode) toast.parentNode.removeChild(toast);
        }, 190);
    }
    toast.addEventListener('click', dismiss);
    setTimeout(dismiss, 3200);
    return toast;
}

// ApiCredentialManager guards the LuCI login session only; the oixCloud token is checked
// separately by OixAuth below. LuCI marks an expired session with HTTP 403 and
// X-LuCI-Login-Required: yes (the header its own request interceptor consumes); older
// LuCI returns the login page without that header, so its HTML markers stay as fallback.
// A LuCI session failure latches fail() once (single toast, polling pause, invalid
// listeners) until reset() follows a fresh login.
// The manager is the single LuCI request entry: XHR.get/post/poll, native XHR created by
// ApiCredentialManager.xhr() and fetch() share the gate, stream-aware scheduler and
// visibility-aware poll control. When invalid, managed LuCI calls are skipped with a
// synthetic 403 response (ocAuthBlocked + generic error body) unless allowInvalid/
// ocAllowInvalid opts out; external requests never wait on the credential state. Shared
// options for xhr()/fetch(): ocAllowInvalid bypasses the gate for recovery/public calls,
// ocPriority orders queued normal requests (0 urgent login, 1 UI action, 2 default,
// 3 background), and ocLane "stream" bypasses the normal concurrency cap for long-lived
// NDJSON/log/backup streams. common.js is included by several templates on one page, so the
// instance lives on window to keep the latch, toast dedupe, scheduler and single XHR wrapper
// across those re-executions.

var OC_XHR_EVENT_TYPES = ['readystatechange', 'loadstart', 'progress', 'load', 'loadend', 'error', 'timeout', 'abort'];
var OC_AUTH_BODY_LIMIT = 65536; // caps 403 bodies read to detect the legacy login page
var OC_XHR_SLOT_TIMEOUT_MS = 120000; // frees a normal slot when LuCI never reports completion
var OC_LOCATION_ORIGIN = (function() {
    var loc = window.location;
    return (loc && loc.origin) || (loc ? loc.protocol + '//' + loc.host : '');
})();

function ocAbortError() {
    try {
        if (typeof DOMException === 'function') return new DOMException('The operation was aborted.', 'AbortError');
    } catch (e) {}
    var error = new Error('The operation was aborted.');
    error.name = 'AbortError';
    return error;
}

var OC_DEFAULT_REQUEST_OPTIONS = {
    ocAllowInvalid: undefined,
    ocPriority: undefined,
    ocLane: undefined,
    timeout: undefined
};

function ocXhrRequestOptions(options) {
    if (!options) return OC_DEFAULT_REQUEST_OPTIONS;
    var allowInvalid = options.ocAllowInvalid !== undefined ? options.ocAllowInvalid : options.allowInvalid;
    var priority = options.ocPriority !== undefined ? options.ocPriority : options.priority;
    var lane = options.ocLane !== undefined ? options.ocLane : options.lane;
    var timeout = options.timeout !== undefined ? options.timeout : options.ocTimeout;
    return {
        ocAllowInvalid: allowInvalid === undefined ? undefined : !!allowInvalid,
        ocPriority: typeof priority === 'number' ? priority : undefined,
        ocLane: lane ? String(lane) : undefined,
        timeout: typeof timeout === 'number' && timeout > 0 ? timeout : undefined
    };
}

function ocXhrQuery(data) {
    if (data == null) return '';
    if (typeof data === 'string') return data;
    if (typeof URLSearchParams !== 'undefined' && data instanceof URLSearchParams) return data.toString();
    if (typeof data !== 'object') return '';
    return Object.keys(data).map(function(key) {
        var value = data[key];
        if (value == null) return '';
        if (typeof value === 'object' && !(typeof Blob !== 'undefined' && value instanceof Blob)) value = JSON.stringify(value);
        return encodeURIComponent(key) + '=' + encodeURIComponent(value);
    }).filter(function(part) { return part !== ''; }).join('&');
}

function ocXhrBaseUrl(url) {
    var text = String(url || '');
    var first = text.charAt(0);
    if (first === '/') return text.indexOf('//') === 0 ? text : OC_LOCATION_ORIGIN + text;
    var colon = text.indexOf(':');
    if (colon > 0) {
        var slash = text.indexOf('/');
        if (/[a-z]/i.test(first) && (slash < 0 || slash > colon)) return text;
    }
    return OC_LOCATION_ORIGIN + '/cgi-bin/luci/' + text.replace(/^\/+/, '');
}

function ocXhrUrl(url, data) {
    var target = ocXhrBaseUrl(url);
    var query = ocXhrQuery(data);
    query += (query ? '&' : '') + '_=' + Date.now();
    return target + (target.indexOf('?') >= 0 ? '&' : '?') + query;
}

function ocXhrJsonResponse(xhr) {
    var contentType = '';
    try { contentType = xhr.getResponseHeader('Content-Type') || ''; } catch (e) {}
    if (!/^application\/json\b/i.test(contentType)) return null;
    try { return JSON.parse(xhr.responseText); } catch (e) { return null; }
}

// Sub-info answers carrying starting/retryable are transient service states, not a
// deterministic "no subscription" result; callers must keep the skeleton and retry soon.
function ocSubInfoIsTransient(xhr, data) {
    return !!(xhr && data && (data.starting === true || data.retryable === true));
}

// One managed XHR creation path for normal requests, streams, downloads and uploads.
function ocXhrOpenRequest(manager, method, url, data, opts, config) {
    config = config || {};
    var xhr = manager.xhr({
        ocAllowInvalid: opts.ocAllowInvalid,
        ocPriority: opts.ocPriority,
        ocLane: opts.ocLane || config.ocLane
    });
    if (opts.timeout) xhr.timeout = opts.timeout;
    var isPost = method === 'POST';
    var isForm = isPost && typeof FormData !== 'undefined' && data instanceof FormData;
    var body = null;
    var target;
    if (isPost) {
        target = ocXhrBaseUrl(url);
        body = isForm ? data : ocXhrQuery(data);
    } else if (data != null) {
        target = ocXhrUrl(url, data);
    } else {
        target = config.cacheBust ? ocXhrUrl(url, null) : ocXhrBaseUrl(url);
    }
    xhr.open(method, target, true);
    if (isPost && !isForm) xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
    if (config.requestedWith) xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
    return { xhr: xhr, body: body };
}

// Native XHR facade for uploads, downloads and NDJSON streams: the native request is only
// opened when the scheduler grants a slot, and done/state events still fire on the same wrapper
// so existing progress parsers and abort cleanup keep working unchanged.
function OcManagedXhr(manager, options) {
    this.ocManager = manager;
    this.ocOptions = ocXhrRequestOptions(options);
    this.ocNative = null;
    this.ocUpload = { onprogress: null };
    this.ocHandlers = {};
    this.ocListeners = {};
    this.ocHeaders = [];
    this.ocMethod = '';
    this.ocUrl = '';
    this.ocAsync = true;
    this.ocUser = undefined;
    this.ocPassword = undefined;
    this.ocBody = null;
    this.ocResponseTypeValue = '';
    this.ocTimeoutValue = 0;
    this.ocWithCredentialsValue = false;
    this.ocMimeType = null;
    this.ocOpened = false;
    this.ocStarted = false;
    this.ocSent = false;
    this.ocBlocked = false;
    this.ocBlockedState = null;
    this.ocBlockedTimer = null;
    this.ocBlockedDone = false;
    this.ocAborted = false;
    this.ocRelease = null;
    this.ocSlotTimer = null;
    this.ocTask = null;
    this.ocAuthPayload = null;
    this.ocAuthText = '';
    this.ocInspected = false;
}

OcManagedXhr.prototype = {
    constructor: OcManagedXhr,

    ocEmit: function(type, event) {
        var evt = event || { type: type, target: this };
        var handler = this.ocHandlers[type];
        if (typeof handler === 'function') handler.call(this, evt);
        var listeners = this.ocListeners[type];
        if (!listeners || !listeners.length) return;
        listeners = listeners.slice();
        for (var i = 0; i < listeners.length; i++) listeners[i].call(this, evt);
    },

    ocReleaseSlot: function() {
        if (this.ocSlotTimer) {
            clearTimeout(this.ocSlotTimer);
            this.ocSlotTimer = null;
        }
        if (!this.ocRelease) return;
        var release = this.ocRelease;
        this.ocRelease = null;
        release();
    },

    ocEnsureNative: function() {
        if (this.ocNative) return this.ocNative;
        var native = new window.XMLHttpRequest();
        var self = this;
        this.ocNative = native;
        OC_XHR_EVENT_TYPES.forEach(function(type) {
            native.addEventListener(type, function(event) {
                if ((type === 'load' || (type === 'readystatechange' && native.readyState === 4)) && !self.ocBlocked) {
                    self.ocInspectNative();
                }
                if (type === 'loadend') self.ocReleaseSlot();
                self.ocEmit(type, event);
            });
        });
        if (native.upload && typeof this.ocUpload.onprogress === 'function') {
            native.upload.onprogress = this.ocUpload.onprogress;
        }
        return native;
    },

    ocApplyOpen: function() {
        var native = this.ocEnsureNative();
        native.open(this.ocMethod, this.ocUrl, this.ocAsync, this.ocUser, this.ocPassword);
        if (this.ocMimeType) native.overrideMimeType(this.ocMimeType);
        if (this.ocResponseTypeValue) native.responseType = this.ocResponseTypeValue;
        if (this.ocTimeoutValue) native.timeout = this.ocTimeoutValue;
        if (this.ocWithCredentialsValue) native.withCredentials = true;
        for (var i = 0; i < this.ocHeaders.length; i++) {
            native.setRequestHeader(this.ocHeaders[i][0], this.ocHeaders[i][1]);
        }
    },

    ocInspectNative: function() {
        // Login page markers sit near the end of the document, so only small bodies are decoded.
        if (this.ocInspected || !this.ocManager.isLuciUrl(this.ocUrl)) return;
        this.ocInspected = true;
        try {
            var native = this.ocNative;
            if (native.status !== 403) return;
            var contentType = '';
            var loginRequired = '';
            try { contentType = native.getResponseHeader('Content-Type') || ''; } catch (e) {}
            try { loginRequired = native.getResponseHeader('X-LuCI-Login-Required') || ''; } catch (e) {}
            if (this.ocManager.isLoginRequiredHeader(loginRequired)) {
                this.ocAuthPayload = this.ocManager.inspectAuthResponse(403, null, contentType, loginRequired);
            } else if (this.ocResponseTypeValue === 'json' || this.ocResponseTypeValue === 'blob') {
                this.ocAuthPayload = this.ocManager.inspectAuthResponse(403, null, contentType);
            } else if (this.ocResponseTypeValue === 'arraybuffer') {
                if (native.response && typeof Uint8Array !== 'undefined') {
                    var bytes = new Uint8Array(native.response);
                    if (bytes.length <= OC_AUTH_BODY_LIMIT) {
                        var binaryText = '';
                        for (var i = 0; i < bytes.length; i++) binaryText += String.fromCharCode(bytes[i]);
                        this.ocAuthPayload = this.ocManager.inspectAuthResponse(403, binaryText, contentType);
                    }
                }
            } else if (!this.ocResponseTypeValue || this.ocResponseTypeValue === 'text') {
                this.ocAuthPayload = this.ocManager.inspectAuthResponse(403, native.responseText, contentType);
            }
            if (this.ocAuthPayload) this.ocAuthText = JSON.stringify(this.ocAuthPayload);
        } catch (e) {}
    },

    ocDeliverBlocked: function() {
        var self = this;
        var payload = this.ocManager.authPayload();
        var text = JSON.stringify(payload);
        this.ocBlocked = true;
        this.ocBlockedState = {
            readyState: 1,
            status: 403,
            statusText: 'Forbidden',
            responseText: text,
            response: null,
            responseURL: this.ocUrl
        };
        this.ocBlockedTimer = setTimeout(function() {
            if (self.ocAborted || self.ocBlockedDone) return;
            self.ocBlockedDone = true;
            self.ocBlockedState.readyState = 4;
            if (self.ocResponseTypeValue === 'json') self.ocBlockedState.response = payload;
            else if (self.ocResponseTypeValue === 'blob' && typeof Blob === 'function') {
                self.ocBlockedState.response = new Blob([text], { type: 'application/json' });
            } else if (!self.ocResponseTypeValue || self.ocResponseTypeValue === 'text') {
                self.ocBlockedState.response = text;
            }
            self.ocEmit('readystatechange', { type: 'readystatechange', target: self });
            self.ocEmit('load', { type: 'load', target: self });
            self.ocEmit('loadend', { type: 'loadend', target: self });
        }, 0);
    },

    open: function(method, url, async, user, password) {
        this.ocMethod = method;
        this.ocUrl = String(url);
        this.ocAsync = async !== false;
        this.ocUser = user;
        this.ocPassword = password;
        this.ocHeaders = [];
        this.ocOpened = true;
    },

    setRequestHeader: function(name, value) {
        this.ocHeaders.push([name, value]);
    },

    overrideMimeType: function(mime) {
        this.ocMimeType = mime;
        if (this.ocStarted && this.ocNative) this.ocNative.overrideMimeType(mime);
    },

    send: function(body) {
        if (!this.ocOpened) throw new Error('InvalidStateError: XMLHttpRequest not opened');
        if (this.ocStarted || this.ocBlocked || this.ocSent) return;
        this.ocSent = true;
        this.ocBody = body;
        var allowInvalid = this.ocOptions.ocAllowInvalid;
        if (allowInvalid === undefined) allowInvalid = !this.ocManager.isLuciUrl(this.ocUrl);
        if (!this.ocManager.isValid() && !allowInvalid) {
            this.ocDeliverBlocked();
            return;
        }
        var self = this;
        if (this.ocAsync === false) {
            this.ocStarted = true;
            this.ocApplyOpen();
            this.ocNative.send(body);
            return;
        }
        this.ocTask = this.ocManager.scheduleRequest({
            priority: this.ocOptions.ocPriority,
            lane: this.ocOptions.ocLane
        }, function(done) {
            self.ocRelease = done;
            self.ocStarted = true;
            if (self.ocOptions.ocLane !== 'stream') {
                self.ocSlotTimer = setTimeout(function() { self.ocReleaseSlot(); }, OC_XHR_SLOT_TIMEOUT_MS);
            }
            try {
                self.ocApplyOpen();
                self.ocNative.send(self.ocBody);
            } catch (e) {
                self.ocReleaseSlot();
                throw e;
            }
        });
    },

    abort: function() {
        this.ocAborted = true;
        if (this.ocBlockedTimer) {
            clearTimeout(this.ocBlockedTimer);
            this.ocBlockedTimer = null;
        }
        if (this.ocBlocked) {
            if (!this.ocBlockedDone) {
                this.ocBlockedDone = true;
                var blockedSelf = this;
                setTimeout(function() {
                    blockedSelf.ocEmit('abort', { type: 'abort', target: blockedSelf });
                    blockedSelf.ocEmit('loadend', { type: 'loadend', target: blockedSelf });
                }, 0);
            }
            return;
        }
        if (this.ocTask && this.ocTask.cancel && !this.ocTask.started) {
            if (this.ocTask.cancel()) {
                this.ocTask = null;
                var queuedSelf = this;
                setTimeout(function() {
                    queuedSelf.ocEmit('abort', { type: 'abort', target: queuedSelf });
                    queuedSelf.ocEmit('loadend', { type: 'loadend', target: queuedSelf });
                }, 0);
                return;
            }
        }
        if (this.ocStarted) {
            try { this.ocNative.abort(); } catch (e) {}
        }
    },

    getResponseHeader: function(name) {
        if (this.ocBlocked || this.ocAuthPayload) {
            name = String(name || '').toLowerCase();
            if (name === 'content-type') return 'application/json';
            if (name === 'x-luci-login-required') return 'yes';
            return null;
        }
        if (!this.ocNative) return null;
        return this.ocNative.getResponseHeader(name);
    },

    getAllResponseHeaders: function() {
        if (this.ocBlocked || this.ocAuthPayload) return 'content-type: application/json\r\nx-luci-login-required: yes\r\n';
        if (!this.ocNative) return '';
        return this.ocNative.getAllResponseHeaders();
    },

    addEventListener: function(type, listener) {
        if (typeof listener !== 'function') return;
        if (!this.ocListeners[type]) this.ocListeners[type] = [];
        if (this.ocListeners[type].indexOf(listener) < 0) this.ocListeners[type].push(listener);
    },

    removeEventListener: function(type, listener) {
        var list = this.ocListeners[type];
        if (!list) return;
        var index = list.indexOf(listener);
        if (index >= 0) list.splice(index, 1);
    }
};

OC_XHR_EVENT_TYPES.forEach(function(type) {
    Object.defineProperty(OcManagedXhr.prototype, 'on' + type, {
        get: function() { return this.ocHandlers[type] || null; },
        set: function(handler) { this.ocHandlers[type] = typeof handler === 'function' ? handler : null; }
    });
});

Object.defineProperties(OcManagedXhr.prototype, {
    ocAuthBlocked: {
        get: function() { return !!(this.ocBlocked || this.ocAuthPayload); }
    },
    readyState: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.readyState;
            if (this.ocAuthPayload) return 4;
            if (this.ocOpened && !this.ocStarted) return 1;
            return this.ocNative ? this.ocNative.readyState : 0;
        }
    },
    status: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.status;
            if (this.ocAuthPayload) return 403;
            return this.ocNative ? this.ocNative.status : 0;
        }
    },
    statusText: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.statusText;
            if (this.ocAuthPayload) return 'Forbidden';
            return this.ocNative ? this.ocNative.statusText : '';
        }
    },
    responseText: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.responseText;
            if (this.ocAuthPayload) return this.ocAuthText || (this.ocAuthText = JSON.stringify(this.ocAuthPayload));
            return this.ocNative ? this.ocNative.responseText : '';
        }
    },
    response: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.response;
            if (this.ocAuthPayload) {
                if (this.ocResponseTypeValue === 'json') return this.ocAuthPayload;
                var text = this.ocAuthText || (this.ocAuthText = JSON.stringify(this.ocAuthPayload));
                if (this.ocResponseTypeValue === 'blob' && typeof Blob === 'function') {
                    return new Blob([text], { type: 'application/json' });
                }
                if (!this.ocResponseTypeValue || this.ocResponseTypeValue === 'text') return text;
                return null;
            }
            return this.ocNative ? this.ocNative.response : null;
        }
    },
    responseURL: {
        get: function() {
            if (this.ocBlocked) return this.ocBlockedState.responseURL;
            return this.ocNative ? this.ocNative.responseURL : '';
        }
    },
    responseType: {
        get: function() { return this.ocResponseTypeValue; },
        set: function(value) {
            this.ocResponseTypeValue = String(value || '');
            if (this.ocStarted && this.ocNative) this.ocNative.responseType = this.ocResponseTypeValue;
        }
    },
    timeout: {
        get: function() { return this.ocTimeoutValue; },
        set: function(value) {
            this.ocTimeoutValue = Number(value) || 0;
            if (this.ocStarted && this.ocNative) this.ocNative.timeout = this.ocTimeoutValue;
        }
    },
    withCredentials: {
        get: function() { return this.ocWithCredentialsValue; },
        set: function(value) {
            this.ocWithCredentialsValue = !!value;
            if (this.ocStarted && this.ocNative) this.ocNative.withCredentials = this.ocWithCredentialsValue;
        }
    },
    upload: {
        get: function() { return this.ocUpload; }
    }
});

var ApiCredentialManager = window.ocApiCredentialManager || {
    valid: true,
    notified: false,
    message: '',
    pollSeen: false,
    pollHalted: false,
    invalidListeners: [],
    maxConcurrentRequests: 4,
    activeRequests: 0,
    requestQueue: [],
    requestSeq: 0,
    visibilityBound: false,

    isValid: function() {
        return this.valid;
    },

    // user-triggered actions call this so a click after expiry always gives immediate feedback,
    // even when the first expiry toast has already been shown
    requireValid: function(message) {
        if (this.isValid()) return true;
        if (message) this.message = String(message);
        if (!this.message) this.message = '<%:Login session expired, please log in again%>';
        this.notified = false;
        this.fail();
        return false;
    },

    isLoginRequiredHeader: function(value) {
        return String(value || '').trim().toLowerCase() === 'yes';
    },

    isLuciLoginPage: function(text) {
        if (typeof text !== 'string' || !text) return false;
        return text.indexOf('luci_username') >= 0 && text.indexOf('luci_password') >= 0;
    },

    inspectAuthResponse: function(status, text, contentType, loginRequired) {
        if (status !== 403) return null;
        if (!this.isLoginRequiredHeader(loginRequired)) {
            if (text !== undefined && text !== null) {
                if (!this.isLuciLoginPage(text)) return null;
            } else if (!contentType || !/text\/html/i.test(contentType)) {
                return null;
            }
        }
        this.fail();
        return this.authPayload();
    },

    isAuthFailure: function(xhr, data) {
        if (!xhr) return false;
        if (xhr.ocAuthBlocked) return true;
        if (xhr.status !== 403) return false;
        var loginRequired = '';
        try {
            if (typeof xhr.getResponseHeader === 'function') loginRequired = xhr.getResponseHeader('X-LuCI-Login-Required') || '';
        } catch (e) {}
        if (this.isLoginRequiredHeader(loginRequired)) return true;
        try {
            return typeof xhr.responseText === 'string' && this.isLuciLoginPage(xhr.responseText);
        } catch (e) {
            return false;
        }
    },

    isLuciUrl: function(url) {
        var text = String(url || '');
        if (!text) return false;
        var pageUrl = (window.location && window.location.href) || OC_LOCATION_ORIGIN || '';
        if (typeof URL === 'function' && pageUrl) {
            try {
                var parsed = new URL(text, pageUrl);
                if (OC_LOCATION_ORIGIN && parsed.origin !== OC_LOCATION_ORIGIN) return false;
                var pathname = parsed.pathname || '';
                return pathname === '/cgi-bin/luci' || pathname.indexOf('/cgi-bin/luci/') === 0;
            } catch (e) {}
        }
        if (text.charAt(0) === '/' && text.charAt(1) !== '/') {
            return text === '/cgi-bin/luci' || text.indexOf('/cgi-bin/luci/') === 0;
        }
        if (text.indexOf('//') === 0 || /^[a-z][a-z0-9+.-]*:/i.test(text)) return false;
        return true;
    },

    // A closed EventSource hides its HTTP status; one tiny LuCI request lets the shared
    // wrapper detect an expired login session, show the toast and notify listeners.
    probeSession: function(callback) {
        var self = this;
        if (!this.isValid()) {
            if (typeof callback === 'function') setTimeout(function() { callback(true); }, 0);
            return;
        }
        if (typeof callback === 'function') {
            this.sessionProbeCallbacks = this.sessionProbeCallbacks || [];
            this.sessionProbeCallbacks.push(callback);
        }
        if (this.sessionProbePending) return;
        this.sessionProbePending = true;
        var settle = function() {
            self.sessionProbePending = false;
            var list = self.sessionProbeCallbacks || [];
            self.sessionProbeCallbacks = [];
            var authFailed = !self.isValid();
            for (var i = 0; i < list.length; i++) {
                try { list[i](authFailed); } catch (e) {}
            }
        };
        try {
            this.request('GET', '/cgi-bin/luci/admin/services/openclash/get_run_mode', null, settle, { ocPriority: 3, timeout: 5000 });
        } catch (e) {
            settle();
        }
    },

    onInvalid: function(listener) {
        if (typeof listener !== 'function') return null;
        if (!this.invalidListeners) this.invalidListeners = [];
        if (this.invalidListeners.indexOf(listener) < 0) this.invalidListeners.push(listener);
        return listener;
    },

    notifyInvalid: function() {
        var list = this.invalidListeners;
        if (!list || !list.length) return;
        list = list.slice();
        for (var i = 0; i < list.length; i++) {
            try { list[i](); } catch (e) {}
        }
    },

    fail: function(message) {
        if (message) this.message = String(message);
        if (!this.message) this.message = '<%:Login session expired, please log in again%>';
        var wasValid = this.valid;
        this.valid = false;
        this.pausePolling();
        if (wasValid) this.notifyInvalid();
        if (this.notified) return;
        this.notified = true;
        if (typeof ocToast === 'function') ocToast(this.message, 'error');
    },

    reset: function() {
        this.valid = true;
        this.notified = false;
        this.message = '';
        this.resumePolling();
    },

    snapshotPollUi: function() {
        var snap = { displays: [], indicators: [] };
        var ids = ['xhr_poll_status', 'xhr_poll_status_on', 'xhr_poll_status_off'];
        var i;
        for (i = 0; i < ids.length; i++) {
            var el = document.getElementById(ids[i]);
            if (el) snap.displays.push({ el: el, display: el.style.display });
        }
        var indicators = document.querySelectorAll ? document.querySelectorAll('#indicators span[data-indicator]') : [];
        for (i = 0; i < indicators.length; i++) {
            var node = indicators[i];
            snap.indicators.push({
                el: node,
                text: node.firstChild ? node.firstChild.data : node.textContent,
                hasTextNode: !!(node.firstChild && node.firstChild.nodeType === 3),
                style: node.getAttribute('data-style')
            });
        }
        return snap;
    },

    restorePollUi: function(snap) {
        if (!snap) return;
        var i;
        for (i = 0; i < snap.displays.length; i++) {
            snap.displays[i].el.style.display = snap.displays[i].display;
        }
        for (i = 0; i < snap.indicators.length; i++) {
            var item = snap.indicators[i];
            if (item.hasTextNode && item.el.firstChild) item.el.firstChild.data = item.text;
            else item.el.textContent = item.text;
            if (item.style === null) item.el.removeAttribute('data-style');
            else item.el.setAttribute('data-style', item.style);
        }
    },

    pausePolling: function() {
        if (!this.pollSeen || this.pollHalted) return;
        if (typeof window.XHR === 'undefined' || typeof window.XHR.halt !== 'function') return;
        var snapshot = null;
        try { snapshot = this.snapshotPollUi(); } catch (e) {}
        try {
            window.XHR.halt();
            this.pollHalted = true;
        } catch (e) {}
        // XHR.halt toggles LuCI's poll indicator; expiry must leave the page exactly as it was
        try { this.restorePollUi(snapshot); } catch (e) {}
    },

    resumePolling: function() {
        if (!this.pollHalted || !this.valid) return;
        if (document.visibilityState === 'hidden') return;
        this.pollHalted = false;
        if (typeof window.XHR === 'undefined' || typeof window.XHR.run !== 'function') return;
        try { window.XHR.run(); } catch (e) {}
    },

    bindVisibility: function() {
        if (this.visibilityBound || !document.addEventListener) return;
        this.visibilityBound = true;
        var self = this;
        document.addEventListener('visibilitychange', function() {
            if (document.visibilityState === 'hidden') self.pausePolling();
            else self.resumePolling();
        });
    },

    authPayload: function() {
        return {
            status: 'error',
            message: this.message || '<%:Login session expired, please log in again%>'
        };
    },

    createAuthXhr: function(payload) {
        payload = payload && typeof payload === 'object' ? payload : this.authPayload();
        var text = JSON.stringify(payload);
        return {
            status: 403,
            statusText: 'Forbidden',
            readyState: 4,
            responseText: text,
            response: payload,
            responseURL: '',
            ocAuthBlocked: true,
            getResponseHeader: function(name) {
                name = String(name || '').toLowerCase();
                if (name === 'content-type') return 'application/json';
                if (name === 'x-luci-login-required') return 'yes';
                return null;
            },
            getAllResponseHeaders: function() {
                return 'content-type: application/json\r\nx-luci-login-required: yes\r\n';
            }
        };
    },

    deliverBlocked: function(callback) {
        if (typeof callback !== 'function') return;
        var payload = this.authPayload();
        var xhr = this.createAuthXhr(payload);
        setTimeout(function() { callback(xhr, payload); }, 0);
    },

    scheduleRequest: function(options, start) {
        options = options || {};
        var self = this;
        var lane = options.lane;
        var task = {
            priority: typeof options.priority === 'number' ? options.priority : 2,
            seq: ++this.requestSeq,
            started: false,
            finished: false,
            cancelled: false,
            start: start
        };
        task.done = function() {
            if (task.finished) return;
            task.finished = true;
            if (lane !== 'stream') {
                self.activeRequests = Math.max(0, self.activeRequests - 1);
                self.drainRequestQueue();
            }
        };
        task.cancel = function() {
            if (task.finished || task.started) return false;
            task.cancelled = true;
            task.finished = true;
            var index = self.requestQueue.indexOf(task);
            if (index >= 0) self.requestQueue.splice(index, 1);
            return true;
        };
        if (lane === 'stream' || (this.activeRequests < this.maxConcurrentRequests && this.requestQueue.length === 0)) {
            if (lane !== 'stream') this.activeRequests++;
            task.started = true;
            try {
                task.start(task.done);
            } catch (error) {
                task.done();
                throw error;
            }
        } else {
            this.requestQueue.push(task);
            this.requestQueue.sort(function(a, b) { return a.priority - b.priority || a.seq - b.seq; });
            this.drainRequestQueue();
        }
        return task;
    },

    drainRequestQueue: function() {
        while (this.requestQueue.length && this.activeRequests < this.maxConcurrentRequests) {
            var task = this.requestQueue.shift();
            if (task.cancelled || task.finished) continue;
            this.activeRequests++;
            task.started = true;
            try {
                task.start(task.done);
            } catch (error) {
                task.done();
                throw error;
            }
        }
    },

    // LuCI's modern XHR.get runs through Request.request; its 403 login interceptor throws
    // outside the promise chain in the readyState handler, so the callback never runs and the
    // ingest state is lost. Driving a native XHR through OcManagedXhr keeps the response
    // available and lets ApiCredentialManager inspect the header before any callback sees it.
    sendXhr: function(method, args, options) {
        var opts = ocXhrRequestOptions(options);
        var url = args[0];
        var data = args[1];
        var callback = typeof args[2] === 'function' ? args[2] : null;
        if (typeof data === 'function') {
            callback = data;
            data = null;
        }
        if (!this.isValid() && !opts.ocAllowInvalid) {
            this.deliverBlocked(callback);
            return undefined;
        }
        if (!window.ocXhrGuardInstalled && !this.installXhrGuard()) {
            this.deliverBlocked(callback);
            return undefined;
        }
        var self = this;
        var opened = ocXhrOpenRequest(this, method, url, data, opts, { cacheBust: true });
        var request = opened.xhr;
        var started = Date.now();
        var delivered = false;
        function deliver() {
            if (delivered) return;
            delivered = true;
            var payload = ocXhrJsonResponse(request);
            var authFailed = self.isAuthFailure(request, payload);
            if (!authFailed && !self.isValid()) {
                var authXhr = self.createAuthXhr(self.authPayload());
                if (typeof callback === 'function') callback.call(window.XHR, authXhr, self.authPayload(), Date.now() - started);
                return;
            }
            if (authFailed && !payload) payload = self.authPayload();
            if (typeof callback === 'function') callback.call(window.XHR, request, payload, Date.now() - started);
        }
        request.onload = deliver;
        request.onerror = deliver;
        request.ontimeout = deliver;
        request.onabort = deliver;
        request.send(opened.body);
        return request;
    },

    blockedFetchResponse: function(payload) {
        payload = payload && typeof payload === 'object' ? payload : this.authPayload();
        var body = JSON.stringify(payload);
        if (typeof Response === 'function') {
            try {
                var response = new Response(body, {
                    status: 403,
                    statusText: 'Forbidden',
                    headers: { 'Content-Type': 'application/json', 'X-LuCI-Login-Required': 'yes' }
                });
                try { Object.defineProperty(response, 'ocAuthBlocked', { value: true }); } catch (e) {}
                return response;
            } catch (e) {}
        }
        return {
            ok: false,
            status: 403,
            statusText: 'Forbidden',
            ocAuthBlocked: true,
            headers: {
                get: function(name) {
                    name = String(name || '').toLowerCase();
                    if (name === 'content-type') return 'application/json';
                    if (name === 'x-luci-login-required') return 'yes';
                    return null;
                }
            },
            text: function() { return Promise.resolve(body); },
            json: function() { return Promise.resolve(payload); }
        };
    },

    fetch: function(url, options) {
        var self = this;
        var opts = ocXhrRequestOptions(options);
        var nativeOptions = {};
        if (options) {
            var keys = Object.keys(options);
            for (var i = 0; i < keys.length; i++) {
                var key = keys[i];
                if (key.indexOf('oc') === 0) continue;
                if (key === 'allowInvalid' || key === 'priority' || key === 'lane' || key === 'timeout') continue;
                nativeOptions[key] = options[key];
            }
        }
        var allowInvalid = opts.ocAllowInvalid !== undefined ? opts.ocAllowInvalid : !this.isLuciUrl(url);
        var priority = opts.ocPriority !== undefined ? opts.ocPriority : 2;
        var lane = opts.ocLane || 'normal';
        var signal = nativeOptions.signal;
        var timeoutMs = opts.timeout || 0;
        // an aborted request must reject like native fetch even when the gate is closed
        if (signal && signal.aborted) return Promise.reject(ocAbortError());
        if (!this.isValid() && !allowInvalid) {
            return Promise.resolve(this.blockedFetchResponse());
        }
        if (typeof window.fetch !== 'function') return Promise.reject(new Error('Fetch API unavailable'));
        return new Promise(function(resolve, reject) {
            var settled = false;
            var task = null;
            var abortHandler = null;
            var timeoutTimer = null;
            var controller = null;
            var releaseSlot = null;
            var cleanup = function() {
                if (signal && abortHandler && signal.removeEventListener) signal.removeEventListener('abort', abortHandler);
                if (timeoutTimer) {
                    clearTimeout(timeoutTimer);
                    timeoutTimer = null;
                }
            };
            var release = function() {
                if (releaseSlot) {
                    var done = releaseSlot;
                    releaseSlot = null;
                    done();
                }
            };
            var finish = function(callback, value) {
                if (settled) return;
                settled = true;
                cleanup();
                release();
                callback(value);
            };
            if (signal && signal.addEventListener) {
                abortHandler = function() {
                    if (controller) { try { controller.abort(); } catch (e) {} }
                    if (task && task.cancel) task.cancel();
                    finish(reject, ocAbortError());
                };
                signal.addEventListener('abort', abortHandler, { once: true });
            }
            if (timeoutMs && !signal && typeof window.AbortController === 'function') {
                try {
                    controller = new window.AbortController();
                    nativeOptions.signal = controller.signal;
                } catch (e) {
                    controller = null;
                }
            }
            if (timeoutMs) {
                timeoutTimer = setTimeout(function() {
                    timeoutTimer = null;
                    if (settled) return;
                    if (controller) { try { controller.abort(); } catch (e) {} }
                    if (task && task.cancel) task.cancel();
                    var error = new Error('<%:Request Timeout...%>');
                    error.name = 'TimeoutError';
                    finish(reject, error);
                }, timeoutMs);
            }
            try {
                task = self.scheduleRequest({ priority: priority, lane: lane }, function(done) {
                    releaseSlot = done;
                    var request;
                    try {
                        request = window.fetch.call(window, url, nativeOptions);
                    } catch (error) {
                        releaseSlot = null;
                        done();
                        throw error;
                    }
                    request.then(function(response) {
                        releaseSlot = null;
                        done();
                        if (settled) return null;
                        var status = response ? response.status : 0;
                        if (!response || !self.isLuciUrl(url) || status !== 403) {
                            finish(resolve, response);
                            return null;
                        }
                        if (self.isLoginRequiredHeader(response.headers.get('X-LuCI-Login-Required'))) {
                            self.fail();
                            finish(resolve, self.blockedFetchResponse());
                            return null;
                        }
                        var length = parseInt(response.headers.get('Content-Length') || '', 10);
                        if (!isNaN(length) && length > OC_AUTH_BODY_LIMIT) {
                            finish(resolve, response);
                            return null;
                        }
                        var clone;
                        try { clone = response.clone(); } catch (e) {
                            finish(resolve, response);
                            return null;
                        }
                        clone.text().then(function(text) {
                            var auth = self.inspectAuthResponse(403, text);
                            finish(resolve, auth ? self.blockedFetchResponse(auth) : response);
                        }, function() {
                            finish(resolve, response);
                        });
                        return null;
                    }, function(error) {
                        releaseSlot = null;
                        done();
                        finish(reject, error);
                    });
                });
            } catch (error) {
                finish(reject, error);
            }
        });
    },

    xhr: function(options) {
        return new OcManagedXhr(this, options || {});
    },

    request: function(method, url, data, callback, options) {
        return this.sendXhr(String(method || 'GET').toUpperCase(), [url, data, callback], options);
    },

    poll: function(interval, url, data, callback) {
        if (typeof window.XHR === 'undefined' || typeof window.XHR.poll !== 'function') return null;
        return window.XHR.poll(interval, url, data, callback);
    },

    get: function(url, data, callback, options) {
        return this.sendXhr('GET', [url, data, callback], options);
    },

    post: function(url, data, callback, options) {
        return this.sendXhr('POST', [url, data, callback], options);
    },

    // Shared response cache: in-flight dedupe + stale-while-revalidate.
    requestCached: function(method, url, data, callback, options) {
        var opts = options || {};
        var requestMethod = String(method || 'GET').toUpperCase();
        var allowInvalid = opts.ocAllowInvalid !== undefined ? !!opts.ocAllowInvalid : !!opts.allowInvalid;
        var cache = this.requestCache || (this.requestCache = {});
        var cacheTime = this.requestCacheTime || (this.requestCacheTime = {});
        var cacheText = this.requestCacheText || (this.requestCacheText = {});
        var pending = this.requestPending || (this.requestPending = {});
        var key = opts.cacheKey || (requestMethod + ' ' + url + (data == null ? '' : ' ' + JSON.stringify(data)));
        var self = this;

        function pruneCache() {
            var keys = Object.keys(cache);
            if (keys.length <= 200) return;
            keys.sort(function(a, b) { return (cacheTime[a] || 0) - (cacheTime[b] || 0); });
            for (var i = 0; i < keys.length - 150; i++) {
                delete cache[keys[i]];
                delete cacheTime[keys[i]];
                delete cacheText[keys[i]];
            }
        }

        function remember(payload) {
            var previous = cacheText[key];
            var text;
            try { text = JSON.stringify(payload); } catch (e) { text = undefined; }
            cache[key] = payload;
            cacheTime[key] = Date.now();
            if (text === undefined) delete cacheText[key];
            else cacheText[key] = text;
            pruneCache();
            return previous !== text;
        }

        function deliverBlockedTo(callbacks) {
            if (!callbacks || !callbacks.length) return;
            var payload = self.authPayload();
            var xhr = self.createAuthXhr(payload);
            setTimeout(function() {
                for (var i = 0; i < callbacks.length; i++) {
                    if (typeof callbacks[i] === 'function') callbacks[i].call(window.XHR, xhr, payload);
                }
            }, 0);
        }

        if (!allowInvalid && !this.isValid()) {
            this.deliverBlocked(callback);
            return null;
        }
        if (pending[key]) {
            pending[key].push(callback);
            return null;
        }

        var hasCache = Object.prototype.hasOwnProperty.call(cache, key);
        var ttl = Number(opts.cacheTtl);
        if (!isFinite(ttl) || ttl < 0) ttl = 5000;
        var stale = hasCache && (Date.now() - (cacheTime[key] || 0) >= ttl);

        function deliverCached(isStale) {
            setTimeout(function() {
                if (!allowInvalid && !self.isValid()) {
                    self.deliverBlocked(callback);
                    return;
                }
                var payload = cache[key];
                var text = cacheText[key];
                if (text === undefined) {
                    try { text = JSON.stringify(payload); } catch (e) { text = ''; }
                    cacheText[key] = text;
                }
                if (typeof callback === 'function') {
                    callback.call(window.XHR, { status: 200, statusText: 'OK', responseText: text, fromCache: true, stale: !!isStale }, payload);
                }
            }, 0);
        }

        if (!opts.force && hasCache && !stale) {
            deliverCached(false);
            return null;
        }
        if (!opts.force && hasCache && stale) {
            deliverCached(true);
            var refreshing = this.requestRefreshing || (this.requestRefreshing = {});
            var entry = refreshing[key];
            if (!entry) {
                entry = refreshing[key] = { callbacks: [] };
                if (typeof callback === 'function') entry.callbacks.push(callback);
                if (this.isValid()) {
                    var refreshEntry = entry;
                    var refreshMap = refreshing;
                    this.request(requestMethod, url, data, function(x, fresh) {
                        if (self.requestRefreshing !== refreshMap || refreshMap[key] !== refreshEntry) return;
                        delete refreshMap[key];
                        if (!allowInvalid && !self.isValid()) {
                            deliverBlockedTo(refreshEntry.callbacks);
                            return;
                        }
                        if (!(x && x.status == 200 && fresh != null)) return;
                        if (!remember(fresh)) return;
                        for (var i = 0; i < refreshEntry.callbacks.length; i++) {
                            var cb = refreshEntry.callbacks[i];
                            if (typeof cb !== 'function') continue;
                            try {
                                cb.call(window.XHR, x, fresh);
                            } catch (e) {
                                console.warn('ApiCredentialManager: refreshed callback error for ' + key, e);
                            }
                        }
                    }, opts);
                } else {
                    delete refreshing[key];
                }
            } else if (typeof callback === 'function') {
                entry.callbacks.push(callback);
            }
            return null;
        }

        pending[key] = [callback];
        this.request(requestMethod, url, data, function(x, result) {
            var callbacks = pending[key] || [];
            delete pending[key];
            if (!allowInvalid && !self.isValid()) {
                deliverBlockedTo(callbacks);
                return;
            }
            if (x && x.status == 200 && result != null) remember(result);
            for (var j = 0; j < callbacks.length; j++) {
                var cb = callbacks[j];
                if (typeof cb !== 'function') continue;
                try {
                    cb.call(window.XHR, x, result);
                } catch (e) {
                    console.warn('ApiCredentialManager: cached callback error for ' + key, e);
                }
            }
        }, opts);
        return null;
    },

    clearRequestCache: function(prefix) {
        var maps = ['requestCache', 'requestCacheTime', 'requestCacheText', 'requestPending', 'requestRefreshing'];
        if (!prefix) {
            for (var m = 0; m < maps.length; m++) this[maps[m]] = {};
            return;
        }
        for (var m = 0; m < maps.length; m++) {
            var map = this[maps[m]] || (this[maps[m]] = {});
            var keys = Object.keys(map);
            for (var i = 0; i < keys.length; i++) {
                if (keys[i].indexOf(prefix) !== -1) delete map[keys[i]];
            }
        }
    },

    // Shared streaming transport with responseText progress and NDJSON line buffering.
    stream: function(method, url, data, handlers, options) {
        handlers = handlers || {};
        var self = this;
        var requestMethod = String(method || 'GET').toUpperCase();
        var opts = ocXhrRequestOptions(options || {});
        var opened = ocXhrOpenRequest(this, requestMethod, url, data, opts, { ocLane: 'stream', requestedWith: true });
        var xhr = opened.xhr;
        var body = opened.body;

        var lastLen = 0;
        var pendingLine = '';
        var authNotified = false;
        function notifyAuth(request) {
            if (authNotified || !self.isAuthFailure(request)) return;
            authNotified = true;
            self.fail();
        }
        function consume(flush) {
            if (xhr.ocAuthBlocked) return;
            if (xhr.status === 403) {
                notifyAuth(xhr);
                if (authNotified) return;
            }
            var text = xhr.responseText || '';
            if (text.length < lastLen) {
                lastLen = 0;
                pendingLine = '';
            }
            var chunk = text.substring(lastLen);
            if (!chunk) {
                if (flush && pendingLine && handlers.onLine) {
                    handlers.onLine(pendingLine, xhr);
                    pendingLine = '';
                }
                return;
            }
            lastLen = text.length;
            var lines = null;
            if (handlers.onLine) {
                pendingLine += chunk;
                lines = pendingLine.split('\n');
                pendingLine = flush ? '' : (lines.pop() || '');
            }
            if (lines) {
                for (var i = 0; i < lines.length; i++) handlers.onLine(lines[i], xhr);
            }
            if (handlers.onProgress) handlers.onProgress(xhr, text, chunk);
        }
        if (handlers.onProgress || handlers.onLine) {
            xhr.onprogress = function() { consume(false); };
        }
        xhr.onload = function() {
            notifyAuth(xhr);
            if (handlers.onProgress || handlers.onLine) consume(true);
            if (handlers.onLoad) handlers.onLoad(xhr);
        };
        xhr.onerror = function() {
            if (handlers.onError) handlers.onError(xhr);
        };
        xhr.ontimeout = function() {
            if (handlers.onTimeout) handlers.onTimeout(xhr);
            else if (handlers.onError) handlers.onError(xhr);
        };
        xhr.onabort = function() {
            if (handlers.onAbort) handlers.onAbort(xhr);
        };
        xhr.onloadend = function() {
            if (handlers.onLoadEnd) handlers.onLoadEnd(xhr);
        };
        xhr.send(body);
        return xhr;
    },

    download: function(url, options, callback) {
        options = options || {};
        var self = this;
        var opts = ocXhrRequestOptions({
            ocAllowInvalid: options.ocAllowInvalid !== undefined ? options.ocAllowInvalid : true,
            ocPriority: options.ocPriority !== undefined ? options.ocPriority : 1,
            ocLane: options.ocLane || 'stream',
            timeout: options.timeout !== undefined ? options.timeout : options.ocTimeout
        });
        var xhr = ocXhrOpenRequest(this, 'GET', url, null, opts, { requestedWith: true }).xhr;
        xhr.responseType = 'blob';
        var finished = false;
        function finish(result) {
            if (finished) return;
            finished = true;
            if (typeof callback === 'function') callback(result);
        }
        xhr.onload = function() {
            if (self.isAuthFailure(xhr)) {
                finish({ ok: false, authFailed: true, xhr: xhr });
                return;
            }
            if (xhr.status == 200 && xhr.response) {
                var disposition = xhr.getResponseHeader('Content-Disposition') || '';
                var match = disposition.match(/filename="?([^";]+)"?/);
                finish({
                    ok: true,
                    xhr: xhr,
                    blob: xhr.response,
                    filename: match ? match[1] : (options.filename || 'download')
                });
                return;
            }
            finish({ ok: false, xhr: xhr });
        };
        xhr.onerror = function() { finish({ ok: false, xhr: xhr }); };
        xhr.ontimeout = function() { finish({ ok: false, timeout: true, xhr: xhr }); };
        xhr.onabort = function() { finish({ ok: false, aborted: true, xhr: xhr }); };
        xhr.send();
        return xhr;
    },

    // Polling scheduler: task(next) reschedules when the current request settles.
    createPoller: function(task, options) {
        options = options || {};
        var timer = null;
        var running = false;
        var generation = 0;

        function intervalMs() {
            var value = options.interval;
            if (Array.isArray(value)) {
                var min = Number(value[0]) || 0;
                var max = Number(value[1]) || min;
                value = min + Math.random() * Math.max(0, max - min);
            } else if (typeof value === 'function') {
                value = value();
            }
            value = Number(value);
            return value > 0 ? value : 0;
        }
        function clear() {
            if (timer) {
                clearTimeout(timer);
                timer = null;
            }
        }
        function schedule(delay) {
            if (!running) return;
            clear();
            timer = setTimeout(run, delay === undefined ? intervalMs() : Math.max(0, Number(delay) || 0));
        }
        function run() {
            if (!running) return;
            if (typeof document !== 'undefined' && document.hidden && options.runWhenHidden !== true) {
                schedule(Math.min(intervalMs(), 1000));
                return;
            }
            var gen = generation;
            if (options.canRun && !options.canRun()) {
                schedule();
                return;
            }
            var called = false;
            try {
                task(function(nextDelay) {
                    if (called || !running || gen !== generation) return;
                    called = true;
                    schedule(nextDelay);
                });
            } catch (error) {
                if (typeof console !== 'undefined' && console.error) console.error('ApiCredentialManager: poller task failed', error);
                if (!called) schedule();
            }
        }
        return {
            start: function(immediate) {
                if (running) return this;
                running = true;
                generation++;
                if (immediate === false) schedule();
                else run();
                return this;
            },
            startAfter: function(delay) {
                if (running) return this;
                running = true;
                generation++;
                schedule(Math.max(0, Number(delay) || 0));
                return this;
            },
            stop: function() {
                running = false;
                generation++;
                clear();
                return this;
            },
            restart: function(immediate) {
                this.stop();
                return this.start(immediate);
            },
            setInterval: function(value) {
                options.interval = value;
                return this;
            },
            isRunning: function() { return running; }
        };
    },

    installXhrGuard: function() {
        this.bindVisibility();
        if (window.ocXhrGuardInstalled) return true;
        if (typeof window.XHR === 'undefined' || typeof window.XHR.get !== 'function') return false;
        var self = this;
        var pollEntries = [];
        var pollTimer = null;
        var pollTick = function() {
            if (!self.isValid() || self.pollHalted || document.visibilityState === 'hidden') return;
            var now = Date.now();
            for (var i = 0; i < pollEntries.length; i++) {
                var entry = pollEntries[i];
                if (entry.busy || now < entry.next) continue;
                entry.next = now + entry.interval;
                entry.busy = true;
                (function(current) {
                    self.get(current.url, current.data, function(xhr, data) {
                        current.busy = false;
                        if (!self.isValid() || self.isAuthFailure(xhr, data)) return;
                        if (typeof current.callback === 'function') current.callback(xhr, data);
                    }, { ocPriority: 1 });
                })(entry);
            }
        };
        window.XHR.get = function(url, data, callback) {
            return self.sendXhr('GET', arguments);
        };
        window.XHR.post = function(url, data, callback) {
            return self.sendXhr('POST', arguments);
        };
        window.XHR.poll = function(interval, url, data, callback) {
            // First poll runs immediately like LuCI's Poll.start; the interval counts from that request.
            if (isNaN(interval) || Number(interval) < 1) interval = 5;
            self.pollSeen = true;
            var entry = {
                interval: Number(interval) * 1000,
                next: 0,
                busy: false,
                url: url,
                data: data,
                callback: callback
            };
            pollEntries.push(entry);
            if (!pollTimer) pollTimer = setInterval(pollTick, 1000);
            pollTick();
            return entry;
        };
        window.ocXhrGuardInstalled = true;
        return true;
    }
};
window.ocApiCredentialManager = ApiCredentialManager;

// The oixCloud account token is not a LuCI login. The backend clears a rejected token
// and answers HTTP 401 with the standard JSON error, so HTTP 401 on an oixCloud endpoint
// is the token failure signal. This latch notifies oixCloud views to stop polling and
// hide account data, leaving the LuCI session state and other page requests untouched.
var OixAuth = window.ocOixAuth || {
    valid: true,
    notified: false,
    message: '',
    listeners: [],

    isValid: function() {
        return this.valid;
    },

    // HTTP 401 is emitted only by the oixCloud endpoints when the account token is rejected.
    isAuthFailure: function(xhr) {
        return !!(xhr && xhr.status === 401);
    },

    messageFrom: function(xhr, data) {
        if (data && typeof data.message === 'string' && data.message) return data.message;
        try {
            var parsed = JSON.parse((xhr && xhr.responseText) || 'null');
            if (parsed && typeof parsed.message === 'string' && parsed.message) return parsed.message;
        } catch (e) {}
        return '';
    },

    fail: function(message, quiet) {
        this.message = typeof message === 'string' && message ? message : '<%:Sign-in token is invalid or expired, please sign in again%>';
        var wasValid = this.valid;
        this.valid = false;
        if (wasValid) {
            var list = this.listeners.slice();
            for (var i = 0; i < list.length; i++) {
                try { list[i](this.message); } catch (e) {}
            }
        }
        if (!quiet && !this.notified) {
            this.notified = true;
            if (typeof ocToast === 'function') ocToast(this.message, 'error');
        }
    },

    reset: function() {
        this.valid = true;
        this.notified = false;
        this.message = '';
    },

    onInvalid: function(listener) {
        if (typeof listener !== 'function') return null;
        if (this.listeners.indexOf(listener) < 0) this.listeners.push(listener);
        return listener;
    }
};
window.ocOixAuth = OixAuth;

(function() {
    if (ApiCredentialManager.installXhrGuard()) return;
    function retry() {
        if (!ApiCredentialManager.installXhrGuard()) return;
        document.removeEventListener('DOMContentLoaded', retry);
        window.removeEventListener('load', retry);
    }
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', retry);
    window.addEventListener('load', retry);
})();

// keep toasts clear of the floating action buttons (CSS default when the page has none)
function ocToastClearance() {
    var clearance = 86;
    var floats = document.querySelectorAll('.oc-usage-help-float');
    for (var i = 0; i < floats.length; i++) {
        var r = floats[i].getBoundingClientRect();
        if (!r.width && !r.height) continue;
        var need = window.innerHeight - r.top + 12;
        if (need > clearance) clearance = need;
    }
    return clearance;
}

// input modal replacing native prompt() (unavailable in embedded browsers);
// onSubmit(value, setError, close)
function ocPrompt(title, value, onSubmit) {
    var overlay = document.createElement('div');
    overlay.className = 'oc oc-prompt-overlay';
    overlay.innerHTML =
        '<div class="oc-prompt" role="dialog" aria-modal="true">' +
        '<div class="oc-prompt-title"></div>' +
        '<input class="oc-prompt-input" type="text" spellcheck="false">' +
        '<div class="oc-prompt-error" role="alert"></div>' +
        '<div class="oc-prompt-actions">' +
        '<button type="button" class="footer-btn oc-prompt-cancel"></button>' +
        '<button type="button" class="footer-btn oc-prompt-ok"></button>' +
        '</div></div>';
    var win = overlay.firstElementChild;
    var input = win.querySelector('.oc-prompt-input');
    var err = win.querySelector('.oc-prompt-error');
    var prevFocus = document.activeElement;
    win.querySelector('.oc-prompt-title').textContent = title || '';
    win.querySelector('.oc-prompt-cancel').textContent = '<%:Cancel%>';
    win.querySelector('.oc-prompt-ok').textContent = '<%:OK%>';
    input.value = value || '';
    function close() {
        if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
        document.removeEventListener('keydown', onKey, true);
        if (prevFocus && prevFocus.focus) prevFocus.focus();
    }
    function submit() {
        onSubmit(input.value.trim(), function(text) { err.textContent = text || ''; }, close);
    }
    function onKey(e) {
        if (e.key === 'Escape') { e.preventDefault(); close(); }
        else if (e.key === 'Enter' && e.target === input) { e.preventDefault(); submit(); }
    }
    win.querySelector('.oc-prompt-cancel').addEventListener('click', close);
    win.querySelector('.oc-prompt-ok').addEventListener('click', submit);
    overlay.addEventListener('click', function(e) { if (e.target === overlay) close(); });
    document.addEventListener('keydown', onKey, true);
    document.body.appendChild(overlay);
    input.focus();
    input.select();
    return overlay;
}

// confirm modal: resolves the chosen button value, null when dismissed (Esc/backdrop);
// options.buttons: {label, value, kind: 'primary' | 'danger'}
function ocConfirm(options) {
    options = options || {};
    return new Promise(function(resolve) {
        var overlay = document.createElement('div');
        overlay.className = 'oc oc-confirm-overlay';
        var buttonsHtml = '';
        (options.buttons || []).forEach(function(b, i) {
            var kind = b.kind === 'primary' ? ' oc-confirm-primary'
                : (b.kind === 'danger' ? ' oc-confirm-danger' : '');
            buttonsHtml += '<button type="button" class="oc-confirm-btn' + kind +
                '" data-index="' + i + '"></button>';
        });
        overlay.innerHTML =
            '<div class="oc-confirm" role="dialog" aria-modal="true">' +
            '<div class="oc-confirm-title"></div>' +
            '<div class="oc-confirm-body"></div>' +
            '<div class="oc-confirm-actions">' + buttonsHtml + '</div>' +
            '</div>';
        var win = overlay.firstElementChild;
        var prevFocus = document.activeElement;
        if (options.title) {
            win.querySelector('.oc-confirm-title').textContent = options.title;
        } else {
            win.querySelector('.oc-confirm-title').remove();
        }
        win.querySelector('.oc-confirm-body').textContent = options.body || '';
        var nodes = win.querySelectorAll('.oc-confirm-btn');
        var i;
        for (i = 0; i < nodes.length; i++) {
            nodes[i].textContent = (options.buttons[i] && options.buttons[i].label) || '';
            nodes[i].addEventListener('click', (function(index) {
                return function() { close(options.buttons[index].value); };
            })(i));
        }
        function close(value) {
            if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
            document.removeEventListener('keydown', onKey, true);
            if (prevFocus && prevFocus.focus) prevFocus.focus();
            resolve(value);
        }
        function onKey(e) {
            if (e.key === 'Escape') {
                e.preventDefault();
                e.stopPropagation();
                close(null);
            }
        }
        overlay.addEventListener('click', function(e) { if (e.target === overlay) close(null); });
        document.addEventListener('keydown', onKey, true);
        document.body.appendChild(overlay);
        if (nodes.length) nodes[0].focus();
    });
}

// Touch screens cannot hover, so a title that is the only description of an icon is unreachable
// there: the first tap shows it and swallows the action, the second one inside the window runs
// it. Only an information icon takes that first tap; every control acts at once and keeps its
// title for the desktop hover.
var OC_TIP_ARM_MS = 5000;
var ocTouchTip = { el: null, at: 0, box: null, timer: null, media: null };

// A control cannot be recognised by tag alone: the myip unlock ribbon is a span that spends its
// busy state with the default cursor, yet every tap on it acts. Recording the click binding at
// registration catches those without a list; nodeType 1 keeps document-level listeners out.
var OC_CLICKABLE = window.WeakSet ? new WeakSet() : null;
(function() {
    if (!OC_CLICKABLE || !window.EventTarget || window.ocClickTracked) return;
    window.ocClickTracked = true;
    var proto = EventTarget.prototype, add = proto.addEventListener;
    proto.addEventListener = function(type, fn, opts) {
        if (type === 'click' && this && this.nodeType === 1) OC_CLICKABLE.add(this);
        return add.call(this, type, fn, opts);
    };
})();

function ocTouchTipActive() {
    if (!ocTouchTip.media) ocTouchTip.media = window.matchMedia ? window.matchMedia('(hover: none)') : null;
    return !!(ocTouchTip.media && ocTouchTip.media.matches);
}

function ocTouchTipHide() {
    clearTimeout(ocTouchTip.timer);
    ocTouchTip.timer = null;
    if (ocTouchTip.box) ocTouchTip.box.classList.remove('show');
    if (ocTouchTip.el) ocTouchTip.el.classList.remove('oc-tip-armed');
    ocTouchTip.el = null;
}

function ocTouchTipShow(target, text) {
    var box = ocTouchTip.box;
    if (!box) {
        box = ocTouchTip.box = document.createElement('div');
        box.className = 'oc-touch-tip';
        document.body.appendChild(box);
    }
    box.textContent = text;
    box.classList.add('show');
    var rect = target.getBoundingClientRect();
    var left = rect.left + rect.width / 2 - box.offsetWidth / 2;
    var top = rect.top - box.offsetHeight - 8;
    left = Math.max(6, Math.min(left, window.innerWidth - box.offsetWidth - 6));
    if (top < 6) top = Math.min(rect.bottom + 8, window.innerHeight - box.offsetHeight - 6);
    box.style.left = Math.round(left) + 'px';
    box.style.top = Math.round(top) + 'px';
    target.classList.add('oc-tip-armed');
    ocTouchTip.timer = setTimeout(ocTouchTipHide, OC_TIP_ARM_MS);
}

// True when the element answers a tap itself: a control tag, a pointer cursor (inline handlers
// such as the subscription arrows are not recorded), or a recorded click listener up the tree.
function ocTouchTipIsControl(host) {
    var up;
    if (host.closest('button, label, [role="button"]')) return true;
    if (window.getComputedStyle && window.getComputedStyle(host).cursor === 'pointer') return true;
    if (!OC_CLICKABLE) return false;
    for (up = host; up && up !== document.body; up = up.parentElement) {
        if (OC_CLICKABLE.has(up)) return true;
    }
    return false;
}

// Answers the element to highlight plus the text to show, or null when this tap should act.
// An information icon shows its wording only in the title and draws an SVG icon; a status dot,
// a colour swatch or an image is an indicator and never takes the tap.
function ocTouchTipLookup(node) {
    var host = node && node.closest ? node.closest('[title]') : null;
    if (!host) return null;
    var text = (host.getAttribute('title') || '').trim();
    if (!text) return null;
    // innerText is what the eye sees, so a label hidden at this width still counts as an icon
    var wording = host.innerText;
    if (wording === undefined) wording = host.textContent;
    if ((wording || '').trim()) return null;
    if (host.tagName.toLowerCase() !== 'svg' && !host.querySelector('svg')) return null;
    if (ocTouchTipIsControl(host)) return null;
    return { host: host, text: text };
}

function ocTouchTipClick(e) {
    if (!ocTouchTipActive()) return;
    var hit = ocTouchTipLookup(e.target);
    var target = hit && hit.host;
    if (!target) {
        ocTouchTipHide();
        return;
    }
    if (ocTouchTip.el === target && Date.now() - ocTouchTip.at < OC_TIP_ARM_MS) {
        ocTouchTipHide();
        return;
    }
    e.preventDefault();
    e.stopPropagation();
    ocTouchTipHide();
    ocTouchTip.el = target;
    ocTouchTip.at = Date.now();
    ocTouchTipShow(target, hit.text);
}

function ocInitTouchTips() {
    // pages that embed a template with its own common.js include would bind a second listener
    if (window.ocTouchTipsBound) return;
    window.ocTouchTipsBound = true;
    document.addEventListener('click', ocTouchTipClick, true);
    window.addEventListener('scroll', ocTouchTipHide, true);
    window.addEventListener('resize', ocTouchTipHide);
}

function ocRowSwap(elem, up, store) {
    var tr = elem.parentNode;
    var rows = [];
    var ids = [];
    var input, node, pos, target, n, i;

    while (tr && tr.nodeName.toLowerCase() !== 'tr') {
        tr = tr.parentNode;
    }
    if (!tr || !tr.parentNode) return false;

    for (i = 0; i < tr.parentNode.childNodes.length; i++) {
        node = tr.parentNode.childNodes[i];
        if (node.nodeType === 1 && node.nodeName.toLowerCase() === 'tr' && node.id) {
            rows.push(node);
        }
    }

    pos = rows.indexOf(tr);
    target = up ? pos - 1 : pos + 1;
    if (pos < 0 || target < 0 || target >= rows.length) return false;

    if (up) {
        tr.parentNode.insertBefore(tr, rows[target]);
    } else if (target + 1 < rows.length) {
        tr.parentNode.insertBefore(tr, rows[target + 1]);
    } else {
        tr.parentNode.appendChild(tr);
    }

    n = 0;
    for (i = 0; i < tr.parentNode.childNodes.length; i++) {
        node = tr.parentNode.childNodes[i];
        if (node.nodeType === 1 && node.nodeName.toLowerCase() === 'tr' && node.id) {
            node.classList.remove('cbi-rowstyle-1');
            node.classList.remove('cbi-rowstyle-2');
            node.classList.add((n++ % 2) ? 'cbi-rowstyle-2' : 'cbi-rowstyle-1');

            var match = node.id.match(/-([^-]+)$/);
            if (match) ids.push(match[1]);
        }
    }

    input = document.getElementById(store);
    if (input) input.value = ids.join(' ');

    return false;
}

function ocUpdateConfigRow(btn) {
    if (!ApiCredentialManager.isValid()) return false;
    var filename = btn.getAttribute('data-filename') || '';
    var originalValue = btn.value;
    btn.disabled = true;
    btn.value = '<%:Updating Config...%>';
    XHR.post('<%=luci.dispatcher.build_url("admin", "services", "openclash", "update_config")%>', { filename: filename }, function(x, status) {
        if (ApiCredentialManager.isAuthFailure(x, status)) {
            btn.value = originalValue;
            btn.disabled = false;
            return;
        }
        if (x && x.status == 200 && status && status.status === 'success') {
            btn.value = '<%:Update Successful%>';
            if (window.ConfigEditor && typeof window.ConfigEditor.refreshIfOpen === 'function') {
                window.ConfigEditor.refreshIfOpen('/etc/openclash/config/' + filename, { quiet: true, keepDraft: true });
            }
        } else {
            btn.value = '<%:Update Failed%>';
        }
        setTimeout(function() {
            btn.value = originalValue;
            btn.disabled = false;
        }, 2000);
    });
    return false;
}

ocInitTheme();

if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', ocInitTabSections);
} else {
    ocInitTabSections();
}
ocInitTouchTips();
