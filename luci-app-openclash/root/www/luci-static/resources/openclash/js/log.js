// Extracted from luasrc/view/openclash/log.htm - edit this file, not the template.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the "openclash/translate_js" controller action.

var logPoller = null;
var s;
var log_pos = 0;
var logTotalLines = 0;
var logFileSize = 0;
var logInitialized = false;
var lv = document.getElementById('cbid.openclash.config.clog');
var cl = document.getElementById('core_log');
var dl = document.getElementById('debug_log');
var animatingOC = false;
var animatingCore = false;
var animatingDebug = false;
var coreWebSocket = null;
var coreLogBuffer = [];
var currentLogLevel = 'info';
var wsRetryDelay = 2000;
var wsRetryTimer = null;
var isPolling = false;
var core_refresh = true;
var wsHasData = false;
var coreEditorInitialized = false;
var editor_oc;
var editor_core;
var editor_debug;
var coreLogAccumulator = '';
var coreLogLines = [];
var logMaxLines = 5000;
var pollInterval = 1000;
// A refresh_log request only reads new bytes now, so a fixed short interval burns very
// little; poll quickly only while output is arriving.
var pollFastInterval = 400;
var pollIdleInterval = 1000;
var pollFastLeft = 0;
var logCascade = null;
var wsFlushTimer = 0;
var debugRenderToken = 0;
// LF-normalized copy of the source the debug view currently shows (textarea values drop CR)
var debugRenderedSrc = '';
var tabPanes = document.getElementsByClassName('dom');
var activeTabPane = -1;

activateTabPane(0);
// the first poll already has OC lines to translate, so start the catalog fetch now
ocI18nReady();

// WebSocket lines used to wait for the next poll (5s on the core tab) before they were drawn.
// They are batched here instead, so a burst still costs one render but the delay is ~80ms.
function scheduleCoreFlush() {
    if (wsFlushTimer) return;
    wsFlushTimer = setTimeout(function() {
        wsFlushTimer = 0;
        if (!coreLogBuffer.length) return;
        var pending = line_tolocal(coreLogBuffer);
        coreLogBuffer = [];
        if (editor_core && activeTabPane === 1) {
            smoothlyDisplayLogs(pending, editor_core, true, '', true);
        } else {
            accumulateCoreLog(pending);
        }
        applyLogPlaceholders();
    }, 80);
}

// Keeps the request rate at 400ms while output is arriving and 1s once it stops, so a
// burst is still picked up quickly without polling the device for nothing.
function adjustPollInterval(hasUpdate) {
    if (hasUpdate) {
        pollFastLeft = 5;
        pollInterval = pollFastInterval;
        return;
    }
    if (pollFastLeft > 0) {
        pollFastLeft--;
        pollInterval = pollFastInterval;
        return;
    }
    pollInterval = pollIdleInterval;
}

function accumulateCoreLog(linesArr) {
    var reversed = linesArr.slice().reverse();
    var hasEllipsis, realCount;
    if (coreLogLines.length > 0 && reversed.length > 0 && reversed[reversed.length - 1] === coreLogLines[0]) {
        reversed.pop();
    }
    if (reversed.length > 0) {
        coreLogLines = reversed.concat(coreLogLines);
    }
    hasEllipsis = coreLogLines.length > 0 && coreLogLines[coreLogLines.length - 1] === '...';
    realCount = coreLogLines.length - (hasEllipsis ? 1 : 0);
    if (realCount >= logMaxLines) {
        coreLogLines = coreLogLines.slice(0, logMaxLines - 1);
        coreLogLines.push('...');
    } else if (hasEllipsis) {
        coreLogLines.pop();
    }
    coreLogAccumulator = coreLogLines.join('\n');
    if (!editor_core) cl.value = coreLogAccumulator;
}

function setLogTab(log_level) {
    var radio = document.getElementsByName("radios");
    for (i=0; i<radio.length; i++) {
        if (radio[i].value == log_level && ! radio[i].checked) {
            radio[i].checked = true;
        }
    }
};

function get_log_level() {
    ApiCredentialManager.get('<%=url("admin", "services", "openclash", "log_level")%>', null, function(x, status) {
        if (x && x.status == 200 && status.log_level != "") {
            currentLogLevel = status.log_level;
            setLogTab(currentLogLevel);
            coreLogWebSocket();
        }
    });
};

function switch_log_level(value)
{
    if (!ApiCredentialManager.isValid()) return false;
    if (!coreWebSocket || coreWebSocket.readyState !== WebSocket.OPEN) {
        ApiCredentialManager.get('<%=url("admin", "services", "openclash", "switch_log")%>', {log_level: value}, function(x, status) {
            if (ApiCredentialManager.isAuthFailure(x, status)) return;
            if (!x || x.status != 200) {
                ocToast('<%:Switch failed%>', 'error');
                return
            }
        });
    }

    currentLogLevel = value;
    setLogTab(currentLogLevel);
    coreLogWebSocket();
    return true;
};

function stop_refresh() {
    ocGetLogPoller().stop();
    coreLogWebSocketStop();
    return
};

function start_refresh() {
    if (!ApiCredentialManager.isValid()) return;
    ocGetLogPoller().stop();
    coreLogWebSocket();
    ocGetLogPoller().restart(false);
    return
};

function toggle_refresh(btn) {
    if (!ApiCredentialManager.isValid()) return false;
    var paused = btn.dataset.paused === '1';
    if (paused) start_refresh(); else stop_refresh();
    setRefreshButton(btn, !paused);
    return false;
};

