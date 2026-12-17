// Mirrors the subscription address and its name/User-Agent into the dedicated module
// textarea until the user edits it; default links carry #name= and #ua=.
(function() {
    function field(selector) {
        return document.querySelector(selector);
    }

    function findInput() {
        return field('textarea[name$=".sub_overwrite_url"]');
    }

    function findAddress() {
        return field('textarea[name$=".address"]') || field('input[name$=".address"]');
    }

    function findName() {
        return field('input[name$=".name"]') || field('textarea[name$=".name"]');
    }

    function findUa() {
        return field('select[name$=".sub_ua"]') || field('input[name$=".sub_ua"]');
    }

    function defaultUrls() {
        var address = findAddress();
        var name = findName();
        var ua = findUa();
        var raw = address ? address.value : '';
        return ocBuildDefaultDedicatedLinks(raw, {
            subscriptionName: name ? name.value.trim() : '',
            subscriptionUrl: raw,
            ua: ua ? ua.value : ''
        });
    }

    function syncMirror() {
        var input = findInput();
        if (!input || input.dataset.ocSubManual === '1') return;
        input.value = defaultUrls();
    }

    function bindField(el, marker, events) {
        if (!el || el.dataset[marker] === '1') return;
        el.dataset[marker] = '1';
        events.forEach(function(evt) {
            el.addEventListener(evt, syncMirror);
        });
    }

    function bind() {
        var input = findInput();
        if (!input) return false;
        var address = findAddress();
        var name = findName();
        var ua = findUa();

        bindField(address, 'ocSubMirrorAddress', ['input', 'change']);
        bindField(name, 'ocSubMirrorName', ['input', 'change']);
        bindField(ua, 'ocSubMirrorUa', ['input', 'change']);

        if (input.dataset.ocSubMirrorInit === '1') return true;
        input.dataset.ocSubMirrorInit = '1';
        var mirror = defaultUrls();
        var current = input.value.trim();
        var rawAddress = address ? address.value.trim() : '';
        var legacyBare = ocExtractDedicatedUrls(rawAddress).join('\n');
        if (!current || current === legacyBare) {
            input.value = mirror;
            input.dataset.ocSubManual = '0';
        } else if (current === mirror || (rawAddress && current === rawAddress)) {
            input.value = mirror;
            input.dataset.ocSubManual = '0';
        } else {
            input.dataset.ocSubManual = '1';
        }
        input.addEventListener('input', function() {
            input.dataset.ocSubManual = '1';
        });
        return true;
    }

    function start() {
        if (bind()) return;
        if (window.MutationObserver) {
            var observer = new MutationObserver(function() {
                if (bind()) observer.disconnect();
            });
            observer.observe(document.documentElement, { childList: true, subtree: true });
        } else {
            document.addEventListener('change', function() {
                setTimeout(bind, 0);
            }, true);
        }
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', start);
    } else {
        start();
    }
})();
