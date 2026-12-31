// Subscription info cards for config rows; loaded once by upload.htm before the config
// table so rows share one implementation instead of repeating ~340 lines of inline JS.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the
// "openclash/translate_js" controller action.

(function() {
    var instances = {};
    var SUB_INFO_URL = '<%=url("admin", "services", "openclash", "sub_info_get")%>';
    var SUBSCRIBE_DATA_URL = '<%=url("admin", "services", "openclash", "get_subscribe_data")%>';
    var CONFIG_UPLOAD_URL = '/cgi-bin/luci/admin/services/openclash/translate_js?f=config_upload&v=' +
        encodeURIComponent(window.ocPluginVer || '') + '&l=' + encodeURIComponent(window.ocLang || '');
    var SKELETON = '<div class="oc-sk oc-sk-block" style="width:92%"></div><div class="oc-sk oc-sk-block" style="width:55%"></div>';

    function progressbar(v, m, pc, np, f, t, tr) {
        var titleText = v + ' / ' + m + ' (' + pc + '%)';
        if (t && t !== 'null' && tr && tr !== 'null' && parseInt(tr) > 0) {
            titleText += '\n' + t + ' (<%:Remaining%> ' + tr + ' <%:days%>)';
        }
        var fillClass = pc >= 50 ? 'progress_bar_high' : (pc >= 20 ? 'progress_bar_medium' : 'progress_bar_low');
        var expireClass = tr == 'null' ? 'hidden' : 'visible';
        return '<div class="progress_bar_bg" title="' + titleText + '">' +
            '<div class="progress_bar_fill ' + fillClass + '" style="width:' + pc + '%">' +
            '<div class="progress_bar_text">' +
            '<div class="text_show">' + v + ' ' + (f ? f : '/') + ' ' + m + ' ' + (np ? '' : '(' + pc + '%)') + '</div>' +
            '<div class="progress_bar_expire" style="visibility: ' + expireClass + ';"><div class="text_show">' +
            t + ' (<%:Remaining%> ' + tr + ' <%:days%>)</div></div>' +
            '</div>' +
            '</div>' +
            '</div>';
    }

    function progressbarMulti(inst, providers) {
        var providerCount = providers.length;
        var itemWidth;
        var containerClass = 'sub_providers_container';

        if (providerCount === 2) {
            itemWidth = 'calc(50% - 2px)';
            containerClass += ' no-scroll';
        } else if (providerCount === 3) {
            itemWidth = 'calc(33.33% - 2.67px)';
            containerClass += ' no-scroll';
        } else {
            itemWidth = '100px';
        }

        var container = '<div class="' + containerClass + '" id="sub_providers_' + inst.id + '">';

        providers.forEach(function(provider) {
            var percent = parseFloat(provider.percent) || 0;
            var providerName = provider.provider_name || 'Unknown';
            var used = provider.used || '0 B';
            var total = provider.total || 'N/A';
            var surplus = provider.surplus || used;
            var expire = provider.expire || 'null';
            var dayLeft = parseInt(provider.day_left) || 0;
            var bgColorClass = percent >= 50 ? 'progress_bar_high' :
                              (percent >= 20 ? 'progress_bar_medium' : 'progress_bar_low');
            var titleText = surplus + ' / ' + total + ' (' + percent + '%)';
            if (expire !== 'null' && dayLeft > 0) {
                titleText += '\n' + expire + ' (<%:Remaining%> ' + dayLeft + ' <%:days%>)';
            }

            container += '<div class="sub_provider_item" style="width: ' + itemWidth + '" title="' + titleText + '">' +
                '<div class="sub_provider_fill ' + bgColorClass + '" style="width: ' + percent + '%"></div>' +
                '<span class="sub_provider_name">' + providerName + '</span>' +
                '<span class="sub_provider_percent">' + ' (' + percent + '%)' + '</span>' +
                '</div>';
        });

        return container + '</div>';
    }

    function bindDragScroll(container) {
        if (!container || container.dragBound) return;
        container.dragBound = true;

        var isDragging = false;
        var startX;
        var scrollLeft;
        var hasMoved = false;

        container.addEventListener('mousedown', function(e) {
            if (e.target.tagName === 'A' || e.target.tagName === 'BUTTON') return;
            isDragging = true;
            hasMoved = false;
            startX = e.pageX - container.offsetLeft;
            scrollLeft = container.scrollLeft;
            container.classList.add('dragging');
        });

        container.addEventListener('mousemove', function(e) {
            if (!isDragging) return;
            var x = e.pageX - container.offsetLeft;
            var walk = (x - startX) * 2;
            if (Math.abs(walk) > 5) {
                hasMoved = true;
                e.preventDefault();
                container.scrollLeft = scrollLeft - walk;
            }
        });

        function endDrag() {
            isDragging = false;
            container.classList.remove('dragging');
        }

        container.addEventListener('mouseup', endDrag);
        container.addEventListener('mouseleave', endDrag);
        container.addEventListener('dragstart', function(e) { e.preventDefault(); });
    }

    function bindTextDrag(element) {
        if (!element || element.dragBound) return;

        var isDragging = false;
        var startX = 0;
        var startScrollLeft = 0;
        var touchIdentifier = null;

        function endDrag() {
            if (!isDragging) return;
            isDragging = false;
            touchIdentifier = null;
            element.classList.remove('dragging');
        }

        element.addEventListener('mousedown', function(e) {
            isDragging = true;
            startX = e.pageX - element.getBoundingClientRect().left;
            startScrollLeft = element.scrollLeft;
            element.classList.add('dragging');
            e.preventDefault();
        });

        element.addEventListener('mousemove', function(e) {
            if (!isDragging) return;
            var x = e.pageX - element.getBoundingClientRect().left;
            var walk = (x - startX) * 1.2;
            element.scrollLeft = startScrollLeft - walk;
            e.preventDefault();
        });

        element.addEventListener('mouseleave', endDrag);
        element.addEventListener('mouseup', endDrag);

        element.addEventListener('touchstart', function(e) {
            if (!e.touches || e.touches.length !== 1) return;
            var touch = e.touches[0];
            isDragging = true;
            touchIdentifier = touch.identifier;
            startX = touch.pageX - element.getBoundingClientRect().left;
            startScrollLeft = element.scrollLeft;
            element.classList.add('dragging');
        }, { passive: true });

        element.addEventListener('touchmove', function(e) {
            if (!isDragging || !e.touches || e.touches.length === 0) return;
            var touch = null;
            for (var i = 0; i < e.touches.length; i++) {
                if (e.touches[i].identifier === touchIdentifier) {
                    touch = e.touches[i];
                    break;
                }
            }
            if (!touch) return;
            var x = touch.pageX - element.getBoundingClientRect().left;
            var walk = (x - startX) * 1.2;
            element.scrollLeft = startScrollLeft - walk;
            e.preventDefault();
        }, { passive: false });

        element.addEventListener('touchend', endDrag);
        element.addEventListener('touchcancel', endDrag);
        element.addEventListener('dragstart', function(e) { e.preventDefault(); });
        element.dragBound = true;
    }

    function displayProgressbar(inst, status) {
        var target = document.getElementById(inst.id);
        if (!target) return;
        inst.loadingSnapshot = null;
        inst.lastRenderedData = (status && status.providers && status.providers.length > 0) ? status : null;
        target.className = 'sub_tab_show';
        if (status && status.providers && status.providers.length > 0) {
            if (status.providers.length === 1) {
                var provider = status.providers[0];
                target.innerHTML = progressbar(
                    provider.surplus ? provider.surplus : provider.used,
                    provider.total,
                    provider.percent,
                    false,
                    false,
                    provider.expire,
                    provider.day_left
                );
                var textShows = target.querySelectorAll('.text_show');
                for (var i = 0; i < textShows.length; i++) {
                    bindTextDrag(textShows[i]);
                }
            } else {
                target.innerHTML = progressbarMulti(inst, status.providers);
                if (status.providers.length > 3) {
                    bindDragScroll(target.querySelector('.sub_providers_container'));
                }
            }
        } else {
            target.innerHTML = '<span><%:No Sub Info Found%></span>';
        }
    }

    function showLoadingState(inst) {
        var target = document.getElementById(inst.id);
        if (!target) return;
        if (!inst.loadingSnapshot) {
            inst.loadingSnapshot = { className: target.className, innerHTML: target.innerHTML };
        }
        target.className = 'sub_tab_show';
        target.innerHTML = SKELETON;
    }

    function restoreLoadingState(inst) {
        if (!inst || !inst.loadingSnapshot) return;
        var snap = inst.loadingSnapshot;
        inst.loadingSnapshot = null;
        var target = document.getElementById(inst.id);
        if (!target) return;
        if (inst.lastRenderedData) {
            storeSubInfo(inst, inst.lastRenderedData);
            displayProgressbar(inst, inst.lastRenderedData);
            return;
        }
        target.className = snap.className;
        target.innerHTML = snap.innerHTML;
    }

    function storeSubInfo(inst, data) {
        var save = function() {
            try { localStorage.setItem('oc_sub_info_by_file_' + inst.file, JSON.stringify(data)); } catch (e) {}
        };
        (window.requestIdleCallback || function(cb) { setTimeout(cb, 1); })(save);
    }

    function scheduleRefresh(inst, delay, next) {
        if (typeof next === 'function') {
            next(delay);
            return;
        }
        if (!inst.poller) {
            inst.poller = ApiCredentialManager.createPoller(function(pollNext) {
                refresh(inst, false, pollNext);
            }, { interval: delay });
        }
        inst.poller.stop();
        inst.poller.startAfter(delay);
    }

    function refresh(inst, force, next) {
        if (typeof next !== 'function' && inst.poller) inst.poller.stop();
        if (force) inst.retry = 0;

        var cached = localStorage.getItem('oc_sub_info_by_file_' + inst.file);
        var saveInfo = null;
        if (cached) {
            try {
                saveInfo = JSON.parse(cached);
            } catch (e) {
                localStorage.removeItem('oc_sub_info_by_file_' + inst.file);
            }
        }

        if (!ApiCredentialManager.isValid()) {
            if (inst.lastRenderedData) {
                displayProgressbar(inst, inst.lastRenderedData);
            } else if (saveInfo) {
                displayProgressbar(inst, saveInfo);
            } else {
                restoreLoadingState(inst);
            }
            scheduleRefresh(inst, 30000, next);
            return;
        }

        var cachedHasProviders = !!(saveInfo && saveInfo.providers && saveInfo.providers.length > 0);
        var renderedHasProviders = !!(inst.lastRenderedData && inst.lastRenderedData.providers && inst.lastRenderedData.providers.length > 0);
        var shouldFetchNew = true;
        if (!force && inst.retry <= 0) {
            if (saveInfo && (cachedHasProviders || !renderedHasProviders)) displayProgressbar(inst, saveInfo);
            if (saveInfo && saveInfo.get_time) {
                var timeDiff = Math.floor(Date.now() / 1000) - parseInt(saveInfo.get_time);
                if (timeDiff <= 30 * 60) shouldFetchNew = false;
            }
        }

        if (!shouldFetchNew) {
            scheduleRefresh(inst, 15 * 60 * 1000, next);
            return;
        }

        showLoadingState(inst);

        ApiCredentialManager.post(SUB_INFO_URL, { filename: inst.filename, config_file: inst.file }, function(x, status) {
            if (!ApiCredentialManager.isValid() || ApiCredentialManager.isAuthFailure(x, status)) {
                ApiCredentialManager.fail();
                inst.retry = 0;
                restoreLoadingState(inst);
                scheduleRefresh(inst, 30000, next);
                return;
            }
            if (OixAuth.isAuthFailure(x, status)) {
                OixAuth.fail(OixAuth.messageFrom(x, status));
                inst.retry = 0;
                restoreLoadingState(inst);
                scheduleRefresh(inst, 30000, next);
                return;
            }
            if (ocSubInfoIsTransient(x, status)) {
                inst.retry = 0;
                showLoadingState(inst);
                scheduleRefresh(inst, 5000, next);
                return;
            }
            var providers = status && status.providers ? status.providers : null;
            var hasData = !!(x && x.status == 200 && providers && providers.length > 0);
            var needsErrorHandling = !hasData;
            if (hasData) {
                var savedCount = saveInfo && saveInfo.providers ? saveInfo.providers.length : 0;
                if (savedCount > providers.length) needsErrorHandling = true;
            }
            var noSubUrl = (x && x.status == 500 &&
                (String(x.statusText || '') + String(x.responseText || '')).indexOf('Subscription information not found') !== -1);

            if (needsErrorHandling && !noSubUrl && inst.retry <= 0) {
                inst.retry++;
                showLoadingState(inst);
                scheduleRefresh(inst, 5000, next);
                return;
            }

            inst.retry = 0;
            if (hasData) {
                storeSubInfo(inst, status);
                displayProgressbar(inst, status);
            } else if (!noSubUrl && renderedHasProviders) {
                displayProgressbar(inst, inst.lastRenderedData);
            } else if (!noSubUrl && cachedHasProviders) {
                displayProgressbar(inst, saveInfo);
            } else {
                var failInfo = (x && x.status == 200 && providers) ? status : { providers: [], get_time: Math.floor(Date.now() / 1000) };
                storeSubInfo(inst, failInfo);
                displayProgressbar(inst, failInfo);
            }
            scheduleRefresh(inst, 15 * 60 * 1000, next);
        }, { ocPriority: (force || inst.retry > 0) ? 1 : 3 });
    }

    function initInstance(root) {
        if (!root) return null;
        var id = root.getAttribute('data-sub-id');
        if (!id) return null;
        if (instances[id]) return instances[id];
        var file = root.getAttribute('data-sub-file') || '';
        var inst = {
            id: id,
            filename: root.getAttribute('data-sub-name') || file,
            file: file,
            retry: 0,
            poller: null,
            loadingSnapshot: null,
            lastRenderedData: null
        };
        instances[id] = inst;
        refresh(inst, false);
        return inst;
    }

    function findInstance(el) {
        var root = el;
        if (!root || !root.classList || !root.classList.contains('oc-sub-info')) {
            root = el && el.closest ? el.closest('.oc-sub-info') : null;
        }
        return initInstance(root);
    }

    window.OcSubInfo = {
        init: function(root) { return initInstance(root); },
        refreshById: function(id, force) {
            var inst = instances[id];
            if (inst) refresh(inst, force);
        },
        refresh: function(btn, force) {
            if (!ApiCredentialManager.requireValid()) return false;
            var inst = findInstance(btn);
            if (!inst) return false;
            refresh(inst, force);
            return false;
        },
        setUrlConfig: function(btn) {
            if (!ApiCredentialManager.requireValid()) return false;
            var inst = findInstance(btn);
            if (!inst) return false;
            if (typeof SubscriptionUrlSetter === 'undefined') {
                ocRequireScript(CONFIG_UPLOAD_URL, function() { window.OcSubInfo.setUrlConfig(btn); });
                return false;
            }
            SubscriptionUrlSetter.show(inst.filename, "OcSubInfo.refreshById('" + inst.id + "', true)", inst.file);
            return false;
        },
        uploadConfig: function(btn) {
            if (!ApiCredentialManager.requireValid()) return false;
            var inst = findInstance(btn);
            if (!inst) return false;
            if (typeof ConfigUploader === 'undefined') {
                ocRequireScript(CONFIG_UPLOAD_URL, function() { window.OcSubInfo.uploadConfig(btn); });
                return false;
            }
            var filename = inst.filename;
            var callback = "OcSubInfo.refreshById('" + inst.id + "', true)";
            ApiCredentialManager.post(SUBSCRIBE_DATA_URL, { filename: filename, config_file: inst.file }, function(x, status) {
                if (ApiCredentialManager.isAuthFailure(x, status) || !ApiCredentialManager.isValid()) return;
                if (!x || x.status !== 200 || !status) {
                    ocAlert('<%:Failed to get subscribe data%>');
                    return;
                }
                if (ConfigUploader.showEditSubscribe) {
                    ConfigUploader.showEditSubscribe(status, filename, callback);
                } else {
                    ConfigUploader.show(callback);
                }
            }, { ocPriority: 1 });
            return false;
        }
    };

    if (typeof ApiCredentialManager !== 'undefined' && typeof ApiCredentialManager.onInvalid === 'function') {
        ApiCredentialManager.onInvalid(function() {
            Object.keys(instances).forEach(function(id) { restoreLoadingState(instances[id]); });
        });
    }

    function initAll() {
        var roots = document.querySelectorAll('.oc-sub-info[data-sub-id]');
        for (var i = 0; i < roots.length; i++) {
            initInstance(roots[i]);
        }
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initAll);
    } else {
        initAll();
    }
})();
