// Shared test buttons for the multi-instance stream option template.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the "openclash/translate_js" controller action.

function ocStreamTest(btn, kind, type, idName) {
    if (!ApiCredentialManager.isValid()) return false;
    // the probe now streams the script output verbatim, so the catalog comes first
    ocI18nReady();
    var legend = document.getElementById(kind + '-' + idName + '-test-state');
    var output = document.getElementById(kind + '-' + idName + '-test-output');
    ocConfirm({
        title: '<%:Start Test%>',
        body: '<%:Network instability may occur during testing, Are you sure want to start test?%>',
        buttons: [
            { label: '<%:Cancel%>', value: null },
            { label: '<%:OK%>', value: 'start', kind: 'primary' }
        ]
    }).then(function(choice) {
        if (choice !== 'start') return;
        if (legend && output) {
            var title = kind === 'manual' ? '<%:Unlock Test Result%>' : '<%:All Proxies Test Result%>';
            output.innerHTML =
                '<div class="oc-oplog"><div class="oc-oplog-h"><b>' + title + '</b><span class="oc-oplog-live"><i></i>LIVE</span></div>' +
                '<div class="oc-oplog-body">' + ocSpinnerRow('<%:Waiting for command to complete...%>') + '</div></div>';
            legend.textContent = '<%:Collecting data...%>';
            legend.parentNode.classList.remove('oc-hidden');
            legend.style.display = 'none';
        }
        var xhr = ApiCredentialManager.xhr({ ocAllowInvalid: true, ocPriority: 1, ocLane: 'stream' });
        xhr.timeout = 0;
        var url = btn.getAttribute('data-url') + '?type=' + encodeURIComponent(type);
        xhr.open('GET', url, true);
        xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
        var editorName = kind === 'manual' ? 'manual_stream_unlock_test' : 'all_proxies_stream_test';
        var editor = null, editorReady = false, authAborted = false;
        function stopForAuth() {
            if (authAborted) return;
            authAborted = true;
            ApiCredentialManager.fail();
            var message = ApiCredentialManager.message || '<%:Something Wrong While Testing...%>';
            if (legend) {
                legend.style.display = '';
                legend.textContent = message;
            }
            if (output) {
                output.innerHTML = '<span class="error"></span>';
                output.querySelector('.error').textContent = message;
            }
        }
        function updateStreamOutput() {
            if (authAborted) return;
            var raw = xhr.responseText || '';
            if (!editor || !editor.setValue) return;
            editor.setValue(raw.split('\n').map(function(l) { return ocTranslateLogLine(l.trim()); }).filter(function(l) { return l !== ''; }).join('\n'));
            editor.dispatch({ selection: { anchor: editor.state.doc.length } });
            if (editor.scrollDOM) editor.scrollDOM.scrollTop = editor.scrollDOM.scrollHeight;
        }
        xhr.onprogress = function() {
            if (authAborted) return;
            if (ApiCredentialManager.isAuthFailure(xhr)) {
                stopForAuth();
                return;
            }
            if (!editorReady) {
                output.innerHTML = '<div class="oc-oplog"><div class="oc-oplog-h"><b>' + title + '</b><span class="oc-oplog-live"><i></i>LIVE</span></div><div class="oc-editor-host"></div></div>';
                var ta = document.createElement('textarea');
                output.querySelector('.oc-editor-host').appendChild(ta);
                log_editor(ta, editorName, true, '600px', '250px', function(v) {
                    editor = v;
                    updateStreamOutput();
                });
                editorReady = true;
            }
            updateStreamOutput();
        };
        xhr.onload = function() {
            if (authAborted) return;
            if (ApiCredentialManager.isAuthFailure(xhr)) {
                stopForAuth();
                return;
            }
            updateStreamOutput();
            if (authAborted) return;
            legend.textContent = kind === 'manual' ? '<%:Unlock Test Result%>' : '<%:All Proxies Test Result%>';
            if (xhr.status != 200 && xhr.responseText == "") {
                output.innerHTML = '<span class="error"><%:Something Wrong While Testing...%></span>';
            }
        };
        xhr.ontimeout = function() {
            if (authAborted) return;
            if (xhr.responseText == "") {
                output.innerHTML = '<span class="error"><%:Request Timeout...%></span>';
            }
        };
        xhr.onerror = function() {
            if (authAborted) return;
            if (xhr.responseText == "") {
                output.innerHTML = '<span class="error"><%:Something Wrong While Testing...%></span>';
            }
        };
        xhr.send();
    });
}