function setRefreshButton(btn, paused) {
    btn.dataset.paused = paused ? '1' : '0';
    var use = btn.querySelector('use');
    if (use) use.setAttribute('href', paused ? '#oc-icon-player-play' : '#oc-icon-player-pause');
    var span = btn.querySelector('span');
    if (span) span.textContent = paused ? '<%:Start Refresh%>' : '<%:Stop Refresh%>';
    btn.classList.toggle('active', paused);
};

function createAndDownloadFile(fileName, content) {
    ocDownloadBlob(new Blob([content]), fileName);
};

function download_log(){
    var dt = new Date();
    var timestamp = dt.getFullYear()+"-"+(dt.getMonth()+1)+"-"+dt.getDate()+"-"+dt.getHours()+"-"+dt.getMinutes()+"-"+dt.getSeconds();

    var activeTabId = 0;
    var titles = document.getElementsByName('tab-header');
    for(var i=0; i<titles.length; i++){
        if(titles[i].className === 'oc-tab') {
            activeTabId = i;
            break;
        }
    }

    var downloadContent = "";

    if (activeTabId === 2) {
        var debug_content = dl.value || '';
        if (!debug_content.trim()) return;
        downloadContent += debug_content;
        createAndDownloadFile("OpenClash-Debug-"+timestamp+".log", downloadContent);
        return;
    }

    var oc_content = "";
    if (typeof editor_oc !== 'undefined' && editor_oc) {
        oc_content = editor_oc.getValue();
    } else if (lv && lv.value) {
        oc_content = lv.value;
    } else if (lv && lv.innerHTML) {
        oc_content = lv.innerHTML;
    }

    oc_content = oc_content.split('\n').filter(function(line) {
        return line.indexOf("】" + '<%:Downloading URL%>' + "【") === -1;
    }).join('\n');

    var core_content = "";
    if (typeof editor_core !== 'undefined' && editor_core) {
        core_content = editor_core.getValue();
    } else if (cl && cl.value) {
        core_content = cl.value;
    } else if (cl && cl.innerHTML) {
        core_content = cl.innerHTML;
    }

    if (!oc_content.trim() && !core_content.trim()) {
        return;
    }

    if (oc_content.trim()) {
        downloadContent += "" + '<%:Plugin Logs%>' + ":\n" + oc_content + "\n\n";
    }
    if (core_content.trim()) {
        downloadContent += "" + '<%:Core Logs%>' + ":\n" + core_content;
    }

    createAndDownloadFile("OpenClash-"+timestamp+".log", downloadContent);
    return;
};

function restoreDebugEditor() {
    var wrapper = document.getElementById('debug-render-wrapper');
    var rendered = document.getElementById('debug-rendered');
    if (wrapper) { wrapper.style.display = 'none'; }
    if (rendered) { rendered.innerHTML = ''; }
    debugRenderToken++;
    debugRenderedSrc = '';
    dl.value = "";
    if (typeof editor_debug !== 'undefined' && editor_debug) {
        dropPendingLog(editor_debug);
        editor_debug.setValue("");
        if (editor_debug.dom) {
            editor_debug.dom.style.setProperty('display', '', 'important');
        }
        editor_debug.refresh();
    }
}

function del_log() {
    if (!ApiCredentialManager.isValid()) return;
    var activeTabId = 0;
    var titles = document.getElementsByName('tab-header');
    for(var i=0; i<titles.length; i++){
        if(titles[i].className === 'oc-tab') {
            activeTabId = i;
            break;
        }
    }

    if (activeTabId === 2) {
        ApiCredentialManager.get('<%=url("admin", "services", "openclash", "del_log")%>', {type: "debug"}, function(x, data){
            if (ApiCredentialManager.isAuthFailure(x, data)) return;
            if (!(x && x.status == 200)) return;
            restoreDebugEditor();
            ensureDebugEditor();
        });
    } else {
        ApiCredentialManager.get('<%=url("admin", "services", "openclash", "del_log")%>', null, function(x, data){
            if (ApiCredentialManager.isAuthFailure(x, data)) return;
            if (!(x && x.status == 200)) return;
            resetLogDisplay();
            log_pos = 0;
            logTotalLines = 0;
            logFileSize = 0;
            logInitialized = false;
            applyLogPlaceholders();
        });
    }
    return
};

function getWebSocketConnectionInfo(callback) {
    ApiCredentialManager.get('<%=url("admin", "services", "openclash", "conn_status")%>', null, function(x, status) {
        if (x && x.status == 200 && status) {
            callback(status);
        } else {
            callback(null);
        }
    });
}

function coreLogWebSocketStop() {
    if (wsRetryTimer) {
        clearTimeout(wsRetryTimer);
        wsRetryTimer = null;
    }

    var ws = coreWebSocket;
    coreWebSocket = null;

    if (!ws) return;

    ["onopen", "onmessage", "onerror", "onclose"].forEach(function(event) {
        try {
            ws[event] = null;
        } catch (e) {}
    });

    try {
        if (ws.readyState !== WebSocket.CLOSED && ws.readyState !== WebSocket.CLOSING) {
            ws.close();
        }
    } catch (e) {}

    coreLogBuffer = [];
    wsHasData = false;
}

function coreLogWebSocketRetry() {
    wsRetryTimer = setTimeout(function() {
        coreLogWebSocket();
    }, wsRetryDelay);
}

