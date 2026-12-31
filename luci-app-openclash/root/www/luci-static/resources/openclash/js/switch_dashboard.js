// Dashboard version/switch buttons shared by all dashboard option rows on the settings page.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the
// "openclash/translate_js" controller action.

(function() {
    function makeBtn(label, fn, args) {
        var argStr = args.map(function(a) { return "'" + a + "'"; }).join(', ');
        return '<input type="button" class="btn cbi-button cbi-button-apply" value="' + label + '" onclick="return ' + fn + '(this, ' + argStr + ')"/>';
    }

    window.ocDashboardStatus = function(n, msg, ok) {
        var el = document.getElementById('switch_dashboard_status_' + n);
        if (!el) return;
        el.textContent = msg || '';
        el.className = 'oc-flush-status' + (msg && !ok ? ' err' : '');
    };

    window.switch_dashboard = function(btn, n, type) {
        if (!ApiCredentialManager.isValid()) return false;
        ocDashboardStatus(n, '', true);
        var origLabel = btn.value;
        btn.disabled = true;
        btn.value = '<%:Downloading File...%>';
        ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "switch_dashboard")%>', { name: n, type: type }, function(x, status) {
            btn.disabled = false;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                btn.value = origLabel;
                return;
            }
            if (!x || x.status != 200) {
                btn.value = origLabel;
                ocDashboardStatus(n, '<%:Switch Failed%>', false);
                return;
            }
            if (status.download_state == "0") {
                var isUpdate = (n == "Metacubexd" || n == "Zashboard");
                var nextLabel;
                var nextType;
                if (isUpdate) {
                    nextLabel = (n == "Metacubexd" ? '<%:Update Metacubexd Version%>' : '<%:Update Zashboard Version%>');
                    nextType = 'Official';
                } else {
                    nextLabel = (type == "Meta" ? '<%:Switch To Official Version%>' : '<%:Switch To Meta Version%>');
                    nextType = type == "Meta" ? 'Official' : 'Meta';
                }
                document.getElementById('switch_dashboard_' + n).innerHTML = makeBtn(nextLabel, 'switch_dashboard', [n, nextType]);
                document.getElementById('default_dashboard_' + n).firstElementChild.disabled = false;
                document.getElementById('delete_dashboard_' + n).firstElementChild.disabled = false;
                ocDashboardStatus(n, isUpdate ? '<%:Update Successful%>' : '<%:Switch Successful%>', true);
            } else {
                btn.value = origLabel;
                ocDashboardStatus(n, status.download_state == "2" ? '<%:Unzip Error%>'
                    : (n == "Metacubexd" || n == "Zashboard") ? '<%:Update Failed%>' : '<%:Switch Failed%>', false);
            }
        });
        return false;
    };

    window.delete_dashboard = function(btn, n) {
        if (!ApiCredentialManager.isValid()) return false;
        ocConfirm({
            title: n,
            body: '<%:Are you sure you want to delete this panel?%>',
            buttons: [
                { label: '<%:Cancel%>', value: null },
                { label: '<%:OK%>', value: 'ok', kind: 'danger' }
            ]
        }).then(function(choice) {
            if (choice !== 'ok') return;
            ocDashboardStatus(n, '', true);
            btn.disabled = true;
            ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "delete_dashboard")%>', { name: n }, function(x, status) {
                if (ApiCredentialManager.isAuthFailure(x, status)) {
                    btn.disabled = false;
                    return;
                }
                if (!x || x.status != 200) {
                    btn.disabled = false;
                    return;
                }
                if (status.delete_state == "1") {
                    var defBtn = document.getElementById('default_dashboard_' + n).firstElementChild;
                    if (defBtn.disabled) defBtn.value = '<%:Set to Default%>';
                    defBtn.disabled = true;
                } else {
                    btn.disabled = false;
                }
            });
        });
        return false;
    };

    window.default_dashboard = function(btn, n) {
        if (!ApiCredentialManager.isValid()) return false;
        btn.disabled = true;
        ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "default_dashboard")%>', { name: n }, function(x, status) {
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                btn.disabled = false;
                return;
            }
            if (!x || x.status != 200) {
                btn.disabled = false;
                return;
            }
            btn.value = '<%:Default%>';
            btn.dataset.isDefault = '1';
            document.querySelectorAll('[id^="default_dashboard_"]').forEach(function(el) {
                var b = el.firstElementChild;
                if (b && b !== btn && b.dataset.isDefault === '1') {
                    b.disabled = false;
                    b.value = '<%:Set to Default%>';
                    delete b.dataset.isDefault;
                }
            });
        });
        return false;
    };

    function initDashboard(name) {
        var switchEl = document.getElementById('switch_dashboard_' + name);
        var defaultEl = document.getElementById('default_dashboard_' + name);
        var deleteEl = document.getElementById('delete_dashboard_' + name);
        if (!switchEl || !defaultEl || !deleteEl) return;

        ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "dashboard_type")%>', null, function(x, status) {
            if (!x || x.status != 200) return;

            var switchLabel;
            if (name == "Metacubexd") {
                switchLabel = ['<%:Update Metacubexd Version%>', 'Official'];
            } else if (name == "Zashboard") {
                switchLabel = ['<%:Update Zashboard Version%>', 'Official'];
            } else {
                var isMeta = (name == "Dashboard" ? status.dashboard_type : status.yacd_type) == "Meta";
                switchLabel = isMeta
                    ? ['<%:Switch To Official Version%>', 'Official']
                    : ['<%:Switch To Meta Version%>', 'Meta'];
            }
            switchEl.innerHTML = makeBtn(switchLabel[0], 'switch_dashboard', [name, switchLabel[1]]);

            if (status.default_dashboard == name.toLowerCase()) {
                defaultEl.innerHTML = makeBtn('<%:Default%>', 'default_dashboard', [name]);
                defaultEl.firstElementChild.disabled = true;
                defaultEl.firstElementChild.dataset.isDefault = '1';
            }
            if (!status[name.toLowerCase()]) {
                defaultEl.firstElementChild.disabled = true;
                deleteEl.firstElementChild.disabled = true;
            }
        });
    }

    var roots = document.querySelectorAll('[data-switch-dashboard]');
    for (var i = 0; i < roots.length; i++) {
        initDashboard(roots[i].getAttribute('data-switch-dashboard'));
    }
})();
