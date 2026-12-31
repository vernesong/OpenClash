// Extracted from luasrc/view/openclash/oix_login.htm - edit this file, not the template.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the "openclash/translate_js" controller action.

var OIX_URLS = {
    info: '<%=url("admin", "services", "openclash", "oix_info")%>',
    login: '<%=url("admin", "services", "openclash", "oix_login")%>',
    googleBegin: '<%=url("admin", "services", "openclash", "oix_google_begin")%>',
    logout: '<%=url("admin", "services", "openclash", "oix_logout")%>',
    save: '<%=url("admin", "services", "openclash", "oix_login_info_save")%>',
    checkin: '<%=url("admin", "services", "openclash", "oix_checkin")%>',
    webLink: '<%=url("admin", "services", "openclash", "oix_web_link")%>'
};

var OixCloud = {
    loggedIn: window.ocOixBoot.loggedIn,
    activeTab: 'account',
    accountPoller: null,
    readyPoller: null,
    infoRequest: 0,
    accountSession: 0,
    googlePopup: null,
    googleChannel: null,
    googleTimer: null,
    googleCloseTimer: null,
    origCheckinInterval: window.ocOixBoot.checkinInterval,
    origCheckinMultiple: window.ocOixBoot.checkinMultiple,

    init: function() {
        if (this.loggedIn) { this.loadAccountInfo(); this.startPolling(); }
        var self = this;
        document.addEventListener('visibilitychange', function() {
            if (!document.hidden && self.loggedIn) {
                self.loadAccountInfo();
                self.startPolling();
            }
        });
    },

    showLuciExpired: function(message) {
        ApiCredentialManager.fail(message);
        OixMsg.show(ApiCredentialManager.message || '<%:Login session expired, please log in again%>', 'error');
    },

    switchTab: function(tab) {
        this.activeTab = tab;
        document.getElementById('oix-tab-account').classList.toggle('active', tab === 'account');
        document.getElementById('oix-tab-token').classList.toggle('active', tab === 'token');
        document.getElementById('oix-panel-account').classList.toggle('oc-hidden', tab !== 'account');
        document.getElementById('oix-panel-token').classList.toggle('oc-hidden', tab !== 'token');
        OixMsg.clearAll();
    },

    doLogin: function() {
        OixMsg.clearAll();
        // A Google sign-in finished later must not sign in a second time
        this.stopGoogleWait();
        var isToken = this.activeTab === 'token', data = {};
        if (isToken) {
            var token = document.getElementById('oix-token').value.trim();
            if (!token) { OixMsg.field('oix-token', '<%:Please enter a valid token%>'); return; }
            data.token = token;
        } else {
            var email = document.getElementById('oix-email').value.trim();
            var passwd = document.getElementById('oix-passwd').value;
            if (!email) { OixMsg.field('oix-email', '<%:Please enter email address%>'); return; }
            if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) { OixMsg.field('oix-email', '<%:Please enter a valid email address%>'); return; }
            if (!passwd) { OixMsg.field('oix-passwd', '<%:Please enter password%>'); return; }
            data.email = email; data.passwd = passwd;
        }
        this.streamLogin(data, document.querySelectorAll('#oix-login-section .oix-btn-primary'));
    },

    updateSubscription: function(button) {
        this.streamLogin({refresh: '1'}, [button]);
    },

    googleLogin: function() {
        OixMsg.clearAll();
        if (!ApiCredentialManager.isValid()) {
            this.showLuciExpired();
            return;
        }
        if (!window.BroadcastChannel) { OixMsg.show('<%:This browser does not support Google sign-in%>', 'error'); return; }
        this.stopGoogleWait();
        // Open the window inside the click so pop-up blockers allow it, then point it at the sign-in page
        // The opener is kept: without it this page could not close the window once it shows oixcloud.com
        var popup = this.googlePopup = window.open('', '_blank', 'width=520,height=680');
        if (!popup) { OixMsg.show('<%:Allow pop-up windows for this page to sign in with Google%>', 'error'); return; }
        var self = this, session = this.accountSession;
        self.googleButtons().forEach(function(b) { ocSetBtnBusy(b, true, '<%:Waiting for Google sign-in...%>'); });
        // A cross-origin navigation can detach the window even while sign-in continues.
        // Release the UI, but leave the state-checked callback available until expiry.
        this.googleCloseTimer = setInterval(function() {
            if (popup !== self.googlePopup) return;
            try { if (!popup.closed) return; } catch (e) {}
            self.stopGoogleWait(!!self.googleChannel);
            OixMsg.hide();
        }, 500);
        this.googleTimer = setTimeout(function() {
            var waiting = self.googlePopup === popup;
            self.stopGoogleWait();
            if (waiting && session === self.accountSession) OixMsg.show('<%:Google sign-in timed out, please try again%>', 'error');
        }, 600000);
        ApiCredentialManager.get(OIX_URLS.googleBegin, {origin: window.location.origin}, function(x, flow) {
            if (popup !== self.googlePopup) return;
            if (session !== self.accountSession) { self.stopGoogleWait(); return; }
            if (ApiCredentialManager.isAuthFailure(x, flow)) {
                self.stopGoogleWait();
                self.showLuciExpired();
                return;
            }
            if (!x || x.status != 200 || !flow || !flow.url || !flow.state) {
                self.stopGoogleWait();
                OixMsg.show('<%:oixCloud Login Failed:%> ' + ((flow && flow.error) || '<%:Unable to start Google sign-in%>'), 'error');
                return;
            }
            // Closed while the router prepared the sign-in; some browsers throw on navigating it
            try {
                if (popup.closed) throw new Error('closed');
                popup.location.replace(flow.url);
            } catch (e) {
                self.stopGoogleWait();
                return;
            }
            // The callback page on this router relays the one-time code back over this channel
            var channel = self.googleChannel = new BroadcastChannel('openclash-oix-google');
            channel.onmessage = function(event) {
                if (channel !== self.googleChannel || session !== self.accountSession) return;
                var data = event.data || {};
                if (data.state !== flow.state || typeof data.code !== 'string') return;
                self.stopGoogleWait();
                self.streamLogin({google_code: data.code, google_state: data.state}, self.googleButtons());
            };
            OixMsg.show('<%:Complete Google sign-in in the pop-up window%>', 'info', 0);
        }, { ocAllowInvalid: true });
    },

    googleButtons: function() {
        return document.querySelectorAll('#oix-login-section .oix-btn-google');
    },

    stopGoogleWait: function(keepCallback) {
        clearInterval(this.googleCloseTimer);
        this.googleCloseTimer = null;
        if (!keepCallback) {
            clearTimeout(this.googleTimer);
            this.googleTimer = null;
            if (this.googleChannel) { this.googleChannel.close(); this.googleChannel = null; }
            if (this.googlePopup) { try { this.googlePopup.close(); } catch (e) {} }
        }
        this.googlePopup = null;
        this.googleButtons().forEach(function(b) { ocSetBtnBusy(b, false); });
    },

    streamLogin: function(data, btns) {
        if (!ApiCredentialManager.isValid()) {
            this.showLuciExpired();
            return;
        }
        if (data.refresh && !OixAuth.isValid()) {
            OixMsg.show(OixAuth.message || '<%:Sign-in token is invalid or expired, please sign in again%>', 'error');
            return;
        }
        var self = this;
        var session = this.accountSession;
        OixMsg.hide();
        btns.forEach(function(b){ ocSetBtnBusy(b, true, data.refresh ? '<%:Downloading config...%>' : '<%:Login...%>'); });

        var updateBtnText = function(text) {
            if (session !== self.accountSession) return;
            btns.forEach(function(b){
                var span = b.querySelector('span:not(.loading-spinner)');
                if (span) { span.textContent = text; }
            });
        };

        var onLoginSuccess = function(suggestNodeFilter, warning) {
            btns.forEach(function(b){ ocSetBtnBusy(b, false); });
            if (session !== self.accountSession) return;
            OixAuth.reset();
            if (!data.refresh || data.connection_plan) {
                session = ++self.accountSession;
                self.clearAccountInfo();
            }
            var info = warning || '<%:oixCloud configuration is active and nodes are reachable%>';
            OixMsg.show(info, warning ? 'info' : 'success', 20000);
            self.loggedIn = true; self.showLoggedIn(); self.loadAccountInfo(); self.startPolling();
            if (suggestNodeFilter) {
                ocConfirm({
                    title: '<%:Node Filter%>',
                    body: '<%:Review the recommended nodes for your plan on the oixCloud website%>',
                    buttons: [
                        {label: '<%:Cancel%>', value: false},
                        {label: '<%:Node Filter%>', value: true, kind: 'primary'}
                    ]
                }).then(function(open) {
                    if (open && self.loggedIn && session === self.accountSession) self.openNodeFilter();
                });
            }
        };

        var onLoginError = function(msg, code) {
            // The backend clears a rejected token before reporting the stream error; ask the
            // account endpoint so the OIX state and visible account data follow that result.
            btns.forEach(function(b){ ocSetBtnBusy(b, false); });
            if (session !== self.accountSession) return;
            if (code === 'session_changed') { window.location.reload(); return; }
            OixMsg.show((data.refresh ? '<%:Subscription update failed:%>' : '<%:oixCloud Login Failed:%>') + ' ' + msg, 'error');
            if (data.refresh && self.loggedIn) setTimeout(function() { self.loadAccountInfo(); }, 0);
        };

        var onAuthError = function(msg, luci) {
            btns.forEach(function(b){ ocSetBtnBusy(b, false); });
            if (session !== self.accountSession) return;
            self.stopPolling();
            if (luci) {
                self.showLuciExpired(msg);
                return;
            }
            OixAuth.fail(msg, true);
            self.loggedIn = false;
            self.showLoggedOut();
            OixMsg.show(OixAuth.message || '<%:oixCloud Login Failed%>', 'error');
        };

        var doStreamLogin = function(loginData) {
            var lastIndex = 0, pending = '', finished = false, stage = '';

            var lastLineAt = Date.now(), recoveryStarted = null, recoveryPoller = null;
            var finish = function() {
                finished = true;
                clearInterval(watchdog);
                if (recoveryPoller) { recoveryPoller.stop(); recoveryPoller = null; }
            };
            // A fresh login commits the token before downloading. A refresh can
            // still return the previous plan until the configuration is committed.
            var signedInOnly = function() {
                return !loginData.refresh && stage === 'downloading_config';
            };
            var signInWarning = '<%:Signed in. Subscription update and node connectivity have not been confirmed%>';
            var canRecover = function() {
                return signedInOnly() || stage === 'restarting' || stage === 'loading' || stage === 'checking_connection';
            };
            var matchesPlan = function(account) {
                var plan = loginData.connection_plan;
                if (!plan) return true;
                if (account.team_token) return false;
                if (plan === 'personal') return account.selected_team_member_id === '';
                return account.selected_team_member_id === plan && Array.isArray(account.teams) &&
                    account.teams.some(function(team) {
                        return team && String(team.team_member_id) === plan && team.status === 'active';
                    });
            };
            var unconfirmed = function() {
                finish();
                onLoginError('<%:Could not confirm the selected plan. Refresh the page and check your plan%>');
            };
            // A silent stream can still deliver a final warning or error. Hold the
            // account result until EOF, a network error or the recovery deadline.
            var streamEnded = false, accountStatus;
            var useAccount = function() {
                if (accountStatus.code) {
                    finish();
                    onLoginError(accountStatus.error || '<%:Server response error, please try again later%>', accountStatus.code);
                } else if (!matchesPlan(accountStatus.result)) {
                    unconfirmed();
                } else {
                    // Account data can come from disk. Only the final stream line checks connectivity.
                    finish();
                    onLoginSuccess(false, signedInOnly() ? signInWarning : '<%:Configuration saved. Node connectivity has not been confirmed%>');
                }
            };
            var poll = function() {
                if (!recoveryPoller) {
                    recoveryPoller = ApiCredentialManager.createPoller(function(next) {
                        ApiCredentialManager.get(OIX_URLS.info, null, function(x, status) {
                            if (finished || session !== self.accountSession) { next(2000); return; }
                            if (ApiCredentialManager.isAuthFailure(x, status)) {
                                finish();
                                onAuthError(ApiCredentialManager.message || '<%:Server response error, please try again later%>', true);
                                return;
                            }
                            if (OixAuth.isAuthFailure(x, status)) {
                                finish();
                                onAuthError(OixAuth.messageFrom(x, status));
                                return;
                            }
                            if (status && (status.code || (x && x.status == 200 && status.result && typeof status.result === 'object'))) {
                                accountStatus = status;
                                if (streamEnded) useAccount();
                            } else {
                                next(2000);
                            }
                        }, { ocAllowInvalid: true });
                    }, { interval: 2000 });
                }
                recoveryPoller.restart(true);
            };
            var recover = function(message) {
                if (finished) return;
                if (message) streamEnded = true;
                if (accountStatus) { useAccount(); return; }
                if (recoveryStarted !== null) return;
                if (!canRecover()) {
                    finish();
                    onLoginError(message);
                    return;
                }
                recoveryStarted = Date.now();
                poll();
            };

            // Keep accepting final stream events while polling. The deadline also
            // releases the button when the account request itself never returns.
            var watchdog = setInterval(function() {
                if (session !== self.accountSession) {
                    finish();
                    btns.forEach(function(b) { ocSetBtnBusy(b, false); });
                    return;
                }
                if (recoveryStarted === null) {
                    if (canRecover() && Date.now() - lastLineAt >= 10000) recover();
                    return;
                }
                var elapsed = Date.now() - recoveryStarted;
                if (elapsed >= 180000 && (streamEnded || Date.now() - lastLineAt >= 180000)) {
                    if (accountStatus) { useAccount(); return; }
                    if (loginData.connection_plan) { unconfirmed(); return; }
                    finish();
                    onLoginSuccess(false, signedInOnly() ? signInWarning : '<%:Signed in; the oixCloud core is still starting, please wait%>');
                    self.pollAccountUntilReady();
                    return;
                }
                if (!signedInOnly()) updateBtnText('<%:Starting the oixCloud core (%d s)%>'.replace('%d', Math.round(elapsed / 1000)));
            }, 1000);

            var parseLines = function(text, complete) {
                pending += text;
                var lines = pending.split('\n');
                pending = complete ? '' : lines.pop();
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim();
                    if (!line || finished) continue;
                    try {
                        var obj = JSON.parse(line);
                        if (obj.stage === 'done' && obj.result === 200) {
                            finish();
                            onLoginSuccess(obj.suggest_node_filter === true, obj.warning);
                            if (obj.waiting && session === self.accountSession) self.pollAccountUntilReady();
                        } else if (obj.stage === 'error') {
                            finish();
                            onLoginError(obj.result || '<%:oixCloud Login Failed%>', obj.code);
                        } else {
                            stage = obj.stage || stage;
                            if (obj.text) updateBtnText(obj.text);
                        }
                    } catch(e) {}
                }
            };

            ApiCredentialManager.stream('POST', OIX_URLS.login, loginData, {
                onProgress: function(xhr) {
                    if (xhr.status !== 200) return;
                    lastLineAt = Date.now();
                    var newText = xhr.responseText.substring(lastIndex);
                    lastIndex = xhr.responseText.length;
                    parseLines(newText);
                },
                onLoad: function(xhr) {
                    if (finished) return;
                    if (ApiCredentialManager.isAuthFailure(xhr)) {
                        finish();
                        onAuthError(ApiCredentialManager.message || '<%:Login session expired, please log in again%>', true);
                        return;
                    }
                    if (OixAuth.isAuthFailure(xhr)) {
                        finish();
                        onAuthError(OixAuth.messageFrom(xhr));
                        return;
                    }
                    if (xhr.status !== 200) {
                        recover('<%:Network request failed, please check your connection and try again%>');
                        return;
                    }
                    parseLines('', true);
                    recover('<%:Server response error, please try again later%>');
                },
                onError: function(xhr) {
                    recover('<%:Network request failed, please check your connection and try again%>');
                }
            }, { ocAllowInvalid: true, ocPriority: 0, ocLane: 'stream' });
        };

        doStreamLogin(data);
    },

    doLogout: function() {
        var self = this;
        var session = this.accountSession;
        var btn = document.querySelector('#oix-logged-section .oix-btn-danger');
        if (btn) { btn.origHTML = btn.innerHTML; btn.disabled = true; var svg = btn.querySelector('svg'); btn.innerHTML = (svg ? svg.outerHTML : '') + ' <span><%:Logout...%></span>'; }
        this.stopGoogleWait();
        ApiCredentialManager.get(OIX_URLS.logout, null, function(x, status) {
            if (btn) { btn.disabled = false; btn.innerHTML = btn.origHTML; }
            if (session !== self.accountSession) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                self.showLuciExpired();
                return;
            }
            if (status && status.code === 'session_changed') { window.location.reload(); return; }
            if (x && x.status == 200 && status && status.result == 200) {
                self.loggedIn = false; self.stopPolling(); self.showLoggedOut(); OixAuth.reset();
                if (status.warning) { OixMsg.show(status.warning, 'error'); }
                else { OixMsg.show('<%:oixCloud Logout Successful%>', 'success', 2000); }
            } else {
                var msg = (status && status.result) ? status.result : '<%:oixCloud Logout Failed%>';
                OixMsg.show('<%:oixCloud Logout Failed:%> ' + msg, 'error');
            }
        }, { ocAllowInvalid: true });
    },

    showLoggedIn: function() {
        document.getElementById('oix-login-section').classList.add('oc-hidden');
        document.getElementById('oix-logged-section').classList.remove('oc-hidden');
    },

    showLoggedOut: function() {
        ++this.accountSession;
        ++this.infoRequest;
        document.getElementById('oix-login-section').classList.remove('oc-hidden');
        document.getElementById('oix-logged-section').classList.add('oc-hidden');
        this.clearAccountInfo();
        this.clearForm();
        this.switchTab('account');
        this.rebuildCredentials();
    },

    rebuildCredentials: function() {
        var self = this;
        setTimeout(function() {
            if (self.loggedIn) return;
            ['oix-email', 'oix-passwd'].forEach(function(id) {
                var oldEl = document.getElementById(id);
                if (oldEl) {
                    var newEl = oldEl.cloneNode(false);
                    newEl.removeAttribute('value');
                    newEl.value = '';
                    oldEl.parentNode.replaceChild(newEl, oldEl);
                }
            });
        }, 150);
    },

    clearForm: function() {
        document.getElementById('oix-email').value = '';
        document.getElementById('oix-passwd').value = '';
        document.getElementById('oix-token').value = '';
        document.getElementById('oix-checkin-enable').checked = false;
        document.getElementById('oix-show-info-page').checked = false;
        this.origCheckinInterval = document.getElementById('oix-checkin-interval').value = '1';
        this.origCheckinMultiple = document.getElementById('oix-checkin-multiple').value = '1';
    },

    usageNow: function() { return Date.now() + (this.usageOffset || 0); },
    accountDay: function() { return Math.floor((this.usageNow() + 28800000) / 86400000); },

    expireUsage: function() {
        clearTimeout(this.usageTimer);
        var now = this.usageNow(), start = this.usageUpdated * 1000;
        var end = Math.min(start + 900000, (this.usageDay + 1) * 86400000 - 28800000);
        if (this.usageDay === this.accountDay() && start > 0 && start <= now && now < end) {
            this.usageTimer = setTimeout(this.expireUsage.bind(this), end - now);
            return;
        }
        ['oix-today-used', 'oix-used', 'oix-unused'].forEach(function(id) {
            document.getElementById(id).textContent = '--';
        });
        if (!this.showUpgrade) document.getElementById('oix-member-usage').textContent = '';
    },

    handleOixAuthFailure: function(x, status) {
        this.stopPolling();
        OixAuth.fail(OixAuth.messageFrom(x, status), true);
        this.loggedIn = false;
        this.showLoggedOut();
        OixMsg.show(OixAuth.message || '<%:oixCloud Login Failed%>', 'error');
    },

    loadAccountInfo: function() {
        if (!ApiCredentialManager.isValid() || !OixAuth.isValid()) return;
        var self = this;
        this.expireUsage();
        var request = ++this.infoRequest;
        ApiCredentialManager.get(OIX_URLS.info, null, function(x, status) {
            if (!self.loggedIn || request !== self.infoRequest) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                self.stopPolling();
                self.showLuciExpired();
                return;
            }
            if (OixAuth.isAuthFailure(x, status)) {
                self.handleOixAuthFailure(x, status);
                return;
            }
            if (x && x.status == 200 && status && status.result && typeof status.result === 'object') {
                document.getElementById('oix-cards').classList.remove('oc-hidden');
                self.renderAccountInfo(status.result);
                self.startPolling();
                self.renderAnnouncement(status.result);
            } else {
                self.clearAccountInfo();
            }
        });
    },

    clearAccountInfo: function() {
        this.appliedPlan = null;
        this.announcementKey = null;
        this.showNodeFilter(null);
        document.getElementById('oix-header-plan').textContent = '--';
        document.getElementById('oix-connection-plan').options.length = 0;
        document.getElementById('oix-member-usage').textContent = '';
        ['oix-plans', 'oix-cards', 'oix-announce'].forEach(function(id) {
            var el = document.getElementById(id);
            if (el) el.classList.add('oc-hidden');
        });
    },

    renderAnnouncement: function(result) {
        var announcement = result.announcement;
        var key = announcement && JSON.stringify([announcement.content_format, announcement.content, announcement.date]);
        if (key && key === this.announcementKey) return;
        var content = window.OCMarkdown && OCMarkdown.announcementContent &&
            OCMarkdown.announcementContent(announcement);
        if (content) {
            var el = document.getElementById('oix-announce');
            var body = document.getElementById('oix-announce-body');
            var arrow = document.getElementById('oix-announce-arrow');
            if (el && body) {
                this.announcementKey = key;
                el.classList.remove('oc-hidden');
                body.textContent = '';
                if (announcement.date) {
                    var date = document.createElement('strong');
                    date.textContent = announcement.date;
                    body.appendChild(date);
                }
                body.appendChild(content);
                body.classList.remove('oix-collapsed');
                if (arrow) {
                    arrow.classList.add('oc-hidden');
                    arrow.style.transform = '';
                }
                var ref = document.getElementById('oix-cards');
                var measureContent = function() {
                    if (!ref || ref.offsetWidth === 0) return;
                    var cs = getComputedStyle(body);
                    var fontSize = parseFloat(cs.fontSize) || 12;
                    var maxH = fontSize * 5.6;
                    var expandable = body.scrollHeight > maxH + 4;
                    if (expandable && arrow && arrow.classList.contains('oc-hidden')) {
                        body.classList.add('oix-collapsed');
                    } else if (!expandable) {
                        body.classList.remove('oix-collapsed');
                        if (arrow) arrow.style.transform = '';
                    }
                    if (arrow) arrow.classList.toggle('oc-hidden', !expandable);
                };
                body.querySelectorAll('img').forEach(function(image) {
                    var onImageSettled = function() {
                        if (body.contains(image)) measureContent();
                    };
                    image.addEventListener('load', onImageSettled, { once: true });
                    image.addEventListener('error', onImageSettled, { once: true });
                });
                if (ref && ref.offsetWidth > 0) {
                    measureContent();
                } else if (ref && window.ResizeObserver) {
                    // Tab panels are revealed by a data attribute only, so wait for the first real width
                    var observer = new ResizeObserver(function() {
                        if (ref.offsetWidth > 0) {
                            observer.disconnect();
                            measureContent();
                        }
                    });
                    observer.observe(ref);
                }
            }
        } else {
            this.announcementKey = null;
            var el2 = document.getElementById('oix-announce');
            if (el2) el2.classList.add('oc-hidden');
        }
    },

    switchPlan: function(button) {
        if (!ApiCredentialManager.isValid()) { this.showLuciExpired(); return; }
        if (!OixAuth.isValid()) return;
        var self = this, session = self.accountSession;
        var select = document.getElementById('oix-connection-plan');
        var plan = select.value;
        if (!plan || select.disabled || select.options[select.selectedIndex].disabled) return;
        ocConfirm({
            title: '<%:Switch plan%>',
            body: '<%:Activate the selected oixCloud configuration and restart OpenClash?%>',
            buttons: [
                {label: '<%:Cancel%>', value: false},
                {label: '<%:Switch plan%>', value: true, kind: 'primary'}
            ]
        }).then(function(ok) {
            if (ok && self.loggedIn && session === self.accountSession && plan === select.value &&
                !select.disabled && !select.options[select.selectedIndex].disabled && self.appliedPlan) {
                self.streamLogin({refresh: '1', connection_plan: plan}, [button]);
            }
        });
    },

    renderAccountInfo: function(d) {
        function display(value) { return value == null || value === '' ? '--' : String(value); }
        this.usageOffset = typeof d.usage_now === 'number' ? d.usage_now * 1000 - Date.now() : 0;
        var selected = String(d.selected_team_member_id || '');
        var teams = Array.isArray(d.teams) ? d.teams : [];
        var select = document.getElementById('oix-connection-plan');
        document.getElementById('oix-plans').classList.toggle('oc-hidden', !selected && !teams.length && !d.team_token);
        ['oix-connection-label', 'oix-connection-plan', 'oix-switch-plan'].forEach(function(id) {
            document.getElementById(id).classList.toggle('oc-hidden', !!d.team_token);
        });
        // A background refresh can finish while the plan confirmation is open.
        var applied = d.team_token ? null : selected || 'personal';
        var pending = applied && applied === this.appliedPlan ? select.value : '';
        this.appliedPlan = applied;
        select.options.length = 0;
        select.add(new Option('<%:Personal plan%>', 'personal'));
        var current;
        teams.forEach(function(team) {
            if (!team || !/^[1-9][0-9]*$/.test(team.team_member_id) || Number(team.team_member_id) > 2147483647) return;
            var id = String(team.team_member_id);
            var active = team.status === 'active';
            var label = team.display_label;
            if (!label) {
                label = (team.name ? team.name + ' · ' : '') + '#' + id;
                if (!active) label += ' · ' + (team.status === 'paused' ? '<%:Paused%>' : '<%:Unavailable%>');
            }
            var option = new Option(label, id);
            option.title = option.text;
            option.disabled = !active || !d.team_supported;
            select.add(option);
            if (id === selected) current = team;
        });
        if (selected && !current) {
            var missing = new Option('#' + selected + ' · <%:Unavailable%>', selected);
            missing.disabled = true;
            select.add(missing);
        }
        var available = pending && Array.prototype.some.call(select.options, function(option) {
            return option.value === pending && !option.disabled;
        });
        select.value = available ? pending : selected || 'personal';
        var usage = document.getElementById('oix-member-usage');
        usage.textContent = '';
        if (selected || d.team_token) {
            var team = d.team_token ? d : current && current.status === 'active' ? current : {};
            var member = team.member_usage || {};
            var month = function(day) { return new Date(day * 86400000).toISOString().slice(0, 7); };
            var currentMonth = typeof d.usage_day === 'number' && month(d.usage_day) === month(this.accountDay());
            usage.textContent = '<%:My usage%>: ' + display(member.used) + ' · <%:This month%>: ' + (currentMonth ? display(member.month_used) : '--');
        }
        this.showUpgrade = !d.team_token && !d.team_supported && (selected || teams.length);
        if (this.showUpgrade) usage.textContent = '<%:Update the oixCloud core to use team plans%>';
        document.getElementById('oix-header-plan').textContent = d.plan || '--';
        document.getElementById('oix-affmoney').textContent = display(d.aff_money);
        document.getElementById('oix-plantime').textContent = d.plan_time || '--';
        document.getElementById('oix-money').textContent = display(d.money);
        document.getElementById('oix-integral').textContent = display(d.integral);
        document.getElementById('oix-traffic').textContent = display(d.traffic);
        document.getElementById('oix-used').textContent = display(d.used);
        document.getElementById('oix-unused').textContent = display(d.unused);
        this.usageDay = d.usage_day;
        this.usageUpdated = d.usage_updated;
        document.getElementById('oix-today-used').textContent = display(d.today_used);
        this.expireUsage();
        this.showNodeFilter(d.plan_rank);
    },

    showNodeFilter: function(rank) {
        var btn = document.getElementById('oix-node-filter');
        if (btn) btn.classList.toggle('oc-hidden', !(this.loggedIn && Number(rank) > 0));
    },

    openNodeFilter: function() {
        if (!ApiCredentialManager.isValid()) {
            this.showLuciExpired();
            return;
        }
        // Open the window inside the click so pop-up blockers allow it; the core gives the address
        var popup = window.open('', '_blank');
        if (!popup) { OixMsg.show('<%:Allow pop-up windows for this page%>', 'error'); return; }
        var self = this;
        ApiCredentialManager.get(OIX_URLS.webLink, {page: 'node-filter'}, function(x, reply) {
            if (ApiCredentialManager.isAuthFailure(x, reply)) {
                popup.close();
                self.showLuciExpired();
                return;
            }
            var address = x && x.status == 200 && reply && reply.url;
            if (!address || String(address).indexOf('https://oixcloud.com/') !== 0) {
                popup.close();
                OixMsg.show((reply && reply.error) || '<%:Unable to open the page%>', 'error');
                return;
            }
            // Closed while the router answered; some browsers throw on navigating it
            try {
                if (popup.closed) return;
                popup.opener = null;
                popup.location.replace(address);
            } catch (e) {
                popup.close();
            }
        }, { ocAllowInvalid: true });
    },

    toggleInfoPage: function() {
        var on = document.getElementById('oix-show-info-page').checked;
        var self = this, session = this.accountSession;
        ApiCredentialManager.get(OIX_URLS.save, {show_info_page: on?'1':'0'}, function(x, status) {
            if (session !== self.accountSession) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                document.getElementById('oix-show-info-page').checked = !on;
                self.showLuciExpired();
                return;
            }
            if (OixAuth.isAuthFailure(x, status)) {
                document.getElementById('oix-show-info-page').checked = !on;
                self.handleOixAuthFailure(x, status);
                return;
            }
            if (x && x.status == 200 && status && status.status === 'success') { OixMsg.show('<%:Setting saved%>', 'success', 2000); }
            else {
                document.getElementById('oix-show-info-page').checked = !on;
                OixMsg.show('<%:Save failed%>', 'error');
            }
        }, { ocAllowInvalid: true });
    },

    startPolling: function() {
        if (this.accountPoller) this.accountPoller.stop();
        if (!this.loggedIn || !ApiCredentialManager.isValid() || !OixAuth.isValid()) return;
        var self = this;
        var delay = function() {
            var remaining = 86400000 - (self.usageNow() + 28800000) % 86400000;
            var untilExpiry = (Number(self.usageUpdated) + 900) * 1000 - self.usageNow();
            return Math.min(600000, remaining, untilExpiry > 0 ? untilExpiry : 600000);
        };
        if (!this.accountPoller) {
            this.accountPoller = ApiCredentialManager.createPoller(function(next) {
                if (!self.loggedIn || !ApiCredentialManager.isValid() || !OixAuth.isValid()) { next(delay()); return; }
                if (!document.hidden) self.loadAccountInfo();
                next(delay());
            }, { interval: delay });
        }
        this.accountPoller.startAfter(delay());
    },
    stopPolling: function() {
        if (this.accountPoller) { this.accountPoller.stop(); this.accountPoller = null; }
        if (this.readyPoller) { this.readyPoller.stop(); this.readyPoller = null; }
    },

    // The account is already signed in while the core keeps loading: refresh the page the
    // moment the core answers, so a slow start needs no manual reload.
    pollAccountUntilReady: function() {
        if (!ApiCredentialManager.isValid() || !OixAuth.isValid()) return;
        var self = this, session = this.accountSession, deadline = Date.now() + 600000;
        if (this.readyPoller) this.readyPoller.stop();
        var stopReady = function() {
            if (self.readyPoller) { self.readyPoller.stop(); self.readyPoller = null; }
        };
        this.readyPoller = ApiCredentialManager.createPoller(function(next) {
            if (!self.loggedIn || session !== self.accountSession || Date.now() > deadline) {
                stopReady();
                return;
            }
            ApiCredentialManager.get(OIX_URLS.info, null, function(x, status) {
                if (!self.loggedIn || session !== self.accountSession) { stopReady(); return; }
                if (ApiCredentialManager.isAuthFailure(x, status)) {
                    stopReady();
                    self.stopPolling();
                    self.showLuciExpired();
                    return;
                }
                if (OixAuth.isAuthFailure(x, status)) {
                    stopReady();
                    self.handleOixAuthFailure(x, status);
                    return;
                }
                if (x && x.status == 200 && status && status.result && typeof status.result === 'object') {
                    stopReady();
                    self.loadAccountInfo();
                    return;
                }
                next(5000);
            });
        }, { interval: 5000 });
        this.readyPoller.start(false);
    },

    doCheckin: function(btn) {
        if (!ApiCredentialManager.isValid()) { this.showLuciExpired(); return; }
        if (!OixAuth.isValid()) return;
        var self = this;
        var session = this.accountSession;
        if (btn) { btn.origHTML = btn.innerHTML; btn.disabled = true; var svg = btn.querySelector('svg'); btn.innerHTML = (svg ? svg.outerHTML : '') + ' <span><%:Check-in...%></span>'; }
        ApiCredentialManager.get(OIX_URLS.checkin, null, function(x, status) {
            if (btn) { btn.disabled = false; btn.innerHTML = btn.origHTML; }
            if (!self.loggedIn || session !== self.accountSession) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                self.stopPolling();
                self.showLuciExpired();
                return;
            }
            if (OixAuth.isAuthFailure(x, status)) {
                self.handleOixAuthFailure(x, status);
                return;
            }
            if (x && x.status == 200 && status && status.result && status.result.ret == 200) {
                OixMsg.show('<%:oixCloud check-in succeeded:%> ' + (status.result.data && status.result.data.checkin || ''), 'success', 4000);
                self.loadAccountInfo();
            } else {
                var msg = (status && status.result && status.result.msg) ? status.result.msg : '';
                OixMsg.show(msg ? ('<%:Check-in failed:%> ' + msg) : '<%:oixCloud check-in failed, please try again later%>', 'error');
            }
        });
    },

    toggleCheckin: function() {
        var on = document.getElementById('oix-checkin-enable').checked;
        var self = this, session = this.accountSession;
        ApiCredentialManager.get(OIX_URLS.save, {checkin: on?'1':'0'}, function(x, status) {
            if (session !== self.accountSession) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) {
                document.getElementById('oix-checkin-enable').checked = !on;
                self.showLuciExpired();
                return;
            }
            if (OixAuth.isAuthFailure(x, status)) {
                document.getElementById('oix-checkin-enable').checked = !on;
                self.handleOixAuthFailure(x, status);
                return;
            }
            if (x && x.status == 200 && status && status.status === 'success') { OixMsg.show('<%:Setting saved%>', 'success', 2000); }
            else {
                document.getElementById('oix-checkin-enable').checked = !on;
                OixMsg.show('<%:Failed to save check-in settings, please try again%>', 'error');
            }
        }, { ocAllowInvalid: true });
    },

    saveCheckin: function() {
        OixMsg.clearAll();
        var on = document.getElementById('oix-checkin-enable').checked;
        var interval = Number(document.getElementById('oix-checkin-interval').value);
        var multiple = Number(document.getElementById('oix-checkin-multiple').value);
        var valid = true;
        if (interval % 1 !== 0 || interval < 1 || interval > 720) { OixMsg.field('oix-checkin-interval', '<%:Check-in interval must be between 1 and 720 hours%>'); OixMsg.show('<%:Check-in interval must be between 1 and 720 hours%>', 'error'); valid = false; }
        if (multiple % 1 !== 0 || multiple < 1 || multiple > 100) { OixMsg.field('oix-checkin-multiple', '<%:Check-in multiple must be a whole number up to 100%>'); OixMsg.show('<%:Check-in multiple must be a whole number up to 100%>', 'error'); valid = false; }
        if (!valid) return;
        var newInterval = String(interval);
        var newMultiple = String(multiple);
        if (newInterval === this.origCheckinInterval && newMultiple === this.origCheckinMultiple) return;
        var self = this, session = this.accountSession;
        ApiCredentialManager.get(OIX_URLS.save, {checkin: on?'1':'0', interval: newInterval, multiple: newMultiple}, function(x, status) {
            if (session !== self.accountSession) return;
            if (ApiCredentialManager.isAuthFailure(x, status)) { self.showLuciExpired(); return; }
            if (OixAuth.isAuthFailure(x, status)) { self.handleOixAuthFailure(x, status); return; }
            if (x && x.status == 200 && status && status.status === 'success') {
                self.origCheckinInterval = newInterval;
                self.origCheckinMultiple = newMultiple;
                OixMsg.show('<%:Check-in settings saved%>', 'success', 4000);
            }
            else { OixMsg.show('<%:Failed to save check-in settings, please try again%>', 'error'); }
        }, { ocAllowInvalid: true });
    },

    validateMultiple: function(inp) {
        if (!inp) return;
        var v = inp.value.trim();
        if (v === '') { OixMsg.field('oix-checkin-multiple', ''); return; }
        var n = parseInt(v, 10);
        if (isNaN(n) || n < 1 || n > 100 || String(n) !== v) {
            OixMsg.field('oix-checkin-multiple', '<%:Check-in multiple must be a whole number up to 100%>');
            OixMsg.show('<%:Check-in multiple must be a whole number up to 100%>', 'error');
        } else {
            OixMsg.field('oix-checkin-multiple', '');
        }
    },

    togglePwd: function(id) {
        var inp = document.getElementById(id);
        if (!inp) return;
        var isPwd = inp.type === 'password';
        inp.type = isPwd ? 'text' : 'password';
        var btn = inp.parentNode.querySelector('.oix-pwd-toggle');
        if (btn) {
            btn.title = isPwd ? btn.getAttribute('data-hide') : btn.getAttribute('data-show');
        }
        var icon = inp.parentNode.querySelector('svg');
        if (icon) {
            icon.innerHTML = isPwd
                ? '<use href="#oc-icon-eye"/>'
                : '<use href="#oc-icon-eye-off"/>';
        }
    },

    toggleAnnounce: function() {
        var body = document.getElementById('oix-announce-body');
        var arrow = document.getElementById('oix-announce-arrow');
        if (!body) return;
        if (body.classList.contains('oix-collapsed')) {
            body.classList.remove('oix-collapsed');
            if (arrow) arrow.style.transform = 'rotate(180deg)';
        } else {
            body.classList.add('oix-collapsed');
            if (arrow) arrow.style.transform = 'rotate(0deg)';
        }
    },

    openWebsite: function() {
        window.open('https://oixcloud.com/');
    }
};