function coreLogWebSocket() {
    coreLogWebSocketStop();

    getWebSocketConnectionInfo(function(status) {
        if (!status || !status.daip || !status.cn_port || !status.clash) {
            return;
        }

        var token = status.dase;
        var level = currentLogLevel;
        var wsUrl = ocGetDashboardWebSocketOrigin(status) + "/logs?token=" + encodeURIComponent(token || "") + "&level=" + encodeURIComponent(level);

        try {
            coreWebSocket = new WebSocket(wsUrl);
            coreWebSocket.onopen = function() {
                coreLogBuffer = [];
                wsHasData = false;
            };

            coreWebSocket.onmessage = function(event) {
                if (event.data) {
                    try {
                        var msgData = JSON.parse(event.data);
                        if (msgData && msgData.payload) {
                            wsHasData = true;
                            var now = new Date();
                            var timestamp = now.getFullYear() + "-" + ocPad2(now.getMonth() + 1) + "-" + ocPad2(now.getDate()) + " " +
                                           ocPad2(now.getHours()) + ":" + ocPad2(now.getMinutes()) + ":" + ocPad2(now.getSeconds());
                            var type = msgData.type || 'info';
                            var translatedType = ocLogLevelText(type);
                            coreLogBuffer.push(timestamp + " [" + translatedType + "] " + msgData.payload);
                            scheduleCoreFlush();
                        }
                    } catch (e) {
                        coreLogWebSocketRetry();
                    }
                }
            };

            coreWebSocket.onerror = function(error) {
                coreLogWebSocketRetry();
            };

            coreWebSocket.onclose = function(event) {
                coreWebSocket = null;
                if (!event.wasClean) {
                    coreLogWebSocketRetry();
                }
            };
        } catch (e) {
            coreLogWebSocketRetry();
        }
    });
}

function gen_debug_logs()
{
    if (!ApiCredentialManager.isValid()) return;
    var btn = document.getElementById('gen_debug_button');
    var btnText = btn ? btn.querySelector('span') : null;
    var btnSvg = btn ? btn.querySelector('svg') : null;
    var originalText = btnText ? btnText.textContent : '';
    var originalSvg = btnSvg ? btnSvg.outerHTML : '';
    if (btn) {
        if (btnText) { btnText.textContent = '<%:Generating...%>'; }
        btn.disabled = true;
        if (btnSvg) {
            btnSvg.replaceWith(ocSpinner('oc-btn-spinner'));
        }
    }

    function restoreGenerateBtn() {
        if (!btn) return;
        if (btnText) { btnText.textContent = originalText; }
        btn.disabled = false;
        var sp = btn.querySelector('.loading-spinner');
        if (sp) { sp.outerHTML = originalSvg; }
    }

    restoreDebugEditor();

    var titles = document.getElementsByName('tab-header');
    if (titles.length > 2 && titles[2].className !== 'oc-tab') {
        titles[2].click();
    }

    ensureDebugEditor();

    var lastLen = 0;
    ApiCredentialManager.stream('GET', '<%=url("admin", "services", "openclash", "gen_debug_logs")%>', null, {
        onProgress: function(xhr, text) {
            if (xhr.ocAuthBlocked || (xhr.status && xhr.status !== 200)) return;
            if (text.length <= lastLen) return;
            lastLen = text.length;
            var lines = text.split('\n');
            lines.pop();
            if (lines.length > 0 && lines[0].length === 8192 && /^ +$/.test(lines[0])) {
                lines.shift();
            }
            var preview = lines.join('\n');
            if (editor_debug && editor_debug.setValue) {
                editor_debug.setValue(preview);
                if (editor_debug.scrollDOM) editor_debug.scrollDOM.scrollTop = editor_debug.scrollDOM.scrollHeight;
            } else {
                dl.value = preview;
            }
        },
        onLoad: function(xhr) {
            restoreGenerateBtn();
            if (xhr.ocAuthBlocked || ApiCredentialManager.isAuthFailure(xhr)) return;
            var finalText = xhr.responseText || '';

            if (xhr.status != 200 && finalText == "") {
                if (editor_debug && editor_debug.setValue) {
                    editor_debug.setValue('<%:Some error occurred!%>');
                } else {
                    dl.value = '<%:Some error occurred!%>';
                }
                return;
            }

            // reload after sed, because log changed
            load_debug_log();
        },
        onTimeout: function(xhr) {
            restoreGenerateBtn();
            if (xhr.responseText == "") {
                if (editor_debug && editor_debug.setValue) {
                    editor_debug.setValue('<%:Request Timeout...%>');
                } else {
                    dl.value = '<%:Request Timeout...%>';
                }
            }
        },
        onError: function(xhr) {
            restoreGenerateBtn();
            if (xhr.responseText == "") {
                if (editor_debug && editor_debug.setValue) {
                    editor_debug.setValue('<%:Some error occurred!%>');
                } else {
                    dl.value = '<%:Some error occurred!%>';
                }
            }
        }
    }, { ocAllowInvalid: true, ocPriority: 1, ocLane: 'stream' });
    return;
};

function ensureDebugEditor() {
    if (typeof markdown_editor !== 'function' || !dl) return;
    if (dl.parentNode.ocQueueStarted) return;
    markdown_editor(dl, 'debug', true, '100%', '540px');
}

function load_debug_log()
{
    if (!ApiCredentialManager.isValid()) return;
    ApiCredentialManager.get('<%=url("admin", "services", "openclash", "get_debug_logs")%>', null, function(x, status) {
        if (ApiCredentialManager.isAuthFailure(x, status)) return;
        if (x && x.status == 200 && x.responseText != "")
        {
            dl.value = x.responseText;
            if (typeof editor_debug !== 'undefined' && editor_debug && editor_debug.setValue) {
                editor_debug.setValue(x.responseText);
                setCursorToFirstLineEnd(editor_debug);
            }
            if (x.responseText.replace(/\r/g, '') !== debugRenderedSrc) renderDebugView();
        }
        else
        {
            ensureDebugEditor();
        }
    });
};

function line_tolocal(input) {
    var trans_local = new Array();
    var local_count = 0;
    var lines;

    if (Array.isArray(input)) {
        lines = input;
    } else {
        lines = input.trim().split('\n');
    }

    for (var i = 0; i < lines.length; i++) {
        var v = lines[i];
        if (!v) continue;

        try {
            if (v.indexOf('time=') >= 0) {
                var regex = /(time=)"([^"]*)"/g;
                var res = regex.exec(v);

                if (res) {
                    var dt = new Date(res[2]);

                    if (!isNaN(dt.getTime())) {
                        var timestamp = dt.getFullYear() + "-" + ocPad2(dt.getMonth() + 1) + "-" + ocPad2(dt.getDate()) + " " +
                                       ocPad2(dt.getHours()) + ":" + ocPad2(dt.getMinutes()) + ":" + ocPad2(dt.getSeconds());
                        var levelMatch = v.match(/level=(\w+)/);
                        var level = levelMatch ? levelMatch[1] : 'info';
                        var translatedLevel = ocLogLevelText(level);
                        var msgMatch = v.match(/msg="(.*)"/);
                        var msg = msgMatch ? msgMatch[1] : '';
                        trans_local[local_count] = timestamp + " [" + translatedLevel + "] " + msg;
                        local_count++;
                        continue;
                    }
                }
            }
        } catch (e) {}

        trans_local[local_count] = v;
        local_count++;
    }

    return trans_local;
};

function setCursorToFirstLineEnd(editor) {
    if (!editor || !editor.state) return;
    var doc = editor.state.doc;
    if (doc.lines >= 1) {
        var fl = doc.line(1);
        editor.dispatch({ selection: { anchor: fl.to }, scrollIntoView: true });
    }
}

function ocLimitLogText(content) {
    var lines = content.split('\n');
    while (lines.length > 0 && lines[lines.length - 1] === '') lines.pop();
    var hasEllipsis = lines.length > 0 && lines[lines.length - 1] === '...';
    var realCount = lines.length - (hasEllipsis ? 1 : 0);
    if (realCount >= logMaxLines) {
        lines = lines.slice(0, logMaxLines - 1);
        lines.push('...');
    } else if (hasEllipsis) {
        lines.pop();
    }
    return lines.join('\n');
}

function trimEditorLog(view) {
    var doc = view.state.doc;
    var lastText = doc.lines > 0 ? doc.line(doc.lines).text : '';
    var realCount = doc.lines - (lastText === '...' ? 1 : 0);
    if (realCount < logMaxLines) return false;
    view.dispatch({ changes: { from: doc.line(logMaxLines - 1).to, to: doc.length, insert: '\n...' } });
    return true;
}

// A second transaction in the same tick re-baselines CM6's scroll anchor, so the
// prepend and the tail trim must reach the editor as one transaction.
function prependEditorLog(view, text) {
    if (!text) return;
    var incoming = text.charAt(text.length - 1) === '\n' ? text.slice(0, -1) : text;
    var parts = incoming.split('\n');
    var n = parts.length;
    var doc = view.state.doc;
    var lastText = doc.lines > 0 ? doc.line(doc.lines).text : '';
    var realOld = doc.lines - (lastText === '...' ? 1 : 0);
    if (n > logMaxLines - 1) {
        view.dispatch({ changes: { from: 0, to: doc.length, insert: parts.slice(0, logMaxLines - 1).join('\n') + '\n...' } });
        return;
    }
    // The ellipsis-only document is the empty-type placeholder, not retained old content.
    if (realOld === 0 && lastText === '...') {
        view.dispatch({ changes: { from: 0, to: doc.length, insert: incoming } });
        return;
    }
    if (realOld + n >= logMaxLines) {
        var keepOld = logMaxLines - 1 - n;
        if (keepOld <= 0) {
            view.dispatch({ changes: { from: 0, to: doc.length, insert: incoming + '\n...' } });
            return;
        }
        var changes = [{ from: 0, insert: text }];
        changes.push({ from: doc.line(keepOld).to, to: doc.length, insert: '\n...' });
        view.dispatch({ changes: changes });
        return;
    }
    view.dispatch({ changes: { from: 0, insert: text } });
}

function dropPendingLog(target) {
    if (!target) return;
    clearTimeout(target.__flushTimer);
    target.__flushTimer = 0;
    target.__pendingLines = [];
}

// The log file can be truncated by another writer between polls, so the incremental
// stream has to start over without letting old animations or queued lines repaint.
function resetLogDisplay() {
    if (logCascade) {
        logCascade.cancelled = true;
        logCascade = null;
    }
    animatingOC = false;
    animatingCore = false;
    animatingDebug = false;
    if (wsFlushTimer) {
        clearTimeout(wsFlushTimer);
        wsFlushTimer = 0;
    }
    coreLogBuffer = [];
    coreLogAccumulator = '';
    coreLogLines = [];
    dropPendingLog(editor_oc);
    dropPendingLog(editor_core);
    dropPendingLog(editor_debug);
    if (lv) lv.value = '';
    if (cl) cl.value = '';
    if (typeof editor_oc !== 'undefined' && editor_oc) {
        editor_oc.setValue('');
    }
    if (typeof editor_core !== 'undefined' && editor_core) {
        editor_core.setValue('');
    }
}

function logTextHasRealLines(text) {
    var lines = String(text == null ? '' : text).split('\n');
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].replace(/\r$/, '');
        if (line !== '' && line !== '...') return true;
    }
    return false;
}

function logTextIsPlaceholder(text) {
    return String(text == null ? '' : text).replace(/\n+$/, '') === '...';
}

function currentOcLogText() {
    if (typeof editor_oc !== 'undefined' && editor_oc) return editor_oc.getValue();
    return lv ? lv.value : '';
}

function currentCoreLogText() {
    if (typeof editor_core !== 'undefined' && editor_core && activeTabPane === 1) return editor_core.getValue();
    return coreLogAccumulator;
}