var OixMsg = {
    timer: null,
    show: function(msg, level, timeout) {
        var bar = document.getElementById('oix-msg-bar');
        var icons = {
            success: '<svg width="15" height="15"><use href="#oc-icon-success"/></svg>',
            error:   '<svg width="15" height="15"><use href="#oc-icon-error"/></svg>',
            info:    '<svg width="15" height="15"><use href="#oc-icon-alert-circle"/></svg>'
        };
        bar.classList.remove('oc-hidden'); bar.innerHTML = (icons[level] || icons.info) + '<span></span>';
        bar.querySelector('span').textContent = msg;
        bar.className = 'oix-msg-bar oix-msg-' + (level || 'info');
        clearTimeout(this.timer);
        var t = (timeout !== undefined) ? timeout : (level === 'error' ? 6000 : 3000);
        if (t > 0) { var s=this; this.timer=setTimeout(function(){s.hide();},t); }
    },
    hide: function() { document.getElementById('oix-msg-bar').classList.add('oc-hidden'); },
    // Only the state class changes here: rewriting className would drop oix-input-has-icon
    // and let the password text run under the eye toggle.
    field: function(id, msg) {
        var hint = document.getElementById(id + '-hint'), inp = document.getElementById(id);
        if (hint) { hint.textContent = msg || ''; hint.className = msg ? 'oix-field-hint oix-field-error' : 'oix-field-hint oix-field-help'; }
        if (inp) {
            inp.classList.toggle('oix-input-err', !!msg);
            inp.classList.toggle('oix-input-ok', !msg);
        }
    },
    clearAll: function() {
        this.hide();
        var field = this.field;
        ['oix-email','oix-passwd','oix-token','oix-checkin-interval','oix-checkin-multiple'].forEach(function(id) { field(id, ''); });
    }
};

document.addEventListener('DOMContentLoaded', function() { OixCloud.init(); });