function setOcLogText(text) {
    if (lv) lv.value = text;
    if (typeof editor_oc !== 'undefined' && editor_oc && editor_oc.getValue() !== text) {
        editor_oc.setValue(text);
    }
}

function setCoreLogText(text) {
    coreLogAccumulator = text;
    coreLogLines = text === '' ? [] : text.split('\n');
    if (cl) cl.value = text;
    if (typeof editor_core !== 'undefined' && editor_core && editor_core.getValue() !== text) {
        editor_core.setValue(text);
    }
}

// Ellipsis in an empty type means the log file has content in the other type; a completely
// empty file leaves both views blank.
function applyLogPlaceholders() {
    var fileHasContent = logTotalLines > 0;
    var ocText = currentOcLogText();
    var coreText = currentCoreLogText();
    var ocPending = typeof editor_oc !== 'undefined' && editor_oc && editor_oc.__pendingLines && editor_oc.__pendingLines.length > 0;
    var corePending = typeof editor_core !== 'undefined' && editor_core && editor_core.__pendingLines && editor_core.__pendingLines.length > 0;
    var ocEmpty = !ocPending && !logTextHasRealLines(ocText);
    var coreEmpty = !corePending && !logTextHasRealLines(coreText);
    if (fileHasContent && ocEmpty) {
        if (!logTextIsPlaceholder(ocText)) setOcLogText('...');
    } else if (!fileHasContent && logTextIsPlaceholder(ocText)) {
        setOcLogText('');
    }
    if (fileHasContent && coreEmpty) {
        if (!logTextIsPlaceholder(coreText)) setCoreLogText('...');
    } else if (!fileHasContent && logTextIsPlaceholder(coreText)) {
        setCoreLogText('');
    }
}

function smoothlyDisplayLogs(newLines, target, isEditor, currentContent, isActiveTab) {
    if (logCascade && !logCascade.cancelled && logCascade.target === target) {
        for (var qi = 0; qi < newLines.length; qi++) logCascade.lines.push(newLines[qi]);
        return;
    }

    if (isEditor && isActiveTab && target && target.scrollDOM) {
        if (!target.__scrollHooked) {
            target.__scrollHooked = true;
            target.scrollDOM.addEventListener('scroll', function() {
                target.__lastScrollAt = performance.now();
            }, { passive: true });
        }
        // Prepending while the reader scrolls fights the scroll anchor and costs a layout
        // per batch, so the lines wait for the scroll to settle and then replay as usual.
        if (performance.now() - (target.__lastScrollAt || 0) < 250) {
            target.__pendingLines = (target.__pendingLines || []).concat(newLines);
            clearTimeout(target.__flushTimer);
            target.__flushTimer = setTimeout(function() {
                var pending = target.__pendingLines || [];
                target.__pendingLines = [];
                target.__lastScrollAt = 0;
                if (pending.length) smoothlyDisplayLogs(pending, target, true, '', true);
            }, 400);
            return;
        }
    }

    var scrollPosition = null;
    var isAtTop = false;
    var cursorPos = null;
    var selectionRange = null;

    if (isEditor && target) {
        scrollPosition = target.getScrollInfo();
        isAtTop = (scrollPosition.top < 20);

        if (target.hasFocus()) {
            cursorPos = target.getCursor();

            if (cursorPos.line === 0) {
                cursorPos = null;
                selectionRange = null;
            } else if (target.somethingSelected()) {
                selectionRange = {
                    from: target.getCursor(true),
                    to: target.getCursor(false)
                };
            } else {
                selectionRange = null;
            }
        } else {
            cursorPos = null;
            selectionRange = null;
        }
    } else if (!isEditor && target) {
        scrollPosition = target.scrollTop;
        isAtTop = (target.scrollTop < 20);
    }

    // Small refreshes and background updates go in at once.
    if ((target === editor_oc && animatingOC) || (target === editor_core && animatingCore) || (target === editor_debug && animatingDebug) || !isActiveTab) {
        var lines = newLines.slice().reverse();

        if (isEditor) {
            var addedLines = lines.length;
            prependEditorLog(target, addedLines > 0 ? lines.join('\n') + '\n' : '');

            if (!isAtTop && scrollPosition) {
                if (cursorPos) {
                    cursorPos.line += addedLines;
                    target.setCursor(cursorPos);
                    target.scrollIntoView({line: cursorPos.line, ch: cursorPos.ch}, 300);
                } else {
                    target.scrollTo(scrollPosition.left, scrollPosition.top);
                }

                if (selectionRange) {
                    selectionRange.from.line += addedLines;
                    selectionRange.to.line += addedLines;
                    target.setSelection(selectionRange.from, selectionRange.to);
                    target.scrollIntoView({
                        from: selectionRange.from,
                        to: selectionRange.to
                    }, 300);
                }
            } else if (isAtTop) {
                target.scrollTo(0, 0);
                if (!cursorPos) {
                    var firstLineLen = target.state.doc.line(1).length;
                    target.setCursor({line: 0, ch: firstLineLen});
                }
            }
        } else {
            var content = lines.join('\n') + (lines.length > 0 ? '\n' : '') + (currentContent || '');
            content = ocLimitLogText(content);
            var oldScrollTop = scrollPosition;
            target.value = content;
            if (!isAtTop && oldScrollTop) {
                target.scrollTop = oldScrollTop;
            }
        }
        return;
    }

    if (target === editor_oc || target === lv) {
        animatingOC = true;
    } else if (target === editor_debug) {
        animatingDebug = true;
    } else {
        animatingCore = true;
    }

    var totalLines = newLines.length;
    // One frame of work per chunk: rAF pacing plus light prepends replace the
    // old few heavy rewrites whose tail landed in one janky frame.
    var batchSize;
    if (totalLines <= 10) {
        batchSize = 5;
    } else if (totalLines <= 50) {
        batchSize = 25;
    } else if (totalLines <= 200) {
        batchSize = 60;
    } else if (totalLines <= 500) {
        batchSize = 120;
    } else if (totalLines <= 1000) {
        batchSize = 200;
    } else if (totalLines <= 2000) {
        batchSize = 250;
    } else {
        batchSize = 300;
    }

    var displayedContent = currentContent || "";
    var logLines = newLines.slice();
    var currentBatchCount = 0;
    var accumulatedContent = "";
    var activeCascade = { target: target, lines: logLines, cancelled: false };
    logCascade = activeCascade;

    function stopAnimating() {
        if (target === editor_oc || target === lv) {
            animatingOC = false;
        } else if (target === editor_debug) {
            animatingDebug = false;
        } else {
            animatingCore = false;
        }
    }

    function finishCascade() {
        if (activeCascade.cancelled || logCascade !== activeCascade) return;
        stopAnimating();
        logCascade = null;

        if (isEditor && !isAtTop && cursorPos) {
            cursorPos.line += logLines.length;
            target.setCursor(cursorPos);

            if (selectionRange) {
                selectionRange.from.line += logLines.length;
                selectionRange.to.line += logLines.length;
                target.setSelection(selectionRange.from, selectionRange.to);

                target.scrollIntoView({
                    from: selectionRange.from,
                    to: selectionRange.to
                }, 300);
            } else {
                target.scrollIntoView({line: cursorPos.line, ch: cursorPos.ch}, 300);
            }
        }
        // scrollIntoView from here would yank a reader who scrolled up back to the top
        if (isEditor && isAtTop && !cursorPos) {
            setCursorToFirstLineEnd(target);
        }

        if (isEditor && trimEditorLog(target) && isAtTop && !cursorPos) {
            setCursorToFirstLineEnd(target);
        }
    }

    function displayNextBatch() {
        if (activeCascade.cancelled || logCascade !== activeCascade) return;
        if (currentBatchCount >= logLines.length) {
            finishCascade();
            return;
        }

        var nextBatchSize = Math.min(batchSize, logLines.length - currentBatchCount);
        var batchLines = logLines.slice(currentBatchCount, currentBatchCount + nextBatchSize).reverse();
        currentBatchCount += nextBatchSize;
        var batchText = batchLines.join('\n');

        if (isEditor) {
            // Prepend only this chunk: rebuilding the whole document string per
            // step was the expensive part of the old cascade.
            var scrollInfo = isAtTop ? null : target.getScrollInfo();
            prependEditorLog(target, batchText + '\n');
            if (!isAtTop && scrollInfo) {
                target.scrollTo(scrollInfo.left, scrollInfo.top);
            } else {
                target.scrollTo(0, 0);
            }
        } else {
            accumulatedContent = accumulatedContent ? batchText + '\n' + accumulatedContent : batchText;
            var content = accumulatedContent + (displayedContent ? '\n' + displayedContent : '');
            content = ocLimitLogText(content);
            var currentScrollTop = isAtTop ? null : target.scrollTop;
            target.value = content;
            if (!isAtTop && currentScrollTop !== null) {
                target.scrollTop = currentScrollTop;
            }
        }

        if (currentBatchCount < logLines.length) {
            if (window.requestAnimationFrame) {
                requestAnimationFrame(displayNextBatch);
            } else {
                setTimeout(displayNextBatch, 16);
            }
            return;
        }

        finishCascade();
    }

    displayNextBatch();
}

// The router sends the new bytes verbatim, so the tab split, the mihomo header noise,
// the phrase translation and the newline count are done here: normal polls only read
// the delta on the router, with no full-file scan.
var ocLogExcludes = [/UDP-Receive-Buffer-Size/, /^Sec-Fetch-Mode/, /^User-Agent/,
    /^Access-Control/, /^Accept/, /^Origin/, /^Referer/, /^Connection/, /^Pragma/, /^Cache-/];

// skipCoreFromFile: the websocket already delivered the timestamped core lines
function ocSplitLogBatch(text, skipCoreFromFile) {
    var out = { oc: [], core: [], lineCount: 0 };
    var lines = String(text || '').split('\n');
    out.lineCount = lines.length - 1;
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        if (!line) continue;
        var skip = false;
        for (var j = 0; j < ocLogExcludes.length; j++) {
            if (ocLogExcludes[j].test(line)) { skip = true; break; }
        }
        if (skip) continue;
        if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/.test(line)) {
            out.oc.push(ocTranslateLogLine(line));
        } else if (skipCoreFromFile && (line.indexOf('level=') >= 0 || line.indexOf('time=') === 0)) {
            continue;
        } else {
            out.core.push(line);
        }
    }
    return out;
}

function ocGetLogPoller() {
    if (!logPoller) {
        logPoller = ApiCredentialManager.createPoller(function(next) {
            poll_log(next);
        }, { interval: function() { return pollInterval; } });
    }
    return logPoller;
}

function poll_log(next){
    var activeTabId = 0;
    var titles = document.getElementsByName('tab-header');
    var core_logs = [];
    var currentContent = "";
    var bufferToProcess = [];

    if (!ApiCredentialManager.isValid()) {
        if (next) next(pollInterval);
        return;
    }

    for(var i=0; i<titles.length; i++){
        if(titles[i].className === 'oc-tab') {
            activeTabId = i;
            break;
        }
    }

    if (coreWebSocket && coreWebSocket.readyState == WebSocket.OPEN) {
        core_refresh = !wsHasData;
        if (coreLogBuffer.length > 0) {
            bufferToProcess = coreLogBuffer;
            coreLogBuffer = [];
            core_logs = line_tolocal(bufferToProcess);
            if (editor_core && activeTabId === 1) {
                smoothlyDisplayLogs(core_logs, editor_core, true, '', true);
            } else {
                accumulateCoreLog(core_logs);
            }
        }
    } else {
        core_refresh = true;
    }

    if (isPolling) {
        if (next) next(pollInterval);
        return;
    }

    if (activeTabId === 2) {
        if (next) next(pollInterval);
        return;
    }

    // the first request carries the whole existing file, so it waits for the phrase
    // catalog instead of painting that batch in the source language
    if (log_pos === 0 && window.ocI18nState !== 2) {
        ocI18nReady(function() { poll_log(next); });
        return;
    }

    isPolling = true;

    ApiCredentialManager.get('<%=url("admin", "services", "openclash", "refresh_log")%>',
        {
            pos: log_pos,
            size: logFileSize,
            initial: logInitialized ? 0 : 1,
            limit: logMaxLines
        },
        function(x, status) {
            isPolling = false;
            var fresh = false;
            if (x && x.status == 200 && status) {
                var lineCount = (typeof status.total_lines === 'number') ? status.total_lines : null;
                var fileSize = (typeof status.size === 'number') ? status.size : null;
                var shouldReset = status.reset === true
                    || (lineCount !== null && lineCount < logTotalLines)
                    || (typeof status.pos === 'number' && log_pos > 0 && status.pos < log_pos)
                    || (fileSize !== null && logFileSize > 0 && fileSize < logFileSize);
                if (shouldReset) {
                    resetLogDisplay();
                }
                if (typeof status.pos === 'number') {
                    log_pos = status.pos;
                }
                if (lineCount !== null) {
                    logTotalLines = lineCount;
                }
                if (fileSize !== null) {
                    logFileSize = fileSize;
                }
                var rawLineDelta = 0;
                var skipOcInLog = false;
                if (typeof status.plugin_log === 'string') {
                    skipOcInLog = true;
                    var pluginBatch = ocSplitLogBatch(status.plugin_log, false);
                    if (pluginBatch.oc.length > 0) {
                        fresh = true;
                        if (editor_oc) {
                            smoothlyDisplayLogs(pluginBatch.oc, editor_oc, true, '', activeTabId === 0);
                        } else if (lv) {
                            currentContent = lv.value;
                            smoothlyDisplayLogs(pluginBatch.oc, lv, false, currentContent, activeTabId === 0);
                        }
                    }
                }
                if (status.log) {
                    var batch = ocSplitLogBatch(status.log, !core_refresh);
                    rawLineDelta = batch.lineCount;
                    if (skipOcInLog) batch.oc = [];
                    fresh = fresh || batch.oc.length > 0 || batch.core.length > 0;

                    if (batch.oc.length > 0) {
                        if (editor_oc) {
                            smoothlyDisplayLogs(batch.oc, editor_oc, true, '', activeTabId === 0);
                        } else if (lv) {
                            currentContent = lv.value;
                            smoothlyDisplayLogs(batch.oc, lv, false, currentContent, activeTabId === 0);
                        }
                    }

                    if (batch.core.length > 0) {
                        core_logs = line_tolocal(batch.core);
                        if (editor_core && activeTabId === 1) {
                            smoothlyDisplayLogs(core_logs, editor_core, true, '', true);
                        } else {
                            accumulateCoreLog(core_logs);
                        }
                    }
                }
                if (lineCount === null && rawLineDelta > 0) {
                    logTotalLines += rawLineDelta;
                }
                logInitialized = true;
                applyLogPlaceholders();
            }
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                ApiCredentialManager.fail();
                if (next) next(pollInterval);
                return;
            }
            adjustPollInterval(fresh);
            if (next) next(pollInterval);
        }
    );
};

function syncTabHeight() {
    var tc = document.getElementById('tab-content');
    if (!tc || activeTabPane < 0 || !tabPanes[activeTabPane]) return;
    tc.style.height = tabPanes[activeTabPane].offsetHeight + 'px';
}

// Panes stay alive and laid out; switching only moves the inactive ones
// off-screen with a composited transform (no style/layout invalidation).
function activateTabPane(id) {
    activeTabPane = +id;
    for (var i = 0; i < tabPanes.length; i++) {
        tabPanes[i].style.transform = (i === activeTabPane) ? 'none' : 'translateX(-200%)';
        tabPanes[i].style.zIndex = (i === activeTabPane) ? '1' : '';
    }
    syncTabHeight();
}

window.onload = function(){
    var titles = document.getElementsByName('tab-header');
    var divs = document.getElementsByClassName('dom');
    if(titles.length != divs.length) return;

    var tc = document.getElementById('tab-content');
    if (tc) tc.style.position = 'relative';

    activateTabPane(0);
    if (window.ResizeObserver) {
        var paneResizer = new ResizeObserver(function() { syncTabHeight(); });
        for (var p = 0; p < tabPanes.length; p++) paneResizer.observe(tabPanes[p]);
    }

    for(var i=0; i<titles.length; i++){
        var li = titles[i];
        li.id = i;
        function handleTabSwitch(tab) {
            return function(e) {
                if (tab.className === 'oc-tab') return;
                var prevTabId = -1;
                for(var j=0; j<titles.length; j++){
                    if (titles[j].className === 'oc-tab') prevTabId = j;
                    titles[j].className = 'oc-tab-disabled';
                    titles[j].setAttribute('aria-selected', 'false');
                }
                tab.className = 'oc-tab';
                tab.setAttribute('aria-selected', 'true');
                activateTabPane(tab.id);

                if (prevTabId == 1 && editor_core) {
                    coreLogAccumulator = editor_core.getValue();
                    coreLogLines = coreLogAccumulator === '' ? [] : coreLogAccumulator.split('\n');
                    cl.value = coreLogAccumulator;
                }

                if (tab.id == 0 && typeof editor_oc !== 'undefined' && editor_oc) {
                    setCursorToFirstLineEnd(editor_oc);
                }

                if (tab.id == 1 && !coreEditorInitialized) {
                    coreEditorInitialized = true;
                    if (typeof log_editor === 'function' && cl) {
                        cl.value = coreLogAccumulator.replace(/\n+$/, '');
                        log_editor(cl, 'core', true, '100%', '540px');
                    }
                } else if (tab.id == 1 && editor_core) {
                    editor_core.setValue(coreLogAccumulator.replace(/\n+$/, ''));
                    editor_core.refresh();
                    setCursorToFirstLineEnd(editor_core);
                }

                if (tab.id == 2) {
                    if (typeof editor_debug !== 'undefined' && editor_debug) {
                        setCursorToFirstLineEnd(editor_debug);
                    } else if (!debugRenderedSrc) {
                        load_debug_log();
                    }
                }

                // Switching tabs restarts the cycle at the idle rate; adjustPollInterval raises it
                // as soon as the new tab has output to show.
                pollFastLeft = 0;
                pollInterval = pollIdleInterval;
                ocGetLogPoller().restart(true);
            };
        }

        li.onclick = handleTabSwitch(li);
        li.ontouchstart = handleTabSwitch(li);
    }
    get_log_level();
    ocGetLogPoller().start(true);
    // Preload the debug log in the background (upstream behavior) so opening
    // the debug tab never starts the fetch and render at click time.
    ocRequireCM6(function() {
        setTimeout(function() {
            if (window.requestIdleCallback) {
                requestIdleCallback(function() { load_debug_log(); }, { timeout: 4000 });
            } else {
                load_debug_log();
            }
        }, 2500);
    });
};

function debugParts(text) {
    var parts = [];
    var lines = text.split('\n');
    var buf = [];
    var size = 0;
    var fenced = false;
    var target = 24000;
    for (var i = 0; i < lines.length; i++) {
        if (lines[i].replace(/^\s+/, '').indexOf('```') === 0) fenced = !fenced;
        buf.push(lines[i]);
        size += lines[i].length + 1;
        if (!fenced && size >= target) {
            parts.push(buf.join('\n'));
            buf = [];
            size = 0;
        }
    }
    if (buf.length) parts.push(buf.join('\n'));
    return parts;
}

function decorateDebugBlocks(host) {
    var pres = host.querySelectorAll('pre');
    var copyIcon = ocIconSvg('copy');
    for (var i = 0; i < pres.length; i++) {
        (function(pre) {
            if (pre.parentNode && pre.parentNode.classList.contains('pre-copy-wrap')) return;
            var btn = document.createElement('div');
            btn.className = 'pre-copy-btn';
            btn.title = '<%:Copy%>';
            btn.innerHTML = copyIcon;
            btn.onclick = function(e) {
                e.stopPropagation();
                var text = pre.textContent || '';
                ocCopyToClipboard(text, btn);
            };
            var wrap = document.createElement('div');
            wrap.className = 'pre-copy-wrap';
            pre.parentNode.insertBefore(wrap, pre);
            wrap.appendChild(pre);
            wrap.appendChild(btn);
        })(pres[i]);
    }
}

// Render the debug log in fence-balanced chunks, one per frame: a single
// pass over a large log blocks the page for seconds.
function renderDebugChunks(host, text) {
    var token = ++debugRenderToken;
    if (typeof CM6 === 'undefined' || !CM6.renderMarkdown) {
        host.innerHTML = text.replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/\n/g,'<br>');
        return;
    }
    debugRenderedSrc = text.replace(/\r/g, '');
    var parts = debugParts(text);
    var index = 0;
    host.innerHTML = '';
    function schedule(fn) {
        if (document.visibilityState === 'visible' && window.requestAnimationFrame) requestAnimationFrame(fn);
        else setTimeout(fn, 16);
    }
    function step() {
        if (token !== debugRenderToken) return;
        host.insertAdjacentHTML('beforeend', CM6.renderMarkdown(parts[index]));
        index++;
        if (index >= parts.length) { decorateDebugBlocks(host); return; }
        schedule(step);
    }
    step();
}

function renderDebugView(src) {
    var wrapper = document.getElementById('debug-render-wrapper');
    var rendered = document.getElementById('debug-rendered');
    if (!wrapper || !rendered) return;
    if (!src) {
        if (typeof editor_debug !== 'undefined' && editor_debug) {
            src = editor_debug.getValue();
        } else if (dl) {
            src = dl.value || '';
        }
    }
    if (!src) return;

    function paintDebugView() {
        if (typeof editor_debug !== 'undefined' && editor_debug && editor_debug.dom) {
            editor_debug.dom.style.setProperty('display', 'none', 'important');
        }
        var cms = dl.parentNode.querySelectorAll('.cm-editor');
        for (var i = 0; i < cms.length; i++) {
            cms[i].style.setProperty('display', 'none', 'important');
        }

        wrapper.style.display = 'block';
        dl.style.display = 'none';
        if (dl.parentNode && dl.parentNode.className.indexOf('oc') < 0) {
            dl.parentNode.classList.add('oc');
        }

        renderDebugChunks(rendered, src);
    }

    if (typeof CM6 !== 'undefined' && CM6.ensureMarkdown) {
        CM6.ensureMarkdown(paintDebugView);
    } else {
        paintDebugView();
    }
}

function copyDebugSource() {
    var src = '';
    if (typeof editor_debug !== 'undefined' && editor_debug) {
        src = editor_debug.getValue();
    } else if (dl) {
        src = dl.value || '';
    }
    if (!src) return;
    ocCopyToClipboard(src, document.getElementById('debug-copy-source'));
}
