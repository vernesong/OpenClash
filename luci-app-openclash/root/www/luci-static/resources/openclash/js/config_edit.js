// Extracted from luasrc/view/openclash/config_edit.htm - edit this file, not the template.
// <%:Message%> markers and <%=...%> islands are compiled server-side by the "openclash/translate_js" controller action.

ocRegisterEditorHotkeys();

var ocIcons = ocEditorIcons(24);

var OC_CUSTOM_OVERWRITE = 'openclash_custom_overwrite.sh';

// Uses EditorView.updateListener instead of view.dispatch override.
// dispatch() can receive TransactionSpec objects which lack docChanged.

var ConfigEditor = {
    overlay: null,
    model: null,
    editorInstance: null,
    currentEditorMode: null,
    originalContent: null,
    sourceDraft: null,
    loadId: 0,
    saving: false,
    loadingContent: false,
    syncingEditor: false,
    isModified: false,
    currentZoom: 100,
    currentConfigFile: '',
    zoomLevels: [75, 90, 100, 110, 125, 150, 200],
    isOverwrite: false,
    currentViewMode: 'original',
    runtimeContent: '',
    mergeViewActive: false,
    isFullscreen: false,
    mergeShowDifferences: true,

    overwriteFiles: [],
    overwriteSubInfo: {},
    overwriteSidePanel: null,
    overwriteSideCollapsed: false,
    overwriteSideKey: 'oc_overwrite_side_collapsed',
    overwriteDrag: {
        dragging: null,
        startIndex: null,
        insertIndex: null,
        touchTimer: null,
        scrollTimer: null,
        dragLastY: null,
        isTouchDragging: false,
        touchDraggingMoved: false,
        touchDraggingItem: null,
        startTouch: null,
        mouseDraggingItem: null,
        mouseStart: null,
        mouseStartIndex: null,
        mouseMoved: false
    },

    init: function() {
        this.overlay = document.getElementById('config-editor-overlay');
        this.model = document.getElementById('config-editor-model');
        this.overwriteSidePanel = document.getElementById('overwrite-side-panel');
        this.mergeViewActive = false;
        this.lastFocus = null;

        if (!this.overlay || !this.model) {
            return;
        }

        // keep the modal outside of the page stacking context, otherwise theme sidebars overlap it
        var host = this.overlay.parentNode;
        if (host && host.classList && host.classList.contains('oc') && host.parentNode !== document.body) {
            document.body.appendChild(host);
        }

        if (this.model) this.model.setAttribute('tabindex', '-1');

        this.bindEvents();
        this.restoreOverwriteSide();
        this.watchEditorWidth();
    },

    watchEditorWidth: function() {
        var body = document.querySelector('.config-editor-body');
        if (!body) return;
        var apply = function() {
            var w = body.getBoundingClientRect().width;
            body.classList.toggle('oc-ce-w1', w > 0 && w <= 1040);
            body.classList.toggle('oc-ce-w2', w > 0 && w <= 860);
            body.classList.toggle('oc-ce-w3', w > 0 && w <= 700);
        };
        apply();
        if (typeof ResizeObserver === 'function') {
            this.bodyObserver = new ResizeObserver(apply);
            this.bodyObserver.observe(body);
        } else {
            window.addEventListener('resize', apply);
        }
    },

    bindEvents: function() {
        var self = this;

        document.getElementById('config-editor-save').addEventListener('click', function() {
            self.saveConfigContent();
        });

        document.getElementById('config-editor-download').addEventListener('click', function() {
            self.downloadConfigContent();
        });

        document.getElementById('config-editor-close').addEventListener('click', function() {
            self.closeEditor();
        });

        document.addEventListener('keydown', function(e) {
            if (!self.overlay.classList.contains('show')) return;

            if (e.key === 'Escape' && self.isFullscreen) {
                e.preventDefault();
                self.toggleFullscreen(false);
            } else if (e.key === 'Escape' && !self.isFullscreen) {
                self.closeEditor();
            } else if (e.key === 'Tab') {
                var active = document.activeElement;
                // CM6 owns Tab inside the editor (indent/autocomplete), never steal it
                if (!active || e.defaultPrevented || (active.closest && active.closest('.cm-editor'))) return;
                var list = self.getFocusables();
                if (!list.length) return;
                var first = list[0];
                var last = list[list.length - 1];
                if (!e.shiftKey && (active === last || !self.model.contains(active))) {
                    e.preventDefault();
                    first.focus();
                } else if (e.shiftKey && (active === first || !self.model.contains(active))) {
                    e.preventDefault();
                    last.focus();
                }
            }
        });

        this.overlay.addEventListener('wheel', function(e) {
            if (e.ctrlKey || e.metaKey) {
                e.preventDefault();

                if (e.deltaY < 0) {
                    self.zoomIn();
                } else {
                    self.zoomOut();
                }
            }
        });

        var tabOriginal = document.getElementById('tab-original-config');
        var tabRuntime = document.getElementById('tab-runtime-config');
        if (tabOriginal && tabRuntime) {
            tabOriginal.addEventListener('click', function() {
                if (self.currentViewMode !== 'original') {
                    self.currentViewMode = 'original';
                    self.loadConfigContent();
                    self.updateModeTabs();
                }
            });
            tabRuntime.addEventListener('click', function() {
                if (self.currentViewMode !== 'runtime') {
                    self.currentViewMode = 'runtime';
                    self.loadConfigContent();
                    self.updateModeTabs();
                }
            });
        };

        var layoutBtn = document.getElementById('config-editor-layout');
        if (layoutBtn) {
            layoutBtn.addEventListener('click', function() {
                if (!self.mergeViewActive) {
                    if (!self.editorInstance) return;
                    self.showMergeView();
                    layoutBtn.title = '<%:Restore%>';
                    layoutBtn.setAttribute('aria-label', '<%:Restore%>');
                    layoutBtn.innerHTML = ocIcons.SVG_RESTORE;
                } else {
                    self.hideMergeView();
                    layoutBtn.title = '<%:Compare%>';
                    layoutBtn.setAttribute('aria-label', '<%:Compare%>');
                    layoutBtn.innerHTML = ocIcons.SVG_COMPARE;
                }
            });
        };

        var sideToggle = document.getElementById('overwrite-side-toggle');
        if (sideToggle) {
            sideToggle.addEventListener('click', function() {
                self.toggleOverwriteSide();
            });
        }

        var newFileBtn = document.getElementById('overwrite-new-file');
        if (newFileBtn) {
            newFileBtn.addEventListener('click', function() {
                self.showAddOverwritemodel();
            });
        }

        this.bindOverwriteListEvents();
        this.makeDraggable();
        this.makeResizable();
    },

    show: function(configFile) {
        var self = this;
        this.isOverwrite = false;
        this.currentViewMode = 'original';
        this.currentConfigFile = '';
        this.originalContent = null;
        this.sourceDraft = null;
        this.saving = false;
        this.loadingContent = false;
        this.loadId++;
        this.runtimeContent = '';
        this.isModified = false;
        this.mergeViewActive = false;
        this.isFullscreen = false;

        if (this.editorInstance) {
            this.destroyEditor();
            this.editorInstance = null;
        }
        var textarea = document.getElementById('config-editor-textarea');
        if (textarea) {
            textarea.value = '';
            textarea.classList.add('oc-hidden');
        }
        ocShowLoading(textarea.parentNode, '<%:Loading config file...%>');
        var mergeview = document.getElementById('config-mergeview-container');
        if (mergeview) mergeview.classList.add('oc-hidden');

        var banner = document.getElementById('overwrite-banner');
        if (banner) banner.classList.add('oc-hidden');

        var tabs = document.getElementById('config-mode-tabs');
        if (tabs) tabs.classList.remove('oc-hidden');

        var layoutBtn = document.getElementById('config-editor-layout');
        if (layoutBtn) layoutBtn.classList.remove('oc-hidden');

        if (!configFile) {
            ocAlert('<%:Please select a config file first%>');
            return;
        }

        this.currentConfigFile = configFile;
        this.lastFocus = document.activeElement;
        this.overlay.classList.add('show');
        if (this.model) {
            try { this.model.focus(); } catch (e) {}
        }

        this.model.classList.remove('maximized');
        this.model.classList.remove('minimized');
        this.resetModelStyles();

        var editTitle = document.getElementById('editTitle');
        if (editTitle) {
            editTitle.textContent = '<%:File Edit%>: ';
        }

        var configNameElement = document.getElementById('config-file-name');
        if (configNameElement) {
            configNameElement.textContent = this.formatDisplayName(configFile);
        }

        this.hideMergeView(true);
        this.updateModeTabs();
        self.loadConfigContent();
    },

    showOverwrite: function() {
        var self = this;
        this.isOverwrite = true;
        this.currentViewMode = 'original';
        this.originalContent = null;
        this.sourceDraft = null;
        this.saving = false;
        this.loadingContent = false;
        this.loadId++;
        this.runtimeContent = '';
        this.isModified = false;
        this.mergeViewActive = false;
        this.isFullscreen = false;

        if (this.editorInstance) {
            this.destroyEditor();
            this.editorInstance = null;
        }
        var textarea = document.getElementById('config-editor-textarea');
        if (textarea) {
            textarea.value = '';
            textarea.classList.add('oc-hidden');
        }
        ocShowLoading(textarea.parentNode, '<%:Loading config file...%>');
        var mergeview = document.getElementById('config-mergeview-container');
        if (mergeview) mergeview.classList.add('oc-hidden');

        var banner = document.getElementById('overwrite-banner');
        if (banner) banner.classList.remove('oc-hidden');

        var tabs = document.getElementById('config-mode-tabs');
        if (tabs) tabs.classList.add('oc-hidden');

        var layoutBtn = document.getElementById('config-editor-layout');
        if (layoutBtn) layoutBtn.classList.add('oc-hidden');

        if (!this.currentConfigFile) {
            this.currentConfigFile = '/etc/openclash/custom/openclash_custom_overwrite.sh';
        }
        this.lastFocus = document.activeElement;
        this.overlay.classList.add('show');
        if (this.model) {
            try { this.model.focus(); } catch (e) {}
        }

        this.model.classList.remove('maximized');
        this.model.classList.remove('minimized');
        this.resetModelStyles();

        var editTitle = document.getElementById('editTitle');
        if (editTitle) {
            editTitle.textContent = '<%:Overwrite Edit%>: ';
        }

        if (this.overwriteSidePanel) this.overwriteSidePanel.classList.remove('oc-hidden');
        this.restoreOverwriteSide();
        this.loadOverwriteFiles();

        var configNameElement = document.getElementById('config-file-name');
        if (configNameElement) {
            configNameElement.textContent = this.formatDisplayName(this.currentConfigFile);
        }

        this.hideMergeView(true);
        self.loadConfigContent();
    },

    destroyEditor: function() {
        this.toggleFullscreen(false);
        if (this.editorInstance) {
            if (this.editorInstance.a && this.editorInstance.a.destroy) {
                this.editorInstance.a.destroy();
                if (this.editorInstance.b && this.editorInstance.b.destroy) this.editorInstance.b.destroy();
            } else if (this.editorInstance.destroy) {
                this.editorInstance.destroy();
            } else if (this.editorInstance.toTextArea) {
                this.editorInstance.toTextArea();
            }
            this.editorInstance = null;
        }
        this.currentEditorMode = null;
        var textarea = document.getElementById('config-editor-textarea');
        if (textarea) textarea.classList.remove('oc-hidden');
    },

    toggleFullscreen: function(forceState) {
        var nextState = typeof forceState === 'boolean' ? forceState : !this.isFullscreen;
        this.isFullscreen = nextState;
        window.ocFullscreenActive = nextState;
        if (typeof CM6 !== 'undefined' && CM6.toggleFullscreen) {
            if (nextState) {
                var dom = this.editorInstance;
                if (dom && dom.dom) dom = dom.dom;
                if (dom && dom.classList) {
                    if (typeof ocEnterFullscreen === 'function') ocEnterFullscreen(dom);
                    CM6.toggleFullscreen(dom);
                }
            } else {
                var fsEl = document.getElementById('oc-fullscreen-active');
                if (fsEl) CM6.toggleFullscreen(fsEl);
                if (typeof ocExitFullscreen === 'function') ocExitFullscreen();
            }
        }
    },

    hide: function() {
        this.overlay.classList.remove('show');
        if (this.lastFocus && typeof this.lastFocus.focus === 'function') {
            try { this.lastFocus.focus(); } catch (e) {}
        }
        this.lastFocus = null;

        this.destroyEditor();
        this.overwriteTarget = null;
        this.finishOverwriteDrag();
        window.mergeViewInstance = null;

        this.isModified = false;
        this.originalContent = null;
        this.sourceDraft = null;
        this.saving = false;
        this.loadingContent = false;
        this.loadId++;
        if (this.overwriteSidePanel) this.overwriteSidePanel.classList.add('oc-hidden');
        if (!this.isOverwrite) {
            this.currentConfigFile = '';
        }

        var textarea = document.getElementById('config-editor-textarea');
        var mergeview = document.getElementById('config-mergeview-container');
        var editor_help = document.getElementById('config-editor-help');
        var layoutBtn = document.getElementById('config-editor-layout');

        if (textarea) {
            ocHideLoading(textarea.parentNode);
            textarea.classList.add('oc-hidden');
        }
        if (mergeview) mergeview.classList.add('oc-hidden');
        if (layoutBtn) {
            layoutBtn.classList.remove('active');
            layoutBtn.title = '<%:Compare%>';
            layoutBtn.setAttribute('aria-label', '<%:Compare%>');
            layoutBtn.innerHTML = ocIcons.SVG_COMPARE;
        }
        if (editor_help) editor_help.innerHTML = ocEditorHelpHtml(false);
    },

    getFocusables: function() {
        var nodes = this.model.querySelectorAll('button:not([disabled]):not(.oc-hidden), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [contenteditable="true"]');
        var list = [];
        for (var i = 0; i < nodes.length; i++) {
            if (nodes[i].offsetParent !== null || nodes[i] === document.activeElement) list.push(nodes[i]);
        }
        return list;
    },

    resetModelStyles: function() {
        if (!this.model) return;
        this.model.style.position = '';
        this.model.style.left = '';
        this.model.style.top = '';
        this.model.style.right = '';
        this.model.style.bottom = '';
        this.model.style.margin = '';
        this.model.style.transform = '';
        this.model.style.transition = '';
        this.model.style.width = '';
        this.model.style.height = '';
    },

    formatDisplayName: function(fileName) {
        if (!fileName) return '<%:Unknown%>';

        if (fileName === '/etc/openclash/custom/openclash_custom_overwrite.sh') {
            return 'openclash_custom_overwrite.sh';
        }

        var name = fileName.split('/').pop().split('\\').pop();
        return name;
    },

    updateModeTabs: function() {
        var tabOriginal = document.getElementById('tab-original-config');
        var tabRuntime = document.getElementById('tab-runtime-config');
        var saveBtn = document.getElementById('config-editor-save');
        if (this.isOverwrite) {
            if (tabOriginal && tabRuntime) {
                tabOriginal.classList.remove('active');
                tabRuntime.classList.remove('active');
            }
            if (saveBtn) {
                saveBtn.disabled = !!this.saving || !!this.loadingContent || !this.isModified;
            }
            return;
        }
        if (tabOriginal && tabRuntime) {
            if (this.currentViewMode === 'original') {
                tabOriginal.classList.add('active');
                tabRuntime.classList.remove('active');
                if (saveBtn) {
                    saveBtn.disabled = !!this.saving || !!this.loadingContent || !this.isModified;
                }
            } else {
                tabOriginal.classList.remove('active');
                tabRuntime.classList.add('active');
                if (saveBtn) {
                    saveBtn.disabled = true;
                }
            }
        }
    },

    // Only writable documents can update the draft, including the left side of a comparison.
    trackSource: function(update) {
        if (!update.docChanged || this.syncingEditor) return;
        if (update.transactions && update.transactions.length) {
            for (var i = 0; i < update.transactions.length; i++) {
                var tr = update.transactions[i];
                if (tr && typeof tr.isUserEvent === 'function' && tr.isUserEvent('oc.refresh')) return;
            }
        }
        this.sourceDraft = update.state.doc.toString();
        this.isModified = this.sourceDraft !== this.originalContent;
        this.updateSaveButtonState();
    },

    // Replace only the changed span so refreshes keep the cursor, selection and scroll position.
    applyEditorContent: function(view, content) {
        if (!view || !view.state || !view.state.doc) return false;
        var oldText = view.state.doc.toString();
        if (oldText === content) return false;
        var start = 0;
        var oldEnd = oldText.length;
        var newEnd = content.length;
        var maxPrefix = Math.min(oldEnd, newEnd);
        while (start < maxPrefix && oldText.charCodeAt(start) === content.charCodeAt(start)) start++;
        while (oldEnd > start && newEnd > start && oldText.charCodeAt(oldEnd - 1) === content.charCodeAt(newEnd - 1)) {
            oldEnd--;
            newEnd--;
        }
        this.syncingEditor = true;
        try {
            view.dispatch({
                changes: { from: start, to: oldEnd, insert: content.slice(start, newEnd) },
                userEvent: 'oc.refresh'
            });
        } finally {
            this.syncingEditor = false;
        }
        return true;
    },

    exitMergeViewState: function(keepTextareaHidden) {
        var container = document.getElementById('config-mergeview-container');
        var textarea = document.getElementById('config-editor-textarea');
        var tabs = document.getElementById('config-mode-tabs');
        var editor_help = document.getElementById('config-editor-help');
        var layoutBtn = document.getElementById('config-editor-layout');
        if (this.mergeViewActive && this.editorInstance) {
            this.destroyEditor();
        }
        this.mergeViewActive = false;
        window.mergeViewInstance = null;
        if (container) {
            container.innerHTML = '';
            container.classList.add('oc-hidden');
        }
        if (!keepTextareaHidden && !this.isOverwrite && textarea) textarea.classList.remove('oc-hidden');
        if (!this.isOverwrite && tabs) tabs.classList.remove('oc-hidden');
        if (layoutBtn) {
            layoutBtn.classList.remove('active');
            layoutBtn.title = '<%:Compare%>';
            layoutBtn.setAttribute('aria-label', '<%:Compare%>');
            layoutBtn.innerHTML = ocIcons.SVG_COMPARE;
        }
        if (editor_help) editor_help.innerHTML = ocEditorHelpHtml(false);
    },

    loadConfigContent: function(options) {
        var opts = options || {};
        var force = !!opts.force;
        var quiet = !!opts.quiet;
        var keepDraft = opts.keepDraft !== false;
        if (this.mergeViewActive) this.exitMergeViewState(true);

        var loadId = ++this.loadId;
        var targetConfigFile = this.currentConfigFile;
        var switchingOverwrite = this.isOverwrite && this.overwriteTarget !== targetConfigFile;
        if (this.loadingContent !== switchingOverwrite) {
            this.loadingContent = switchingOverwrite;
            this.updateSaveButtonState();
        }
        var self = this;
        var statusText = document.getElementById('config-editor-status-text');
        var textarea = document.getElementById('config-editor-textarea');
        var mergeview = document.getElementById('config-mergeview-container');
        if (mergeview) mergeview.classList.add('oc-hidden');

        if (!quiet && statusText) statusText.textContent = '<%:Loading...%>';

        var url, mode;
        if (this.isOverwrite) {
            var file = this.currentConfigFile || '/etc/openclash/custom/openclash_custom_overwrite.sh';
            url = '/cgi-bin/luci/admin/services/openclash/config_file_read?config_file=' + encodeURIComponent(file);
            if (file.endsWith('.yaml') || file.endsWith('.yml')) {
                mode = "text/yaml";
            } else if (file.endsWith('.sh')) {
                mode = "text/x-sh";
            } else {
                mode = "text/x-properties";
            }
        } else if (this.currentViewMode === 'runtime') {
            var runtimePath = '/etc/openclash/' + encodeURIComponent(this.formatDisplayName(this.currentConfigFile));
            url = '/cgi-bin/luci/admin/services/openclash/config_file_read?config_file=' + runtimePath;
            mode = "text/yaml";
        } else {
            url = '/cgi-bin/luci/admin/services/openclash/config_file_read?config_file=' + encodeURIComponent(this.currentConfigFile);
            mode = "text/yaml";
        }

        function renderEditor(content, mode, readOnly, lint) {
            if (loadId !== self.loadId) return;
            if (typeof CM6 === 'undefined') {
                ocRequireCM6(function() { renderEditor(content, mode, readOnly, lint); });
                return;
            }
            textarea.value = content;

            var editorKey = mode + '|' + (readOnly ? 'r' : 'w') + '|' + (lint ? 'l' : 'n');

            if (self.editorInstance && self.currentEditorMode === editorKey && !self.mergeViewActive) {
                self.applyEditorContent(self.editorInstance, content);
                self.updateSaveButtonState();
                textarea.classList.add('oc-hidden');
                ocHideLoading(textarea.parentNode);
                return;
            }

            if (self.editorInstance) {
                self.destroyEditor();
            }
            self.currentEditorMode = editorKey;

            var exts = [];
            var isDark = isDarkBackground(document.body);
            var topSearch = (CM6 && CM6.topSearchExtension) ? CM6.topSearchExtension() : null;
            exts.push(CM6.themeExtension(isDark));
            if (topSearch) exts.push(topSearch);

            if (mode === 'text/yaml' || mode === 'text/x-yaml') {
                exts.push(CM6.yaml());
                if (lint) {
                    exts.push(CM6.yamlLinter());
                    exts.push(CM6.lintGutter());
                }
                exts.push(CM6.autocompletion({ override: [CM6.mihomoCompletion] }));
                exts.push(CM6.indentUnit.of("  "));
                exts.push(CM6.indentMarkerExtension());
            } else if (mode === 'text/x-sh' || mode === 'shell') {
                exts.push(CM6.StreamLanguage.define(CM6.shell));
            } else if (mode === 'text/x-properties' || mode === 'properties') {
                exts.push(CM6.StreamLanguage.define(CM6.properties));
            }

            if (readOnly) {
                exts.push(CM6.EditorState.readOnly.of(true));
            } else {
                if (mode === 'text/yaml' || mode === 'text/x-yaml') {
                    exts.push(CM6.placeholderExtension('<%:Enter YAML configuration...%>'));
                } else if (mode === 'text/x-sh' || mode === 'shell') {
                    exts.push(CM6.placeholderExtension('<%:Enter shell script...%>'));
                } else {
                    exts.push(CM6.placeholderExtension('<%:Enter configuration...%>'));
                }
            }

            exts.push(CM6.keymap.of([
                { key: 'Ctrl-s', run: function() {
                    if (!readOnly) self.saveConfigContent();
                    return true;
                }}
            ]));

            if (!readOnly) {
                exts.push(CM6.EditorView.updateListener.of(self.trackSource.bind(self)));
            }

            var parent = textarea.parentNode;
            self.editorInstance = new CM6.EditorView({
                state: CM6.EditorState.create({
                    doc: content,
                    extensions: [CM6.baseExtensions(), ...exts]
                }),
                parent: parent
            });

            textarea.classList.add('oc-hidden');
            if (CM6.primeEditorLayout) CM6.primeEditorLayout(self.editorInstance);
            self.editorInstance.dom.style.height = '100%';
            ocHideLoading(textarea.parentNode);

            if (CM6.mirrorThemeScrollbar) CM6.mirrorThemeScrollbar();
        }

        if (!force && !this.isOverwrite) {
            if (this.currentViewMode === 'original' && this.originalContent !== null) {
                renderEditor(this.sourceDraft !== null ? this.sourceDraft : this.originalContent, "text/yaml", false, true);
                if (!quiet && statusText) statusText.textContent = '<%:Ready%>';
                self.updateModeTabs();
                return Promise.resolve();
            }
            if (this.currentViewMode === 'runtime' && this.runtimeContent) {
                renderEditor(this.runtimeContent, "text/yaml", true, false);
                if (!quiet && statusText) statusText.textContent = '<%:Runtime config (read only)%>';
                self.updateModeTabs();
                return Promise.resolve();
            }
        }

        return ApiCredentialManager.fetch(url, { ocAllowInvalid: true, ocPriority: 1 })
            .then(function(r) {
                if (!r.ok) throw new Error('HTTP ' + r.status);
                return r.text();
            })
            .then(function(content) {
                if (loadId !== self.loadId) return;
                if (switchingOverwrite) {
                    self.overwriteTarget = targetConfigFile;
                    self.originalContent = null;
                    self.sourceDraft = null;
                    self.saving = false;
                    self.loadingContent = false;
                    self.isModified = false;
                }
                if (self.currentViewMode === 'runtime' && !self.isOverwrite) {
                    self.runtimeContent = content;
                    renderEditor(self.runtimeContent, "text/yaml", true, false);
                    if (!quiet && statusText) statusText.textContent = '<%:Runtime config (read only)%>';
                } else {
                    var previousDraft = keepDraft ? self.sourceDraft : null;
                    self.originalContent = content;
                    if (previousDraft !== null) {
                        self.sourceDraft = previousDraft;
                        self.isModified = previousDraft !== content;
                        renderEditor(previousDraft, mode, false, !self.isOverwrite);
                    } else {
                        self.sourceDraft = null;
                        self.isModified = false;
                        renderEditor(content, mode, false, !self.isOverwrite);
                    }
                    if (!quiet && statusText) statusText.textContent = '<%:Ready%>';
                }
                self.updateModeTabs();
                self.updateSaveButtonState();
            })
            .catch(function(err) {
                if (loadId !== self.loadId) return;
                ocHideLoading(textarea.parentNode);
                if (!self.editorInstance && textarea) textarea.classList.remove('oc-hidden');
                if (switchingOverwrite) {
                    self.loadingContent = false;
                    if (self.overwriteTarget && self.currentConfigFile !== self.overwriteTarget) {
                        self.currentConfigFile = self.overwriteTarget;
                        var nameEl = document.getElementById('config-file-name');
                        if (nameEl) nameEl.textContent = self.formatDisplayName(self.currentConfigFile);
                        self.updateOverwriteActiveState();
                    }
                    self.updateSaveButtonState();
                }
                if (!quiet && statusText) statusText.textContent = '<%:Load failed%>';
            });
    },

    refreshActiveContent: function(options) {
        options = options || {};
        if (!this.overlay || !this.overlay.classList.contains('show') || !this.currentConfigFile) return;
        if (this.mergeViewActive) {
            return this.refreshMergeContent(options);
        }
        return this.loadConfigContent({ force: true, quiet: !!options.quiet, keepDraft: options.keepDraft !== false });
    },

    refreshMergeContent: function(options) {
        options = options || {};
        var quiet = !!options.quiet;
        var keepDraft = options.keepDraft !== false;
        var self = this;
        if (this.isOverwrite || !this.mergeViewActive || !this.editorInstance ||
            !this.editorInstance.a || !this.editorInstance.b) {
            return this.showMergeView({ force: true, quiet: quiet, keepDraft: keepDraft });
        }
        var statusText = document.getElementById('config-editor-status-text');
        var loadId = ++this.loadId;
        var target = this.currentConfigFile;
        var runtimePath = '/etc/openclash/' + this.formatDisplayName(target);
        var readConfig = function(path) {
            var url = '/cgi-bin/luci/admin/services/openclash/config_file_read?config_file=' + encodeURIComponent(path);
            return ApiCredentialManager.fetch(url, { ocAllowInvalid: true, ocPriority: 1 }).then(function(r) {
                if (!r.ok) throw new Error('HTTP ' + r.status);
                return r.text();
            });
        };
        return Promise.all([
            readConfig(target),
            readConfig(runtimePath)
        ]).then(function(contents) {
            if (loadId !== self.loadId) return;
            self.originalContent = contents[0];
            self.runtimeContent = contents[1];
            if (self.sourceDraft !== null && !keepDraft) self.sourceDraft = null;
            self.isModified = self.sourceDraft !== null && self.sourceDraft !== self.originalContent;
            var original = self.sourceDraft !== null ? self.sourceDraft : self.originalContent;
            self.applyEditorContent(self.editorInstance.a, original);
            self.applyEditorContent(self.editorInstance.b, self.runtimeContent);
            self.updateSaveButtonState();
            if (!quiet && statusText) statusText.textContent = '<%:Compare mode: left(Original Config), right(Runtime Config)%>';
        }).catch(function() {
            if (loadId !== self.loadId) return;
            if (!quiet && statusText) statusText.textContent = '<%:Load failed%>';
        });
    },

    refreshContent: function(options) {
        return this.refreshActiveContent(options);
    },

    refreshIfOpen: function(configFile, options) {
        if (!this.overlay || !this.overlay.classList.contains('show')) return false;
        if (configFile && this.currentConfigFile !== configFile) return false;
        this.refreshActiveContent(options);
        return true;
    },

    showMergeView: function(options) {
        var opts = options || {};
        var force = !!opts.force;
        var quiet = !!opts.quiet;
        var keepDraft = opts.keepDraft !== false;
        var self = this;
        if (this.isOverwrite || !this.editorInstance) return;
        if (typeof CM6 === 'undefined') {
            ocRequireCM6(function() { self.showMergeView(options); });
            return;
        }
        var container = document.getElementById('config-mergeview-container');
        var textarea = document.getElementById('config-editor-textarea');
        var tabs = document.getElementById('config-mode-tabs');
        var editor_help = document.getElementById('config-editor-help');
        var statusText = document.getElementById('config-editor-status-text');

        if (tabs) tabs.classList.add('oc-hidden');
        if (textarea) {
            textarea.classList.add('oc-hidden');
            ocHideLoading(textarea.parentNode);
        }
        if (container) container.classList.remove('oc-hidden');
        if (!quiet && statusText) statusText.textContent = '<%:Loading...%>';
        if (editor_help) editor_help.innerHTML = ocEditorHelpHtml(true);

        var loadId = ++this.loadId;
        var readConfig = function(path, cached) {
            if (!force && cached !== null && cached !== '') return Promise.resolve(cached);
            var url = '/cgi-bin/luci/admin/services/openclash/config_file_read?config_file=' + encodeURIComponent(path);
            return ApiCredentialManager.fetch(url, { ocAllowInvalid: true, ocPriority: 1 }).then(function(r) {
                if (!r.ok) throw new Error('HTTP ' + r.status);
                return r.text();
            });
        };
        var target = self.currentConfigFile;
        var runtimePath = '/etc/openclash/' + self.formatDisplayName(target);

        this.mergeShowDifferences = true;

        Promise.all([
            readConfig(self.currentConfigFile, self.originalContent),
            readConfig(runtimePath, self.runtimeContent)
        ]).then(function(contents){
            if (loadId !== self.loadId) return;
            self.originalContent = contents[0];
            self.runtimeContent = contents[1];
            if (self.sourceDraft !== null && !keepDraft) self.sourceDraft = null;
            self.isModified = self.sourceDraft !== null && self.sourceDraft !== self.originalContent;
            var original = self.sourceDraft !== null ? self.sourceDraft : self.originalContent;
            var runtime = self.runtimeContent;
            self.currentViewMode = 'original';
            container.innerHTML = '';
            if (self.editorInstance) self.destroyEditor();

            var isDark = isDarkBackground(document.body);
            var themeExt = CM6.themeExtension(isDark);
            var topSearch = (CM6 && CM6.topSearchExtension) ? CM6.topSearchExtension() : null;
            var extA = [CM6.baseExtensions([], { holdRows: 150 }), themeExt, CM6.placeholderExtension('<%:Edit original config...%>'), CM6.yaml(), CM6.yamlLinter(), CM6.lintGutter(), CM6.autocompletion({ override: [CM6.mihomoCompletion] }), CM6.indentUnit.of("  "), CM6.indentMarkerExtension(), CM6.parseAheadExtension()];
            var extB = [CM6.baseExtensions([], { holdRows: 150 }), themeExt, CM6.placeholderExtension('<%:Runtime config (read only)%>'), CM6.yaml(), CM6.indentUnit.of("  "), CM6.indentMarkerExtension(), CM6.EditorState.readOnly.of(true), CM6.parseAheadExtension()];
            if (topSearch) {
                extA.push(topSearch);
                extB.push(topSearch);
            }

            extA.push(CM6.EditorView.updateListener.of(self.trackSource.bind(self)));

            self.editorInstance = new CM6.MergeView(Object.assign({
                a: {
                    doc: original,
                    extensions: extA
                },
                b: {
                    doc: runtime,
                    extensions: extB
                },
                parent: container
            }, ocMergeViewOptions({ highlightChanges: self.mergeShowDifferences })));

            self.mergeViewActive = true;
            self.currentEditorMode = 'merge';
            self.updateSaveButtonState();
            window.mergeViewInstance = self.editorInstance;

            if (CM6.primeMergeLayout) CM6.primeMergeLayout(self.editorInstance);
            if (CM6.mergeScrollSync) CM6.mergeScrollSync(self.editorInstance);
            if (CM6.mirrorThemeScrollbar) CM6.mirrorThemeScrollbar();

            if (!quiet && statusText) statusText.textContent = '<%:Compare mode: left(Original Config), right(Runtime Config)%>';
            var layoutBtn = document.getElementById('config-editor-layout');
            if (layoutBtn) layoutBtn.classList.add('active');
        }, function() {
            if (loadId !== self.loadId) return;
            self.hideMergeView(true);
            if (!quiet && statusText) statusText.textContent = '<%:Load failed%>';
        });
    },

    hideMergeView: function(keepEditor) {
        this.exitMergeViewState(!!keepEditor);
        if (!keepEditor) this.loadConfigContent();
    },

    saveConfigContent: function(onDone) {
        if (!this.editorInstance || !this.isModified || this.saving || this.loadingContent) {
            if (onDone) onDone(false);
            return;
        }

        var self = this;
        var statusText = document.getElementById('config-editor-status-text');
        var saveBtn = document.getElementById('config-editor-save');
        var previousStatus = statusText ? statusText.textContent : '';

        statusText.textContent = '<%:Saving...%>';
        saveBtn.disabled = true;

        var content = this.sourceDraft;
        if (!content) {
            saveBtn.disabled = false;
            statusText.textContent = '<%:Config file content is empty%>';
            if (onDone) onDone(false);
            return;
        }

        var target = this.isOverwrite ? (this.currentConfigFile || '/etc/openclash/custom/openclash_custom_overwrite.sh') : this.currentConfigFile;
        var formData = new FormData();
        formData.append('content', new Blob([content.replace(/\r\n?/g, '\n')], { type: 'text/plain' }), target.split('/').pop());

        this.saving = formData;
        ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/config_file_save?config_file=' + encodeURIComponent(target), {
            method: 'POST',
            body: formData,
            ocAllowInvalid: true,
            ocPriority: 1
        })
        .then(function(r) {
            if (!r.ok) throw new Error('HTTP ' + r.status);
            return r.json();
        })
        .then(function(data) {
            if (self.saving !== formData) return;
            self.saving = false;
            if (ApiCredentialManager.isAuthError(data)) {
                if (statusText) statusText.textContent = previousStatus;
                self.updateSaveButtonState();
                if (onDone) onDone(false);
                return;
            }

            if (data.status === 'success') {
                var noNewEdits = self.sourceDraft === content;
                self.originalContent = content;
                if (noNewEdits) self.sourceDraft = null;
                self.isModified = !noNewEdits;
                self.updateSaveButtonState();
                statusText.textContent = '<%:Saved successfully%>';
                if (onDone) onDone(!self.isModified);

                if (self.overlay && self.overlay.classList.contains('show') &&
                    self.currentConfigFile === target) {
                    self.refreshActiveContent({ force: true, quiet: true, keepDraft: true });
                }

                setTimeout(function() {
                    if (statusText && statusText.textContent === '<%:Saved successfully%>') {
                        statusText.textContent = '<%:Ready%>';
                    }
                }, 3000);
            } else {
                statusText.textContent = '<%:Save failed%>: ' + (data.message || '<%:Unknown error%>');
                self.updateSaveButtonState();
                if (onDone) onDone(false);

                setTimeout(function() {
                    if (statusText && statusText.textContent.indexOf('<%:Save failed%>') === 0) {
                        statusText.textContent = '<%:Ready%>';
                    }
                }, 3000);
            }
        })
        .catch(function(err) {
            if (self.saving !== formData) return;
            self.saving = false;
            if (!ApiCredentialManager.isValid()) {
                if (statusText) statusText.textContent = previousStatus;
                self.updateSaveButtonState();
                if (onDone) onDone(false);
                return;
            }
            self.updateSaveButtonState();
            statusText.textContent = '<%:Failed to save config file:%> ' + err.message;
            if (onDone) onDone(false);
        });
    },

    downloadConfigContent: function() {
        if (!this.editorInstance) {
            document.getElementById('config-editor-status-text').textContent = '<%:Editor not ready%>';
            return;
        }

        var content;
        if (this.mergeViewActive && this.editorInstance && this.editorInstance.a) {
            content = this.editorInstance.a.state.doc.toString();
        } else if (this.editorInstance.state) {
            content = this.editorInstance.state.doc.toString();
        } else {
            content = '';
        }

        var filename;
        if (this.isOverwrite) {
            filename = this.formatDisplayName(this.currentConfigFile);
            if (!filename) filename = 'openclash_custom_overwrite.sh';
        } else {
            filename = this.formatDisplayName(this.currentConfigFile);
            if (!filename.toLowerCase().endsWith('.yaml') && !filename.toLowerCase().endsWith('.yml')) {
                filename += '.yaml';
            }
        }

        try {
            ocDownloadBlob(new Blob([content], { type: 'text/yaml;charset=utf-8' }), filename);

            var statusText = document.getElementById('config-editor-status-text');
            if (statusText) {
                var originalText = statusText.textContent;
                statusText.textContent = '<%:Download started%>';

                setTimeout(function() {
                    if (statusText && statusText.textContent === '<%:Download started%>') {
                        statusText.textContent = originalText;
                    }
                }, 2000);
            }

        } catch (error) {
            document.getElementById('config-editor-status-text').textContent = '<%:Download failed:%> ' + error.message;
        }
    },

    updateSaveButtonState: function() {
        this.updateModeTabs();
    },

    restoreOverwriteSide: function() {
        var stored = null;
        try {
            stored = window.localStorage.getItem(this.overwriteSideKey);
        } catch (e) {
            stored = null;
        }
        if (stored === '1' || stored === '0') {
            this.overwriteSideCollapsed = stored === '1';
        } else {
            this.overwriteSideCollapsed = window.innerWidth < 768;
        }
        this.applyOverwriteSideState();
    },

    toggleOverwriteSide: function() {
        this.overwriteSideCollapsed = !this.overwriteSideCollapsed;
        this.applyOverwriteSideState(true);
    },

    applyOverwriteSideState: function(persist) {
        var panel = this.overwriteSidePanel;
        if (!panel) return;

        if (this.overwriteSideCollapsed) {
            panel.classList.add('rail');
        } else {
            panel.classList.remove('rail');
        }

        var toggle = document.getElementById('overwrite-side-toggle');
        if (toggle) {
            toggle.title = this.overwriteSideCollapsed ? '<%:Expand%>' : '<%:Collapse%>';
        }

        if (persist) {
            try {
                window.localStorage.setItem(this.overwriteSideKey, this.overwriteSideCollapsed ? '1' : '0');
            } catch (e) {
                return;
            }
        }
    },

    loadOverwriteFiles: function() {
        var self = this;
        return ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/overwrite_file_list', { ocAllowInvalid: true, ocPriority: 1 })
        .then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
        .then(function(data) {
            if (ApiCredentialManager.isAuthError(data)) return self.overwriteFiles;
            var files = [];
            if (data.overwrite_files) {
                files = data.overwrite_files.filter(function(f) {
                    return (f.path && (f.path.indexOf('/etc/openclash/overwrite/') === 0 || f.path === '/etc/openclash/custom/openclash_custom_overwrite.sh'));
                });
            }
            files = files.filter(f => f.path !== '/etc/openclash/custom/openclash_custom_overwrite.sh');
            files.unshift({
                path: '/etc/openclash/custom/openclash_custom_overwrite.sh',
                name: 'openclash_custom_overwrite.sh'
            });
            self.overwriteFiles = files;
            self.loadOverwriteSubInfo();
            return self.overwriteFiles;
        })
        .catch(function() {
            return self.overwriteFiles;
        });
    },

    loadOverwriteSubInfo: function() {
        var self = this;
        return ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', { ocAllowInvalid: true, ocPriority: 1 })
        .then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
        .then(function(data) {
            if (ApiCredentialManager.isAuthError(data)) return;
            if (data.status === 'success') {
                self.overwriteSubInfo = (data && data.data) ? data.data : {};
                Object.keys(self.overwriteSubInfo).forEach(function(key) {
                    var subInfo = self.overwriteSubInfo[key] || {};
                    subInfo.config = self.parseOverwriteConfigValue(subInfo.config);
                    self.overwriteSubInfo[key] = subInfo;
                });
                var customEntry = self.overwriteFiles.filter(function(f) {
                    return self.getOverwriteFileName(f) === OC_CUSTOM_OVERWRITE;
                });
                var moduleEntries = self.overwriteFiles.filter(function(f) {
                    return self.getOverwriteFileName(f) !== OC_CUSTOM_OVERWRITE;
                });
                moduleEntries.sort(function(a, b) {
                    return self.getOverwriteOrder(self.getOverwriteFileName(a)) - self.getOverwriteOrder(self.getOverwriteFileName(b));
                });
                // keep the built-in custom overwrite script pinned at the first position
                self.overwriteFiles = customEntry.concat(moduleEntries);
                self.renderOverwriteCards();
            } else {
                var statusText = document.getElementById('config-editor-status-text');
                if (statusText) statusText.textContent = '<%:Load failed%>: ' + (data.message || '');
            }
        })
        .catch(function() {});
    },

    updateOverwriteActiveState: function() {
        var list = this.getOverwriteList();
        if (!list) return;
        var items = list.querySelectorAll('.overwrite-item');
        for (var i = 0; i < items.length; i++) {
            items[i].classList.toggle('active', items[i].dataset.file === this.currentConfigFile);
        }
    },

    isOverwriteFileActive: function(name, path) {
        if (!this.isOverwrite) return false;
        var current = this.currentConfigFile;
        return current === path || current === '/etc/openclash/overwrite/' + name;
    },

    renderOverwriteCards: function() {
        var self = this;
        if (!this.overwriteSidePanel) return;
        var list = document.getElementById('overwrite-side-list');
        if (!list) return;
        var previousScrollTop = list.scrollTop;
        list.innerHTML = '';

        var statusText = document.getElementById('config-editor-status-text');
        var itemCount = 0;

        var appendAvatar = function(item, name) {
            var avatar = document.createElement('div');
            avatar.className = 'overwrite-item-avatar';
            var letter = (name.charAt(0) || '?').toUpperCase();
            avatar.textContent = letter;
            if (letter.charCodeAt(0) > 0x2e80) {
                avatar.classList.add('cjk');
            }
            item.appendChild(avatar);
        };

        var appendMain = function(item, name, subText, tagText, tagClass) {
            var main = document.createElement('div');
            main.className = 'overwrite-item-main';

            var line = document.createElement('div');
            line.className = 'overwrite-item-line';

            var title = document.createElement('div');
            title.className = 'overwrite-item-title';
            title.textContent = name;
            line.appendChild(title);
            main.appendChild(line);

            var meta = document.createElement('div');
            meta.className = 'overwrite-item-meta';

            if (tagText) {
                var tag = document.createElement('span');
                tag.className = 'overwrite-item-tag' + (tagClass ? ' ' + tagClass : '');
                tag.textContent = tagText;
                meta.appendChild(tag);
            }

            var info = document.createElement('div');
            info.className = 'overwrite-item-sub';
            info.textContent = subText;
            meta.appendChild(info);
            main.appendChild(meta);

            item.appendChild(main);

            return { line: line, meta: meta };
        };

        var selectFile = function(path) {
            if (self.currentConfigFile === path) return;
            self.currentConfigFile = path;
            self.loadConfigContent();
            self.updateOverwriteActiveState();
            var configNameElement = document.getElementById('config-file-name');
            if (configNameElement) {
                configNameElement.textContent = self.formatDisplayName(path);
            }
        };

        var customIdx = self.overwriteFiles.findIndex(f => (f.name === 'openclash_custom_overwrite.sh' || (f.path && f.path.endsWith('/openclash_custom_overwrite.sh'))));
        var customFile = customIdx !== -1 ? self.overwriteFiles[customIdx] : null;

        if (customFile) {
            var customName = self.getOverwriteFileName(customFile);

            var customItem = document.createElement('div');
            customItem.className = 'overwrite-item';
            customItem.dataset.file = customFile.path;
            customItem.dataset.index = 'custom';
            customItem.title = customName;

            if (self.currentConfigFile === customFile.path) {
                customItem.classList.add('active');
            }

            appendAvatar(customItem, customName);
            appendMain(customItem, customName, '<%:Local Mod%>', '<%:Builtin%>', 'builtin');

            customItem.onclick = function() {
                selectFile(customFile.path);
            };

            customItem.draggable = false;

            list.appendChild(customItem);
            itemCount++;
        }

        var files = self.overwriteFiles.filter((f, i) => i !== customIdx);
        files.forEach(function(file, idx) {
            var name = self.getOverwriteFileName(file);
            var sub = self.overwriteSubInfo[name] || {};
            var registered = !!self.overwriteSubInfo[name];
            var enable = typeof sub.enable !== 'undefined' ? sub.enable : 0;
            var builtin = sub.official == 1;
            var dedicated = sub.dedicated == 1;
            var tagText = !registered ? '<%:Unset%>' : (builtin ? '<%:Builtin%>' : (dedicated ? '<%:Dedicated%>' : ''));
            var tagClass = registered ? (builtin ? 'builtin' : (dedicated ? 'dedicated' : '')) : '';

            var item = document.createElement('div');
            item.className = 'overwrite-item';
            item.dataset.file = file.path;
            item.dataset.index = idx;
            item.title = sub.desc ? name + '\n' + sub.desc : name;

            if (self.currentConfigFile === file.path) {
                item.classList.add('active');
            }
            if (!registered) {
                item.classList.add('unconfigured');
            } else if (enable != 1) {
                item.classList.add('off');
            }

            appendAvatar(item, name);
            var itemParts = appendMain(item, name, sub.url ? '<%:Sub Mod%>' : '<%:Local Mod%>', tagText, tagClass);

            var switchLabel = document.createElement('label');
            switchLabel.className = 'oc-switch';

            var switchInput = document.createElement('input');
            switchInput.type = 'checkbox';
            switchInput.checked = enable == 1 ? true : false;
            switchInput.onchange = function(e) {
                e.stopPropagation();
                if (switchInput.dataset.busy === '1') return;

                var newEnable = switchInput.checked ? 1 : 0;
                var formData = new FormData();
                formData.append('filename', name);
                formData.append('type', sub.type || 'file');
                formData.append('url', sub.url || '');
                formData.append('update_days', sub.update_days || '');
                formData.append('update_hour', sub.update_hour || '');
                formData.append('order', self.getOverwriteOrder(name));
                formData.append('param', sub.param || '');
                formData.append('config', self.parseOverwriteConfigValue(sub.config).join('\n'));
                formData.append('enable', newEnable);

                switchInput.dataset.busy = '1';
                switchInput.disabled = true;

                var fail = function(message) {
                    switchInput.dataset.busy = '0';
                    switchInput.disabled = false;
                    switchInput.checked = !switchInput.checked;
                    statusText.textContent = '<%:Failed to update enable status%>' + (message ? ': ' + message : '');
                    // the backend may have applied part of the change: resync instead of assuming
                    self.loadOverwriteSubInfo();
                    setTimeout(function() {
                        if (statusText && statusText.textContent.indexOf('<%:Failed to update enable status%>') === 0) {
                            statusText.textContent = '<%:Ready%>';
                        }
                    }, 3000);
                };

                ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', {
                    method: 'POST',
                    body: formData,
                    ocAllowInvalid: true,
                    ocPriority: 1
                }).then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); }).then(function(data) {
                    if (ApiCredentialManager.isAuthError(data)) {
                        switchInput.dataset.busy = '0';
                        switchInput.disabled = false;
                        switchInput.checked = !switchInput.checked;
                        return;
                    }
                    if (data.status === 'success') {
                        switchInput.dataset.busy = '0';
                        switchInput.disabled = false;
                        self.overwriteSubInfo[name] = self.overwriteSubInfo[name] || {};
                        self.overwriteSubInfo[name].enable = newEnable;
                        item.classList.toggle('off', newEnable != 1);
                    } else {
                        fail(data.message);
                    }
                }).catch(function() {
                    if (!ApiCredentialManager.isValid()) {
                        switchInput.dataset.busy = '0';
                        switchInput.disabled = false;
                        switchInput.checked = !switchInput.checked;
                        return;
                    }
                    fail();
                });
            };
            switchInput.onclick = function(e) { e.stopPropagation(); };
            switchInput.onmousedown = function(e) { e.stopPropagation(); };
            switchInput.ontouchstart = function(e) { e.stopPropagation(); };
            switchLabel.onclick = function(e) { e.stopPropagation(); };
            switchLabel.onmousedown = function(e) { e.stopPropagation(); };
            switchLabel.ontouchstart = function(e) { e.stopPropagation(); };

            var switchSpan = document.createElement('span');
            switchSpan.className = 'oc-switch-slider';

            switchLabel.appendChild(switchInput);
            switchLabel.appendChild(switchSpan);

            var extra = document.createElement('div');
            extra.className = 'overwrite-item-extra';
            extra.appendChild(switchLabel);
            itemParts.line.appendChild(extra);

            var actions = document.createElement('div');
            actions.className = 'overwrite-item-actions';
            itemParts.meta.appendChild(actions);

            if (sub.type === 'http') {
                var refresh = ocIconButton('update', '<%:Refresh Subscription%>', function(e) {
                    e.stopPropagation();
                    var statusText = document.getElementById('config-editor-status-text');
                    var previousStatus = statusText ? statusText.textContent : '';
                    if (statusText) {
                        statusText.textContent = '<%:Refreshing subscription...%>';
                    }
                    refresh.disabled = true;
                    var formData = new FormData();
                    formData.append('filename', name);
                    formData.append('type', sub.type || 'http');
                    formData.append('url', sub.url || '');
                    formData.append('update_days', sub.update_days || '');
                    formData.append('update_hour', sub.update_hour || '');
                    formData.append('order', (typeof sub.order !== 'undefined' && sub.order !== null && sub.order !== '') ? sub.order : idx);
                    formData.append('param', sub.param || '');
                    formData.append('config', self.parseOverwriteConfigValue(sub.config).join('\n'));
                    formData.append('enable', typeof sub.enable !== 'undefined' ? sub.enable : 1);
                    formData.append('refresh', '1');
                    ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', {
                        method: 'POST',
                        body: formData,
                        ocAllowInvalid: true,
                        ocPriority: 1
                    }).then(function(r) {
                        if (!r.ok) throw new Error('HTTP ' + r.status);
                        return r.json();
                    }).then(function(data){
                        refresh.disabled = false;
                        if (ApiCredentialManager.isAuthError(data)) {
                            if (statusText) statusText.textContent = previousStatus;
                            return;
                        }
                        if (statusText) {
                            if (data.status === 'success') {
                                statusText.textContent = '<%:Subscription refreshed successfully%>';
                            } else {
                                statusText.textContent = '<%:Subscription refresh failed%>: ' + (data.message || '');
                            }
                        }
                        if (data.status === 'success' && self.isOverwriteFileActive(name, file.path)) {
                            self.refreshActiveContent({ force: true, quiet: true, keepDraft: true });
                        }
                        setTimeout(function(){
                            if (statusText && (statusText.textContent.startsWith('<%:Subscription refreshed successfully%>') || statusText.textContent.startsWith('<%:Subscription refresh failed%>'))) {
                                statusText.textContent = '<%:Ready%>';
                            }
                        }, 2000);
                    }).catch(function(){
                        refresh.disabled = false;
                        if (statusText) {
                            if (!ApiCredentialManager.isValid()) {
                                statusText.textContent = previousStatus;
                                return;
                            }
                            statusText.textContent = '<%:Subscription refresh failed%>';
                        }
                        setTimeout(function(){
                            if (statusText && statusText.textContent.startsWith('<%:Subscription refresh failed%>')) {
                                statusText.textContent = '<%:Ready%>';
                            }
                        }, 2000);
                    });
                });
                actions.appendChild(refresh);
            }

            var copyBtn = ocIconButton('copy', '<%:Copy Module%>', function(e) {
                e.stopPropagation();
                self.duplicateOverwriteModule(name, copyBtn);
            });
            actions.appendChild(copyBtn);

            var gear = ocIconButton('gear', '<%:Edit Module Info%>', function(e) {
                e.stopPropagation();
                ConfigEditor.showOverwriteSubmodel(name, sub, file.path);
            });
            actions.appendChild(gear);

            var del = ocIconButton('trash', '<%:Delete%>', function(e) {
                e.stopPropagation();
                ocConfirm({
                    title: '<%:Delete module%>',
                    body: '<%:Are you sure you want to delete this module and its subscription info?%> <%:This cannot be undone%>',
                    buttons: [
                        { label: '<%:Cancel%>', value: null },
                        { label: '<%:OK%>', value: 'delete', kind: 'danger' }
                    ]
                }).then(function(choice) {
                    if (choice !== 'delete') {
                        return;
                    }
                    ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/delete_overwrite_file', {
                        method: 'POST',
                        body: new URLSearchParams({ filename: name }),
                        ocAllowInvalid: true,
                        ocPriority: 1
                    })
                    .then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
                    .then(function(data) {
                        if (ApiCredentialManager.isAuthError(data)) return;
                        if (data.status === 'success') {
                            var deletedPath = file.path;
                            var wasActive = self.currentConfigFile === deletedPath;
                            return self.loadOverwriteFiles().then(function() {
                                var remaining = self.overwriteFiles.filter(function(f) {
                                    return f.path !== deletedPath && self.getOverwriteFileName(f) !== name;
                                });
                                if (wasActive) {
                                    var customPath = '/etc/openclash/custom/openclash_custom_overwrite.sh';
                                    var modules = remaining.filter(function(f) { return f.path !== customPath; });
                                    var nextFile = modules.length ? modules[Math.min(idx, modules.length - 1)] : null;
                                    var nextPath = nextFile ? nextFile.path : customPath;
                                    self.currentConfigFile = nextPath;
                                    self.loadConfigContent({ force: true });
                                    var configNameElement = document.getElementById('config-file-name');
                                    if (configNameElement) {
                                        configNameElement.textContent = self.formatDisplayName(nextPath);
                                    }
                                }
                                self.renderOverwriteCards();
                                self.updateOverwriteActiveState();
                            });
                        } else if (statusText) {
                            statusText.textContent = '<%:Delete failed%>: ' + (data.message || '');
                        }
                    })
                    .catch(function() {
                        if (!ApiCredentialManager.isValid()) return;
                        if (statusText) statusText.textContent = '<%:Delete failed%>';
                    });
                });
            });
            actions.appendChild(del);

            var touchPrimary = window.matchMedia && window.matchMedia('(hover: none)').matches;

            if (registered) {
                var grip = document.createElement('span');
                grip.className = 'overwrite-item-grip';
                grip.innerHTML = '<svg viewBox="0 0 24 24" width="14" height="14" fill="currentColor"><circle cx="9" cy="6" r="1.5"/><circle cx="15" cy="6" r="1.5"/><circle cx="9" cy="12" r="1.5"/><circle cx="15" cy="12" r="1.5"/><circle cx="9" cy="18" r="1.5"/><circle cx="15" cy="18" r="1.5"/></svg>';
                item.appendChild(grip);
                item.addEventListener('mousedown', function(e) {
                    if (e.button !== 0) return;
                    if (touchPrimary && !(e.target.closest && e.target.closest('.overwrite-item-grip'))) return;
                    if (e.target.closest && e.target.closest('.overwrite-item-actions, .oc-switch')) return;
                    self.beginOverwriteMouseDrag(item, e);
                });
            }

            item.onclick = function(e) {
                selectFile(file.path);
            };

            item.addEventListener('contextmenu', function(e) {
                if (self.overwriteDrag.startTouch || self.overwriteDrag.isTouchDragging) e.preventDefault();
            });
            item.addEventListener('touchstart', function(e) {
                if (!registered) return;
                if (e.touches.length !== 1) return;

                var target = e.target;
                var isButton = target.closest('.overwrite-item-actions, .oc-switch');
                if (isButton) return;

                self.beginOverwriteTouchDrag(item, e.touches[0]);
            });

            item.addEventListener('touchmove', function(e) {
                if (e.touches.length !== 1 || !self.overwriteDrag.startTouch) return;
                if (self.overwriteDrag.touchDraggingItem !== item) return;

                if (!self.overwriteDrag.touchDraggingMoved) {
                    var dx = Math.abs(e.touches[0].clientX - self.overwriteDrag.startTouch.clientX);
                    var dy = Math.abs(e.touches[0].clientY - self.overwriteDrag.startTouch.clientY);
                    if (dx > 12 || dy > 12) {
                        self.overwriteDrag.touchDraggingMoved = true;
                        if (self.overwriteDrag.touchTimer) {
                            clearTimeout(self.overwriteDrag.touchTimer);
                            self.overwriteDrag.touchTimer = null;
                        }
                    }
                }
            });

            list.appendChild(item);
            itemCount++;
        });

        if (self.isOverwrite) {
            self.overwriteSidePanel.classList.remove('oc-hidden');
        } else {
            self.overwriteSidePanel.classList.add('oc-hidden');
        }

        var count = document.getElementById('overwrite-side-count');
        if (count) count.textContent = itemCount;
        if (list.scrollTop !== previousScrollTop) list.scrollTop = previousScrollTop;
    },

    getOverwriteFileName: function(file) {
        if (!file) return '';
        return file.name || (file.path ? file.path.split('/').pop() : '');
    },

    getOverwriteOrder: function(name) {
        var sub = this.overwriteSubInfo[name];
        // files without a uci section are not executed by the core: keep them at the end
        if (!sub) return 9999;
        var order = parseInt(sub.order, 10);
        return isNaN(order) ? 0 : order;
    },

    getNextOverwriteOrder: function() {
        var self = this;
        var maxOrder = 0;
        this.overwriteFiles.forEach(function(file) {
            var name = self.getOverwriteFileName(file);
            if (!name || name === OC_CUSTOM_OVERWRITE) return;
            if (!self.overwriteSubInfo[name]) return;
            var order = self.getOverwriteOrder(name);
            if (order > maxOrder && order < 9999) maxOrder = order;
        });
        return maxOrder + 1;
    },

    // "_copy", then "_copy2"... so repeated copies never collide with an existing module.
    getOverwriteCopyName: function(name) {
        var self = this;
        var taken = {};
        this.overwriteFiles.forEach(function(file) {
            taken[self.getOverwriteFileName(file)] = true;
        });
        var extMatch = name.match(/(\.[A-Za-z0-9]+)$/);
        var ext = extMatch ? extMatch[1] : '';
        var stem = (ext ? name.slice(0, -ext.length) : name).replace(/_copy\d*$/, '');
        var candidate = stem + '_copy' + ext;
        for (var n = 2; taken[candidate]; n++) {
            candidate = stem + '_copy' + n + ext;
        }
        return candidate;
    },

    duplicateOverwriteModule: function(name, btn) {
        var self = this;
        var statusText = document.getElementById('config-editor-status-text');
        var newName = this.getOverwriteCopyName(name);
        var formData = new FormData();
        formData.append('filename', name);
        formData.append('new_name', newName);
        if (btn) btn.disabled = true;
        ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/duplicate_overwrite_module', {
            method: 'POST',
            body: formData,
            ocAllowInvalid: true,
            ocPriority: 1
        }).then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); }).then(function(data) {
            if (btn) btn.disabled = false;
            if (ApiCredentialManager.isAuthError(data)) return;
            if (data.status !== 'success') {
                if (statusText) statusText.textContent = '<%:Copy failed%>: ' + (data.message || '');
                return;
            }
            if (btn) ocShowCopySuccess(btn);
            self.currentConfigFile = '/etc/openclash/overwrite/' + newName;
            self.loadOverwriteFiles();
            self.loadConfigContent({ force: true });
            var configNameElement = document.getElementById('config-file-name');
            if (configNameElement) {
                configNameElement.textContent = self.formatDisplayName(self.currentConfigFile);
            }
        }).catch(function() {
            if (btn) btn.disabled = false;
            if (!ApiCredentialManager.isValid()) return;
            if (statusText) statusText.textContent = '<%:Copy failed%>';
        });
    },

    getOverwriteList: function() {
        return document.getElementById('overwrite-side-list');
    },

    getOverwriteModuleItems: function() {
        var list = this.getOverwriteList();
        if (!list) return [];
        return Array.prototype.slice.call(list.querySelectorAll('.overwrite-item')).filter(function(item) {
            return !!(item.dataset && typeof item.dataset.index !== 'undefined' && item.dataset.index !== 'custom');
        });
    },

    computeOverwriteDropIndex: function(clientY) {
        var items = this.getOverwriteModuleItems();
        for (var i = 0; i < items.length; i++) {
            var rect = items[i].getBoundingClientRect();
            if (clientY < rect.top + rect.height / 2) return i;
        }
        return items.length;
    },

    clearOverwriteDropIndicator: function() {
        var list = this.getOverwriteList();
        this.overwriteDrag.insertIndex = null;
        if (!list) return;
        Array.prototype.slice.call(list.querySelectorAll('.overwrite-drag-line')).forEach(function(line) {
            if (line.parentNode) line.parentNode.removeChild(line);
        });
    },

    updateOverwriteDropIndicator: function(insertIndex) {
        var list = this.getOverwriteList();
        if (!list || insertIndex === null || insertIndex === undefined) return;

        var items = this.getOverwriteModuleItems();
        if (insertIndex < 0) insertIndex = 0;
        if (insertIndex > items.length) insertIndex = items.length;

        var line = list.querySelector('.overwrite-drag-line');
        if (!line) {
            line = document.createElement('div');
            line.className = 'overwrite-drag-line';
            list.appendChild(line);
        }

        var listRect = list.getBoundingClientRect();
        var listStyle = window.getComputedStyle(list);
        var gapSize = parseFloat(listStyle.rowGap || listStyle.gap);
        if (isNaN(gapSize) || gapSize <= 0) {
            gapSize = 6;
        }

        var prevBottom = null;
        var nextTop = null;
        if (insertIndex > 0) {
            prevBottom = items[insertIndex - 1].getBoundingClientRect().bottom;
        }
        if (insertIndex < items.length) {
            nextTop = items[insertIndex].getBoundingClientRect().top;
        }

        var center;
        if (prevBottom !== null && nextTop !== null) {
            center = (prevBottom + nextTop) / 2;
        } else if (prevBottom !== null) {
            center = prevBottom + gapSize / 2;
        } else if (nextTop !== null) {
            center = nextTop - gapSize / 2;
        } else {
            center = listRect.top + parseFloat(listStyle.paddingTop || 6);
        }

        var top = center - listRect.top + list.scrollTop;
        line.style.top = Math.round(top - 1) + 'px';
        line.style.width = Math.max(0, list.clientWidth - 8) + 'px';

        this.overwriteDrag.insertIndex = insertIndex;
    },

    // Timer driven so the list keeps scrolling while the pointer rests near an edge.
    overwriteScrollTick: function() {
        var list = this.getOverwriteList();
        var y = this.overwriteDrag.dragLastY;
        if (!list || y === null || y === undefined || !this.overwriteDrag.dragging) return;
        var rect = list.getBoundingClientRect();
        var zone = 48;
        var before = list.scrollTop;
        if (y - rect.top < zone) list.scrollTop -= 12;
        else if (rect.bottom - y < zone) list.scrollTop += 12;
        if (list.scrollTop !== before) this.updateOverwriteDropIndicator(this.computeOverwriteDropIndex(y));
    },

    startOverwriteAutoScroll: function() {
        var self = this;
        if (this.overwriteDrag.scrollTimer) return;
        this.overwriteDrag.scrollTimer = setInterval(function() { self.overwriteScrollTick(); }, 50);
    },

    bindOverwriteListEvents: function() {
        var self = this;
        var list = this.getOverwriteList();
        if (!list || list.dataset.dragBound === '1') return;
        list.dataset.dragBound = '1';

        list.addEventListener('touchmove', function(e) {
            if (!self.overwriteDrag.isTouchDragging || e.touches.length !== 1) return;
            var touch = e.touches[0];
            self.overwriteDrag.dragLastY = touch.clientY;
            self.updateOverwriteDropIndicator(self.computeOverwriteDropIndex(touch.clientY));
            e.preventDefault();
        }, { passive: false });

        list.addEventListener('touchend', function(e) {
            if (!self.overwriteDrag.isTouchDragging) return;
            var from = parseInt(self.overwriteDrag.startIndex, 10);
            var to = self.overwriteDrag.insertIndex;
            if ((to === null || to === undefined) && e.changedTouches && e.changedTouches[0]) {
                to = self.computeOverwriteDropIndex(e.changedTouches[0].clientY);
            }
            var moved = self.overwriteDrag.touchDraggingMoved;
            self.finishOverwriteDrag();
            if (to !== null && to !== undefined) {
                self.applyOverwriteReorder(from, to);
            }
            if (moved) e.preventDefault();
        });

        list.addEventListener('touchcancel', function() {
            if (!self.overwriteDrag.isTouchDragging) return;
            self.finishOverwriteDrag();
        });
    },

    beginOverwriteTouchDrag: function(item, touch) {
        var self = this;
        this.finishOverwriteDrag();

        this.overwriteDrag.touchDraggingItem = item;
        this.overwriteDrag.startTouch = { clientX: touch.clientX, clientY: touch.clientY };

        this.overwriteDrag.touchTimer = setTimeout(function() {
            if (!self.overwriteDrag.touchDraggingMoved && self.overwriteDrag.touchDraggingItem === item) {
                self.overwriteDrag.isTouchDragging = true;
                self.overwriteDrag.dragging = item;
                self.overwriteDrag.startIndex = parseInt(item.dataset.index, 10);
                self.overwriteDrag.dragLastY = self.overwriteDrag.startTouch.clientY;
                item.classList.add('dragging');
                self.startOverwriteAutoScroll();
                if (navigator.vibrate) navigator.vibrate(50);
            }
        }, 500);
    },

    beginOverwriteMouseDrag: function(item, e) {
        var self = this;
        this.finishOverwriteDrag();
        this.overwriteDrag.mouseDraggingItem = item;
        this.overwriteDrag.mouseStart = { clientX: e.clientX, clientY: e.clientY };
        this.overwriteDrag.mouseStartIndex = parseInt(item.dataset.index, 10);
        this.overwriteDrag.mouseMoved = false;

        var onMove = function(me) {
            if (!self.overwriteDrag.mouseDraggingItem) return;
            if (!self.overwriteDrag.mouseMoved) {
                if (Math.abs(me.clientX - self.overwriteDrag.mouseStart.clientX) < 6 &&
                    Math.abs(me.clientY - self.overwriteDrag.mouseStart.clientY) < 6) return;
                self.overwriteDrag.mouseMoved = true;
                self.overwriteDrag.dragging = item;
                self.overwriteDrag.startIndex = self.overwriteDrag.mouseStartIndex;
                item.classList.add('dragging');
                self.startOverwriteAutoScroll();
            }
            me.preventDefault();
            self.overwriteDrag.dragLastY = me.clientY;
            self.updateOverwriteDropIndicator(self.computeOverwriteDropIndex(me.clientY));
        };
        var onUp = function() {
            document.removeEventListener('mousemove', onMove);
            document.removeEventListener('mouseup', onUp);
            var from = self.overwriteDrag.startIndex;
            var to = self.overwriteDrag.insertIndex;
            var moved = self.overwriteDrag.mouseMoved;
            self.finishOverwriteDrag();
            if (moved && from !== null && to !== null && to !== undefined) {
                self.applyOverwriteReorder(from, to);
            }
        };
        document.addEventListener('mousemove', onMove);
        document.addEventListener('mouseup', onUp);
    },

    finishOverwriteDrag: function() {
        if (this.overwriteDrag.touchTimer) {
            clearTimeout(this.overwriteDrag.touchTimer);
            this.overwriteDrag.touchTimer = null;
        }
        if (this.overwriteDrag.scrollTimer) {
            clearInterval(this.overwriteDrag.scrollTimer);
            this.overwriteDrag.scrollTimer = null;
        }
        this.overwriteDrag.dragLastY = null;
        if (this.overwriteDrag.dragging && this.overwriteDrag.dragging.classList) {
            this.overwriteDrag.dragging.classList.remove('dragging');
        }
        this.overwriteDrag.dragging = null;
        this.overwriteDrag.startIndex = null;
        this.overwriteDrag.isTouchDragging = false;
        this.overwriteDrag.touchDraggingMoved = false;
        this.overwriteDrag.touchDraggingItem = null;
        this.overwriteDrag.startTouch = null;
        this.overwriteDrag.mouseDraggingItem = null;
        this.overwriteDrag.mouseStart = null;
        this.overwriteDrag.mouseStartIndex = null;
        this.overwriteDrag.mouseMoved = false;
        this.clearOverwriteDropIndicator();
    },

    applyOverwriteReorder: function(from, to) {
        if (isNaN(from) || to === null || to === undefined || to === from || to === from + 1) return;

        var modules = this.overwriteFiles.filter(function(file) {
            var name = file.name || (file.path ? file.path.split('/').pop() : '');
            return name !== OC_CUSTOM_OVERWRITE;
        });
        if (from < 0 || from >= modules.length) return;

        var moved = modules.splice(from, 1)[0];
        modules.splice(to > from ? to - 1 : to, 0, moved);

        var customEntries = this.overwriteFiles.filter(function(file) {
            var name = file.name || (file.path ? file.path.split('/').pop() : '');
            return name === OC_CUSTOM_OVERWRITE;
        });
        this.overwriteFiles = customEntries.concat(modules);
        this.renderOverwriteCards();
        this.saveOverwriteSort();
    },

    saveOverwriteSort: function() {
        var self = this;
        var statusText = document.getElementById('config-editor-status-text');
        var pending = [];
        var position = 0;

        this.overwriteFiles.forEach(function(file) {
            var name = self.getOverwriteFileName(file);
            if (!name || name === OC_CUSTOM_OVERWRITE) return;
            var sub = self.overwriteSubInfo[name];
            if (!sub) return;
            position++;
            if (self.getOverwriteOrder(name) === position) return;
            pending.push({ name: name, sub: sub, order: position });
        });

        if (!pending.length) return;

        var previousStatus = statusText ? statusText.textContent : '';
        if (statusText) statusText.textContent = '<%:Saving...%>';

        var failed = false;
        var authFailed = false;
        var chain = Promise.resolve();
        pending.forEach(function(item) {
            chain = chain.then(function() {
                if (authFailed) return undefined;
                var formData = new FormData();
                formData.append('filename', item.name);
                formData.append('type', item.sub.type || 'file');
                formData.append('url', item.sub.url || '');
                formData.append('update_days', item.sub.update_days || '');
                formData.append('update_hour', item.sub.update_hour || '');
                formData.append('param', item.sub.param || '');
                formData.append('config', self.parseOverwriteConfigValue(item.sub.config).join('\n'));
                formData.append('order', item.order);
                formData.append('enable', parseInt(item.sub.enable, 10) === 1 ? '1' : '0');
                return ApiCredentialManager.fetch('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', {
                    method: 'POST',
                    body: formData,
                    ocAllowInvalid: true,
                    ocPriority: 1
                }).then(function(r) { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); }).then(function(data) {
                    if (ApiCredentialManager.isAuthError(data)) authFailed = true;
                    else if (!data || data.status !== 'success') failed = true;
                }).catch(function() {
                    if (!ApiCredentialManager.isValid()) authFailed = true;
                    else failed = true;
                });
            });
        });

        chain.then(function() {
            if (authFailed) {
                if (statusText) statusText.textContent = previousStatus;
                return;
            }
            if (!failed) {
                pending.forEach(function(item) {
                    if (self.overwriteSubInfo[item.name]) {
                        self.overwriteSubInfo[item.name].order = item.order;
                    }
                });
            }
            if (statusText) statusText.textContent = failed ? '<%:Save failed%>' : '<%:Saved successfully%>';
            setTimeout(function() {
                if (statusText && (statusText.textContent === '<%:Save failed%>' || statusText.textContent === '<%:Saved successfully%>')) {
                    statusText.textContent = '<%:Ready%>';
                }
            }, 2000);
            if (failed) self.loadOverwriteSubInfo();
        });
    },

    getOverwriteConfigFiles: function() {
        var rawList = [];
        if (window.configFiles && Array.isArray(window.configFiles)) {
            rawList = window.configFiles;
        } else if (window.ConfigFileManager && Array.isArray(window.ConfigFileManager.configList)) {
            rawList = window.ConfigFileManager.configList;
        }

        return rawList.map(function(file) {
            if (typeof file === 'string') {
                return {
                    name: file,
                    path: file
                };
            }
            return {
                name: file.name || file.filename || file.path || '',
                path: file.path || file.filepath || file.name || ''
            };
        }).filter(function(file) {
            return !!file.path;
        });
    },

    parseOverwriteConfigValue: function(value) {
        if (!value) return [];
        if (Array.isArray(value)) {
            return value.filter(function(item) { return !!item; });
        }
        return String(value).split(/[\r\n,;]+/).map(function(item) {
            return item.trim();
        }).filter(function(item) {
            return !!item;
        });
    },

    escapeOverwriteHtml: function(value) {
        return ocEscapeHtml(value);
    },

    renderOverwriteConfigDropdown: function(configValue, dropdownId) {
        var self = this;
        var files = this.getOverwriteConfigFiles();
        var selected = this.parseOverwriteConfigValue(configValue);
        var selectedMap = {};
        selected.forEach(function(item) {
            selectedMap[item] = true;
        });

        if (!selected.length) {
            selectedMap['all'] = true;
        }

        var allChecked = !!selectedMap['all'];

        var known = {};
        files.forEach(function(file) {
            known[file.path] = true;
            known[file.name] = true;
        });
        // saved values must survive even when the config file list is unavailable
        var orphans = selected.filter(function(item) {
            return item !== 'all' && !known[item];
        });

        var allOptionHtml = `
            <label class="overwrite-config-option${allChecked ? ' selected' : ''}" data-path="all" data-all-option="1">
                <span class="overwrite-config-option-left">
                    <input type="checkbox" value="all"${allChecked ? ' checked' : ''}>
                    <span class="overwrite-config-option-name" title="${'<%:Use For All Config File%>'}">${'<%:Use For All Config File%>'}</span>
                </span>
                <span class="overwrite-config-option-state">${allChecked ? '✓' : ''}</span>
            </label>
        `;

        var fileOptionsHtml = files.map(function(file) {
            var checked = (!allChecked && (selectedMap[file.path] || selectedMap[file.name])) ? ' checked' : '';
            var disabled = allChecked;
            return `
                <label class="overwrite-config-option${checked ? ' selected' : ''}${disabled ? ' disabled-by-all' : ''}" data-path="${self.escapeOverwriteHtml(file.path)}">
                    <span class="overwrite-config-option-left">
                        <input type="checkbox" value="${self.escapeOverwriteHtml(file.path)}"${checked}${disabled ? ' disabled' : ''}>
                        <span class="overwrite-config-option-name" title="${self.escapeOverwriteHtml(file.name)}">${self.escapeOverwriteHtml(file.name)}</span>
                    </span>
                    <span class="overwrite-config-option-state">${checked ? '✓' : ''}</span>
                </label>
            `;
        }).join('');

        var orphanOptionsHtml = orphans.map(function(value) {
            var checked = allChecked ? '' : ' checked';
            var disabled = allChecked;
            var label = String(value).split('/').pop() || String(value);
            return `
                <label class="overwrite-config-option${checked ? ' selected' : ''}${disabled ? ' disabled-by-all' : ''}" data-path="${self.escapeOverwriteHtml(value)}">
                    <span class="overwrite-config-option-left">
                        <input type="checkbox" value="${self.escapeOverwriteHtml(value)}"${checked}${disabled ? ' disabled' : ''}>
                        <span class="overwrite-config-option-name" title="${self.escapeOverwriteHtml(value)}">${self.escapeOverwriteHtml(label)}</span>
                    </span>
                    <span class="overwrite-config-option-state">${checked ? '✓' : ''}</span>
                </label>
            `;
        }).join('');

        var emptyHtml = (!fileOptionsHtml && !orphanOptionsHtml) ? '<div class="overwrite-config-option"><span class="overwrite-config-option-name"><%:No config files found%></span></div>' : '';
        var optionsHtml = allOptionHtml + fileOptionsHtml + orphanOptionsHtml + emptyHtml;

        return `
            <div class="overwrite-config-dropdown form-select-wrapper" id="${dropdownId}">
                <button type="button" class="overwrite-config-dropdown-btn form-select">
                    <span class="overwrite-config-dropdown-text">${'<%:Use For All Config File%>'}</span>
                    <span class="overwrite-config-dropdown-arrow"></span>
                </button>
                <div class="overwrite-config-dropdown-panel">
                    ${optionsHtml}
                </div>
            </div>
        `;
    },

    updateOverwriteConfigDropdownLabel: function(dropdown) {
        if (!dropdown) return;
        var textEl = dropdown.querySelector('.overwrite-config-dropdown-text');
        if (!textEl) return;
        var checked = dropdown.querySelectorAll('.overwrite-config-option input[type="checkbox"]:checked');
        if (!checked.length) {
            textEl.textContent = '<%:Use For All Config File%>';
            return;
        }
        if (checked.length === 1) {
            var oneName = checked[0].closest('.overwrite-config-option').querySelector('.overwrite-config-option-name');
            textEl.textContent = oneName ? oneName.textContent : '<%:1 file selected%>';
            return;
        }
        textEl.textContent = checked.length + ' <%:files selected%>';
    },

    bindOverwriteConfigDropdown: function(container) {
        if (!container || container.dataset.inited === '1') return;
        container.dataset.inited = '1';

        var self = this;
        var btn = container.querySelector('.overwrite-config-dropdown-btn');
        var panel = container.querySelector('.overwrite-config-dropdown-panel');

        function syncAllExclusiveState() {
            var allInput = container.querySelector('.overwrite-config-option input[type="checkbox"][value="all"]');
            var allOption = allInput ? allInput.closest('.overwrite-config-option') : null;
            var allState = allOption ? allOption.querySelector('.overwrite-config-option-state') : null;
            var allSelected = !!(allInput && allInput.checked);

            if (allOption) {
                allOption.classList.toggle('selected', allSelected);
            }
            if (allState) {
                allState.textContent = allSelected ? '✓' : '';
            }

            container.querySelectorAll('.overwrite-config-option input[type="checkbox"]').forEach(function(input) {
                if (input.value === 'all') return;
                var option = input.closest('.overwrite-config-option');
                var state = option ? option.querySelector('.overwrite-config-option-state') : null;
                if (allSelected) {
                    input.checked = false;
                }
                input.disabled = allSelected;
                if (option) {
                    option.classList.toggle('selected', input.checked);
                    option.classList.toggle('disabled-by-all', allSelected);
                    option.setAttribute('aria-disabled', allSelected ? 'true' : 'false');
                }
                if (state) {
                    state.textContent = input.checked ? '✓' : '';
                }
            });
        }

        this.updateOverwriteConfigDropdownLabel(container);
        syncAllExclusiveState();
        this.updateOverwriteConfigDropdownLabel(container);

        if (btn && !btn.disabled) {
            btn.addEventListener('click', function(e) {
                e.stopPropagation();
                container.classList.toggle('open');
            });
        }

        container.querySelectorAll('.overwrite-config-option input[type="checkbox"]').forEach(function(input) {
            input.addEventListener('change', function() {
                if (container.dataset.applying !== '1') {
                    container.dataset.touched = '1';
                }
                if (input.value === 'all') {
                    syncAllExclusiveState();
                } else if (input.checked) {
                    var allInput = container.querySelector('.overwrite-config-option input[type="checkbox"][value="all"]');
                    if (allInput) {
                        allInput.checked = false;
                    }
                    syncAllExclusiveState();
                }

                var option = input.closest('.overwrite-config-option');
                var state = option ? option.querySelector('.overwrite-config-option-state') : null;
                if (option) {
                    option.classList.toggle('selected', input.checked);
                }
                if (state) {
                    state.textContent = input.checked ? '✓' : '';
                }
                self.updateOverwriteConfigDropdownLabel(container);
            });
        });

        if (panel) {
            panel.addEventListener('click', function(e) {
                e.stopPropagation();
            });
        }

        document.addEventListener('click', function(e) {
            if (!container.contains(e.target)) {
                container.classList.remove('open');
            }
        });
    },

    addOverwriteParamRow: function(container, name, value) {
        ocKeyValueRow(container, {
            rowClass: 'overwrite-param-row',
            keyPlaceholder: 'Key',
            valuePlaceholder: 'Value',
            key: name,
            value: value
        });
    },

    buildOverwriteParamRows: function(container, paramStr) {
        if (!paramStr) return;
        var pairs = paramStr.split(';');
        for (var i = 0; i < pairs.length; i++) {
            var pair = pairs[i].trim();
            if (pair) {
                var eqIdx = pair.indexOf('=');
                var name = eqIdx > 0 ? pair.substring(0, eqIdx).trim() : pair;
                var value = eqIdx > 0 ? pair.substring(eqIdx + 1).trim() : '';
                this.addOverwriteParamRow(container, name, value);
            }
        }
    },

    collectOverwriteParams: function(container) {
        var rows = container.querySelectorAll('.overwrite-param-row');
        var params = [];
        for (var i = 0; i < rows.length; i++) {
            var inputs = rows[i].querySelectorAll('input');
            var name = inputs[0].value.trim();
            var value = inputs[1].value.trim();
            if (name) {
                params.push(name + '=' + value);
            }
        }
        return params.join(';');
    },

    // Mirrors is_safe_filename() on the backend: every name the filesystem accepts stays
    // usable; leading dots are rejected because the module list hides them.
    isValidOverwriteModuleName: function(name) {
        if (!name || name.charAt(0) === '.') return false;
        if (name === OC_CUSTOM_OVERWRITE) return false;
        if (name.indexOf('/') !== -1) return false;
        if (/[\u0000-\u001f\u007f]/.test(name)) return false;
        var bytes = (typeof TextEncoder !== 'undefined') ? new TextEncoder().encode(name).length : name.length;
        return bytes <= 255;
    },

    // Weekday names and a 0/00 minute (or a leading 0 second) are tolerated; ranges,
    // lists and steps stay unsupported because the form stores a single whole hour.
    parseOverwriteMetaCron: function(value) {
        var lower = value.toLowerCase();
        if (lower === 'off') return { days: 'off', hour: 'off' };
        var dayNames = { sun: '0', mon: '1', tue: '2', wed: '3', thu: '4', fri: '5', sat: '6' };
        var tokens = value.split(/\s+/);
        var days;
        var hour;
        if (tokens.length === 6) {
            if (tokens[0] !== '0' || !/^0{1,2}$/.test(tokens[1]) || tokens[3] !== '*' || tokens[4] !== '*') return null;
            hour = tokens[2];
            days = tokens[5];
        } else if (tokens.length === 5) {
            if (!/^0{1,2}$/.test(tokens[0]) || tokens[2] !== '*' || tokens[3] !== '*') return null;
            hour = tokens[1];
            days = tokens[4];
        } else if (tokens.length === 2) {
            days = tokens[0];
            hour = tokens[1];
        } else {
            return null;
        }
        var dayWord = days.toLowerCase();
        if (/^[a-z]+$/.test(dayWord) && dayNames[dayWord.slice(0, 3)] !== undefined) {
            days = dayNames[dayWord.slice(0, 3)];
        }
        if (days === '7') days = '0';
        if (days !== '*' && !/^[0-6]$/.test(days)) return null;
        if (!/^\d{1,2}$/.test(hour) || parseInt(hour, 10) > 23) return null;
        return { days: days, hour: String(parseInt(hour, 10)) };
    },

    // "#!KEY = value" comment lines carry module info for the add dialog only;
    // the runtime parser skips every comment line, so they never change module behavior.
    parseOverwriteModuleMeta: function(text) {
        var meta = { name: '', desc: '', config: [], cron: null, env: [] };
        if (!text) return meta;
        var self = this;
        var envSeen = {};
        var lines = String(text).replace(/^\uFEFF/, '').split(/\r?\n/);
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].match(/^\s*#!\s*([A-Za-z][A-Za-z0-9_]*)\s*[=:]\s*(.*)$/);
            if (!m) continue;
            var key = m[1].toUpperCase();
            var value = m[2].replace(/\s+$/, '');
            if (key === 'NAME' && !meta.name) {
                var name = value.trim();
                if (self.isValidOverwriteModuleName(name)) meta.name = name;
            } else if (key === 'DESC' && !meta.desc) {
                var desc = value.trim();
                if (desc) meta.desc = desc.slice(0, 200);
            } else if (key === 'CONFIG' && !meta.config.length) {
                value.split(',').forEach(function(raw) {
                    var item = raw.trim();
                    if (!item || meta.config.indexOf(item) !== -1) return;
                    if (item === 'all') {
                        meta.config = ['all'];
                        return;
                    }
                    if (meta.config[0] !== 'all') meta.config.push(item);
                });
            } else if (key === 'CRON' && !meta.cron) {
                var cron = self.parseOverwriteMetaCron(value.trim());
                if (cron) meta.cron = cron;
            } else if (key === 'ENV') {
                value.split(';').forEach(function(raw) {
                    var pair = raw.trim();
                    if (!pair) return;
                    var eq = pair.indexOf('=');
                    var envName = (eq === -1 ? pair : pair.substring(0, eq)).trim();
                    var envValue = eq === -1 ? '' : pair.substring(eq + 1).trim();
                    if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(envName) || envSeen[envName]) return;
                    envSeen[envName] = true;
                    meta.env.push({ name: envName, value: envValue });
                });
            }
        }
        return meta;
    },

    readOverwriteFileHead: function(file) {
        return new Promise(function(resolve) {
            try {
                var reader = new FileReader();
                reader.onload = function() { resolve(String(reader.result || '')); };
                reader.onerror = function() { resolve(''); };
                reader.readAsText(file.slice(0, 262144));
            } catch (e) {
                resolve('');
            }
        });
    },

    // Comment skeleton for a blank module: section headers match what overwrite_file() parses
    // and every example stays commented so the module does nothing until it is filled in.
    buildOverwriteModuleTemplate: function(name, desc) {
        var lines = ['#!NAME = ' + name];
        if (desc) lines.push('#!DESC = ' + desc);
        return lines.concat([
            '# OpenClash overwrite module: comment lines and blank lines are ignored',
            '# [General]   plugin settings written as KEY=VALUE',
            '# [Overwrite] custom overwrite script lines (ruby_* calls, see openclash_custom_overwrite.sh)',
            '# [YAML]      YAML block merged into the runtime config',
            '',
            '[General]',
            '#LAN_INTERFACE_NAME=br-lan',
            '',
            '[Overwrite]',
            '',
            '[YAML]',
            '#dns:',
            '#  enable: true',
            ''
        ]).join('\n');
    },

    // Two-step wizard: source first, then the module info form.
    setAddWizardStep: function(step) {
        var model = document.getElementById('overwrite-add-model');
        if (!model) return;
        step = step === 'info' ? 'info' : 'source';
        model.dataset.addStep = step;
        var sourceSection = model.querySelector('#overwrite-add-step-source');
        var infoSection = model.querySelector('#overwrite-add-step-info');
        if (sourceSection) sourceSection.classList.toggle('oc-hidden', step !== 'source');
        if (infoSection) infoSection.classList.toggle('oc-hidden', step !== 'info');
        var stepper = model.querySelector('#overwrite-add-stepper');
        if (stepper) {
            Array.prototype.slice.call(stepper.querySelectorAll('.oc-sub-step')).forEach(function(node, idx) {
                var nodeStep = node.dataset.step;
                var done = nodeStep === 'source' && step === 'info';
                node.classList.toggle('active', nodeStep === step);
                node.classList.toggle('done', done);
                var icon = node.querySelector('i');
                if (icon) {
                    icon.classList.toggle('oc-icon-check', done);
                    icon.textContent = done ? '✓' : String(idx + 1);
                }
            });
        }
        var tabSub = model.querySelector('#overwrite-upload-mode-subscribe');
        var updateGroup = model.querySelector('#overwrite-add-update-group');
        if (updateGroup) {
            updateGroup.classList.toggle('oc-hidden', step !== 'info' || !(tabSub && tabSub.classList.contains('active')));
        }
        var nextBtn = model.querySelector('#overwrite-upload-next');
        var backBtn = model.querySelector('#overwrite-upload-back');
        var cancelBtn = model.querySelector('#overwrite-upload-cancel');
        var submitBtn = model.querySelector('#overwrite-upload-submit');
        if (nextBtn) nextBtn.classList.toggle('oc-hidden', step !== 'source');
        if (backBtn) backBtn.classList.toggle('oc-hidden', step !== 'info');
        if (cancelBtn) cancelBtn.classList.toggle('oc-hidden', step !== 'source');
        if (submitBtn) submitBtn.classList.toggle('oc-hidden', step !== 'info');
        this.refreshAddWizard();
    },

    // Derives button and status state from the dialog DOM so the guide can reuse it.
    refreshAddWizard: function() {
        var model = document.getElementById('overwrite-add-model');
        if (!model) return;
        var busy = model.dataset.busy === '1';
        var step = model.dataset.addStep === 'info' ? 'info' : 'source';
        var tabSub = model.querySelector('#overwrite-upload-mode-subscribe');
        var subscribe = !!(tabSub && tabSub.classList.contains('active'));
        var urlInput = model.querySelector('#overwrite-subscribe-url');
        var parsedLinks = subscribe && urlInput ? ocParseOverwriteLinks(urlInput.value) : null;
        // a local module without a file is created from the blank skeleton
        var ready = !subscribe || !!(parsedLinks && parsedLinks.links.length > 0 && parsedLinks.invalid.length === 0);
        var invalidLink = subscribe && urlInput && urlInput.value.trim() && parsedLinks && parsedLinks.invalid.length > 0;
        var nameInput = model.querySelector('#overwrite-add-filename');
        var name = nameInput ? nameInput.value.trim() : '';
        var valid = !!name && name !== OC_CUSTOM_OVERWRITE;
        var nextBtn = model.querySelector('#overwrite-upload-next');
        var submitBtn = model.querySelector('#overwrite-upload-submit');
        if (nextBtn) nextBtn.disabled = busy || !ready;
        if (submitBtn) submitBtn.disabled = busy || !valid;
        var statusText = model.querySelector('#overwrite-upload-status-text');
        if (statusText) {
            statusText.classList.remove('is-error');
            if (model.dataset.notice) {
                statusText.textContent = model.dataset.notice;
                statusText.classList.add('is-error');
            } else if (step === 'source' && invalidLink) {
                statusText.textContent = '<%:Invalid URL format%>';
                statusText.classList.add('is-error');
            } else if (step === 'source') {
                statusText.textContent = subscribe ? '<%:Pick a file or paste a link%>' : '<%:Ready to add module%>';
            } else {
                statusText.textContent = valid ? '<%:Ready to add module%>' : '<%:Please enter a module name%>';
            }
        }
    },

    applyOverwriteEnvMeta: function(container, envList) {
        if (!container || !envList || !envList.length) return 0;
        var existing = {};
        var rows = Array.prototype.slice.call(container.querySelectorAll('.overwrite-param-row'));
        rows.forEach(function(row) {
            var inputs = row.querySelectorAll('input');
            var key = inputs[0] && inputs[0].value.trim();
            if (key) existing[key] = inputs;
        });
        var added = 0;
        envList.forEach(function(item) {
            var inputs = existing[item.name];
            if (inputs) {
                if (!inputs[1].value.trim() && item.value) {
                    inputs[1].value = item.value;
                    added++;
                }
            } else {
                ConfigEditor.addOverwriteParamRow(container, item.name, item.value || '');
                added++;
            }
        });
        return added;
    },

    setOverwriteConfigSelection: function(container, values) {
        var allInput = container.querySelector('.overwrite-config-option input[type="checkbox"][value="all"]');
        var wantAll = values.indexOf('all') !== -1;
        container.dataset.applying = '1';
        if (allInput && allInput.checked !== wantAll) {
            allInput.checked = wantAll;
            allInput.dispatchEvent(new Event('change', { bubbles: true }));
        }
        if (!wantAll) {
            Array.prototype.slice.call(container.querySelectorAll('.overwrite-config-option input[type="checkbox"]')).forEach(function(input) {
                if (input.value === 'all') return;
                var want = values.indexOf(input.value) !== -1;
                if (input.checked !== want) {
                    input.checked = want;
                    input.dispatchEvent(new Event('change', { bubbles: true }));
                }
            });
        }
        delete container.dataset.applying;
    },

    applyOverwriteConfigMeta: function(model, values) {
        var dropdown = model.querySelector('#overwrite-add-config');
        if (!dropdown || dropdown.dataset.touched === '1') return false;
        var resolved = [];
        if (values.indexOf('all') !== -1) {
            resolved = ['all'];
        } else {
            var files = this.getOverwriteConfigFiles();
            values.forEach(function(value) {
                var match = null;
                for (var i = 0; i < files.length; i++) {
                    if (files[i].name === value || files[i].path === value) {
                        match = files[i];
                        break;
                    }
                }
                var path = match ? match.path : (value.indexOf('/') !== -1 ? value : '/etc/openclash/config/' + value);
                if (resolved.indexOf(path) === -1) resolved.push(path);
            });
        }
        if (!resolved.length) return false;
        this.setOverwriteConfigSelection(dropdown, resolved);
        return true;
    },

    applyOverwriteCronMeta: function(model, cron) {
        var daysSel = model.querySelector('#overwrite-add-update-days');
        var hourSel = model.querySelector('#overwrite-add-update-hour');
        if (!daysSel || !hourSel) return false;
        if (daysSel.dataset.touched === '1' || hourSel.dataset.touched === '1') return false;
        daysSel.value = cron.days;
        hourSel.value = cron.hour;
        return daysSel.value === cron.days && hourSel.value === cron.hour;
    },

    // Fills only empty or auto-filled fields: anything typed by hand always wins.
    applyOverwriteMetaBackfill: function(model, meta) {
        if (!model || !meta) return 0;
        var applied = 0;

        if (meta.name) {
            var nameInput = model.querySelector('#overwrite-add-filename');
            if (nameInput && (!nameInput.value.trim() || nameInput.dataset.auto === '1')) {
                nameInput.value = meta.name;
                nameInput.dataset.auto = '1';
                applied++;
            }
        }

        if (meta.desc) {
            var descInput = model.querySelector('#overwrite-add-desc');
            if (descInput && (!descInput.value.trim() || descInput.dataset.auto === '1')) {
                descInput.value = meta.desc;
                descInput.dataset.auto = '1';
                applied++;
            }
        }

        if (meta.config.length && this.applyOverwriteConfigMeta(model, meta.config)) applied++;
        if (meta.cron && this.applyOverwriteCronMeta(model, meta.cron)) applied++;

        if (meta.env.length) {
            var container = model.querySelector('#overwrite-add-param-container');
            if (container && this.applyOverwriteEnvMeta(container, meta.env)) applied++;
        }

        return applied;
    },

    getOverwriteConfigSelection: function(root, dropdownId) {
        var dropdown = root.querySelector('#' + dropdownId);
        if (!dropdown) return [];
        var selected = Array.from(dropdown.querySelectorAll('.overwrite-config-option input[type="checkbox"]:checked')).map(function(input) {
            return input.value;
        }).filter(function(value) {
            return !!value;
        });
        if (selected.indexOf('all') !== -1) {
            return ['all'];
        }
        return selected;
    },

    // Form of the overwrite edit dialog; the add dialog builds its own two step markup.
    renderOverwriteEditForm: function(sub, name) {
        sub = sub || {};
        var isDedicated = sub.dedicated == 1;
        var subscribeConfigDropdown = this.renderOverwriteConfigDropdown(sub.config || '', 'overwrite-subscribe-config-dropdown');
        var descValue = this.escapeOverwriteHtml(sub.desc || '');
        var nameValue = this.escapeOverwriteHtml(name || '');
        var urlValue = this.escapeOverwriteHtml(sub.url || '');

        return `
            <form id="overwrite-upload-form-subscribe" class="subscribe-form">
                ${isDedicated ? `<div class="form-banner" role="note"><svg width="16" height="16" aria-hidden="true"><use href="#oc-icon-alert-circle"/></svg><span>${'<%:Dedicated modules are managed by the subscription; name, type and link cannot be modified%>'}</span></div>` : ''}
                <div class="form-group">
                    <label>${'<%:Module Name%>'}:<span class="guide-tag req">${'<%:Required%>'}</span></label>
                    <input type="text" class="form-input" name="filename" id="overwrite-subscribe-filename" value="${nameValue}" placeholder="${'<%:Please enter a module name%>'}"${isDedicated ? ' disabled' : ''}>
                </div>
                <div class="form-group">
                    <label for="overwrite-subscribe-desc-input">${'<%:Description%>'}:<span class="guide-tag opt">${'<%:Optional%>'}</span></label>
                    <input type="text" class="form-input" name="desc" id="overwrite-subscribe-desc-input" value="${descValue}" placeholder="${'<%:Please enter a description%>'}">
                </div>
                <div class="form-group">
                    <label for="overwrite-subscribe-config">${'<%:Config File%>'}:</label>
                    ${subscribeConfigDropdown}
                </div>
                <div class="form-group">
                    <label>${'<%:Type%>'}:</label>
                    <div class="form-select-wrapper">
                        <select class="form-select" name="type" id="overwrite-subscribe-type"${isDedicated ? ' disabled' : ''}>
                            <option value="file" ${(sub.type === 'file' || !sub.type) ? 'selected' : ''}>file</option>
                            <option value="http" ${sub.type === 'http' ? 'selected' : ''}>http</option>
                        </select>
                    </div>
                </div>
                <div class="form-group" id="overwrite-subscribe-url-group" style="display:${sub.type === 'http' ? 'block' : 'none'};">
                    <label>${'<%:Subscription URL%>'}:<span class="guide-tag req">${'<%:Required%>'}</span></label>
                    <textarea class="form-textarea" name="url" id="overwrite-subscribe-url" rows="4"${isDedicated ? ' disabled' : ''} placeholder="${'<%:One HTTP(S) link per line, e.g. https://example.com/mod#name=Name&ua=Clash%>'}">${urlValue}</textarea>
                    <div class="form-help">${'<%:OpenClash modules are saved as-is. Clash links extract dns/hosts into a #!NAME YAML module; Surge, Stash, Shadowrocket, and Loon modules convert to [YAML]. Optional #name and #ua overrides; invalid content is rejected.%>'}</div>
                </div>
                <div class="form-group" id="overwrite-subscribe-update-group" style="display:${sub.type === 'http' ? 'block' : 'none'};">
                    <label>${'<%:Update Time%>'}:</label>
                    <div class="update-row">
                        <div class="form-select-wrapper">
                            <select class="form-select" name="update_days" id="overwrite-subscribe-update-days">
                                <option value="off" ${sub.update_days==='off'?'selected':''}>${'<%:OFF%>'}</option>
                                <option value="*" ${sub.update_days==='*'?'selected':''}>${'<%:Every Day%>'}</option>
                                <option value="1" ${sub.update_days==='1'?'selected':''}>${'<%:Every Monday%>'}</option>
                                <option value="2" ${sub.update_days==='2'?'selected':''}>${'<%:Every Tuesday%>'}</option>
                                <option value="3" ${sub.update_days==='3'?'selected':''}>${'<%:Every Wednesday%>'}</option>
                                <option value="4" ${sub.update_days==='4'?'selected':''}>${'<%:Every Thursday%>'}</option>
                                <option value="5" ${sub.update_days==='5'?'selected':''}>${'<%:Every Friday%>'}</option>
                                <option value="6" ${sub.update_days==='6'?'selected':''}>${'<%:Every Saturday%>'}</option>
                                <option value="0" ${sub.update_days==='0'?'selected':''}>${'<%:Every Sunday%>'}</option>
                            </select>
                        </div>
                        <div class="form-select-wrapper">
                            <select class="form-select" name="update_hour" id="overwrite-subscribe-update-hour">
                                <option value="off" ${sub.update_hour==='off'?'selected':''}>${'<%:OFF%>'}</option>
                                ${[...Array(24).keys()].map(h=>`<option value="${h}" ${sub.update_hour==h?'selected':''}>${h}:00</option>`).join('')}
                            </select>
                        </div>
                    </div>
                </div>
                <div class="form-group" id="overwrite-subscribe-param-group">
                    <label>${'<%:Environment variable%>'}:</label>
                    <div class="form-help" style="margin-bottom: unset;">${'<%:Set environment variables for the overwrite script%>'}</div>
                    <div id="overwrite-subscribe-param-container" class="oc-hidden"></div>
                    ${ocAddRowButtonHtml('overwrite-subscribe-param-add', '<%:Add Param%>')}
                </div>
                <div class="upload-progress oc-hidden" id="overwrite-upload-progress">
                    <div class="progress-bar">
                        <div class="progress-fill" id="overwrite-progress-fill" style="width:0%;"></div>
                    </div>
                    <div class="progress-text" id="overwrite-progress-text">0%</div>
                </div>
            </form>
        `;
    },

    showAddOverwritemodel: function() {
        var self = this;
        if (document.getElementById('overwrite-add-model')) return;

        var ocDiv = document.createElement('div');
        ocDiv.className = 'oc';
        if (document.documentElement.getAttribute('data-darkmode') === 'true') {
            ocDiv.setAttribute('data-darkmode', 'true');
        }

        var overlay = document.createElement('div');
        overlay.className = 'config-upload-model-overlay show';
        overlay.style.zIndex = 10001;
        overlay.id = 'overwrite-add-model';

        var model = document.createElement('div');
        model.className = 'config-upload-model';
        overlay.dataset.addStep = 'source';

        model.innerHTML = `
            <div class="config-upload-header">
                <div class="config-upload-title">
                    <span>${'<%:Add Overwrite Module%>'}</span>
                </div>
                <div class="config-upload-actions">
                    ${ocIconButtonHtml('close', '<%:Close%>', 'id="overwrite-add-close"')}
                </div>
            </div>
            <div class="config-upload-content">
                <div class="oc-sub-stepper overwrite-add-stepper" id="overwrite-add-stepper">
                    <div class="oc-sub-step active" data-step="source"><i>1</i><span>${'<%:Select Source%>'}</span></div>
                    <div class="oc-sub-step" data-step="info"><i>2</i><span>${'<%:Fill Module Info%>'}</span></div>
                </div>
                <div class="overwrite-add-section" id="overwrite-add-step-source">
                    <div class="upload-mode-selector">
                        <div class="mode-tabs">
                            <button type="button" class="mode-tab active" id="overwrite-upload-mode-file" data-mode="file">
                                <svg width="16" height="16"><use href="#oc-icon-upload"/></svg>
                                ${'<%:Local Module%>'}
                            </button>
                            <button type="button" class="mode-tab" id="overwrite-upload-mode-subscribe" data-mode="subscribe">
                                <svg width="15" height="15"><use href="#oc-icon-link"/></svg>
                                ${'<%:Subscribe Link%>'}
                            </button>
                        </div>
                    </div>
                    <div id="overwrite-source-file">
                        <div class="upload-zone" id="overwrite-upload-zone">
                            <div class="upload-icon">
                                <svg width="48" height="48"><use href="#oc-icon-upload-feather"/></svg>
                            </div>
                            <div class="upload-text">
                                <p class="upload-primary">${'<%:Click to select file or drag and drop%>'}</p>
                                <p class="upload-secondary">${'<%:Support txt,conf files%>'}</p>
                            </div>
                            <input type="file" id="overwrite-upload-file-input" accept=".txt,.conf,*" class="oc-hidden">
                        </div>
                    </div>
                    <div id="overwrite-source-subscribe" class="oc-hidden">
                        <div class="form-group">
                            <label for="overwrite-subscribe-url">${'<%:Subscription URL%>'}:<span class="guide-tag req">${'<%:Required%>'}</span></label>
                            <textarea class="form-textarea" id="overwrite-subscribe-url" rows="4" placeholder="${'<%:One HTTP(S) link per line, e.g. https://example.com/mod#name=Name&ua=Clash%>'}"></textarea>
                            <div class="form-help">${'<%:OpenClash modules are saved as-is. Clash links extract dns/hosts into a #!NAME YAML module; Surge, Stash, Shadowrocket, and Loon modules convert to [YAML]. Optional #name and #ua overrides; invalid content is rejected.%>'}</div>
                        </div>
                    </div>
                </div>
                <div class="overwrite-add-section oc-hidden" id="overwrite-add-step-info">
                    <div class="form-group">
                        <label for="overwrite-add-filename">${'<%:Module Name%>'}:<span class="guide-tag req">${'<%:Required%>'}</span></label>
                        <input type="text" id="overwrite-add-filename" placeholder="${'<%:Please enter a module name%>'}" class="form-input">
                    </div>
                    <div class="form-group">
                        <label for="overwrite-add-desc">${'<%:Description%>'}:<span class="guide-tag opt">${'<%:Optional%>'}</span></label>
                        <input type="text" id="overwrite-add-desc" placeholder="${'<%:Please enter a description%>'}" class="form-input">
                    </div>
                    <div class="form-group">
                        <label>${'<%:Config File%>'}:</label>
                        ${self.renderOverwriteConfigDropdown('', 'overwrite-add-config')}
                    </div>
                    <div class="form-group oc-hidden" id="overwrite-add-update-group">
                        <label>${'<%:Update Time%>'}:</label>
                        <div class="update-row">
                            <div class="form-select-wrapper">
                                <select class="form-select" id="overwrite-add-update-days">
                                    <option value="off" selected>${'<%:OFF%>'}</option>
                                    <option value="*">${'<%:Every Day%>'}</option>
                                    <option value="1">${'<%:Every Monday%>'}</option>
                                    <option value="2">${'<%:Every Tuesday%>'}</option>
                                    <option value="3">${'<%:Every Wednesday%>'}</option>
                                    <option value="4">${'<%:Every Thursday%>'}</option>
                                    <option value="5">${'<%:Every Friday%>'}</option>
                                    <option value="6">${'<%:Every Saturday%>'}</option>
                                    <option value="0">${'<%:Every Sunday%>'}</option>
                                </select>
                            </div>
                            <div class="form-select-wrapper">
                                <select class="form-select" id="overwrite-add-update-hour">
                                    <option value="off" selected>${'<%:OFF%>'}</option>
                                    ${[...Array(24).keys()].map(h=>`<option value="${h}">${h}:00</option>`).join('')}
                                </select>
                            </div>
                        </div>
                    </div>
                    <div class="form-group">
                        <label>${'<%:Environment variable%>'}:</label>
                        <div class="form-help" style="margin-bottom: unset;">${'<%:Set environment variables for the overwrite script%>'}</div>
                        <div id="overwrite-add-param-container" class="oc-hidden"></div>
                        ${ocAddRowButtonHtml('overwrite-add-param-add', '<%:Add Param%>')}
                    </div>
                </div>
                <div class="upload-progress oc-hidden" id="overwrite-upload-progress">
                    <div class="progress-bar">
                        <div class="progress-fill" id="overwrite-progress-fill" style="width:0%;"></div>
                    </div>
                    <div class="progress-text" id="overwrite-progress-text">0%</div>
                </div>
            </div>
            <div class="config-upload-footer">
                <div class="config-upload-status">
                    <span id="overwrite-upload-status-text">${'<%:Pick a file or paste a link%>'}</span>
                </div>
                <div class="config-upload-buttons">
                    <button type="button" class="btn cancel-btn" id="overwrite-upload-cancel">${'<%:Cancel%>'}</button>
                    <button type="button" class="btn cancel-btn oc-hidden" id="overwrite-upload-back">${'<%:Back%>'}</button>
                    <button type="button" class="btn upload-btn" id="overwrite-upload-next" disabled>${'<%:Next Step%>'}</button>
                    <button type="button" class="btn upload-btn oc-hidden" id="overwrite-upload-submit" disabled>${'<%:Add%>'}</button>
                </div>
            </div>
        `;

        overlay.appendChild(model);
        ocDiv.appendChild(overlay);
        document.body.appendChild(ocDiv);

        var bar = ocCreateProgressBar(
            model.querySelector('#overwrite-upload-progress'),
            model.querySelector('#overwrite-progress-fill'),
            model.querySelector('#overwrite-progress-text')
        );

        this.bindOverwriteConfigDropdown(model.querySelector('#overwrite-add-config'));

        var tabFile = model.querySelector('#overwrite-upload-mode-file');
        var tabSub = model.querySelector('#overwrite-upload-mode-subscribe');
        var sourceFile = model.querySelector('#overwrite-source-file');
        var sourceSub = model.querySelector('#overwrite-source-subscribe');
        var uploadZone = model.querySelector('#overwrite-upload-zone');
        var fileInput = model.querySelector('#overwrite-upload-file-input');
        var urlInput = model.querySelector('#overwrite-subscribe-url');
        var nameInput = model.querySelector('#overwrite-add-filename');
        var descInput = model.querySelector('#overwrite-add-desc');
        var paramContainer = model.querySelector('#overwrite-add-param-container');
        var statusText = model.querySelector('#overwrite-upload-status-text');
        var nextBtn = model.querySelector('#overwrite-upload-next');
        var backBtn = model.querySelector('#overwrite-upload-back');
        var submitBtn = model.querySelector('#overwrite-upload-submit');
        var cancelBtn = model.querySelector('#overwrite-upload-cancel');

        function currentSource() {
            return tabSub.classList.contains('active') ? 'subscribe' : 'file';
        }

        tabFile.onclick = function() {
            cancelPreview();
            tabFile.classList.add('active');
            tabSub.classList.remove('active');
            sourceFile.classList.remove('oc-hidden');
            sourceSub.classList.add('oc-hidden');
            delete overlay.dataset.notice;
            self.setAddWizardStep(overlay.dataset.addStep || 'source');
        };
        tabSub.onclick = function() {
            cancelPreview();
            tabFile.classList.remove('active');
            tabSub.classList.add('active');
            sourceFile.classList.add('oc-hidden');
            sourceSub.classList.remove('oc-hidden');
            delete overlay.dataset.notice;
            self.setAddWizardStep(overlay.dataset.addStep || 'source');
        };

        // a manual change to the update time keeps the file's #!CRON from overriding it
        ['#overwrite-add-update-days', '#overwrite-add-update-hour'].forEach(function(sel) {
            var select = model.querySelector(sel);
            if (select) {
                select.addEventListener('change', function() {
                    select.dataset.touched = '1';
                    self.refreshAddWizard();
                });
            }
        });

        var previewSeq = 0;
        var failedUrl = '';

        // An in-flight download is dropped when the user leaves the source tab so its
        // backfill never lands on the other source.
        function cancelPreview() {
            previewSeq++;
        }

        function goToAddInfo() {
            var was = overlay.dataset.addStep;
            self.setAddWizardStep('info');
            if (was !== 'info') {
                try { nameInput.focus(); } catch (e) {}
            }
        }

        // The link is read on demand: Next starts the download instead of typing.
        function startSubscribeDownload() {
            var url = urlInput.value.trim();
            var parsed = ocParseOverwriteLinks(url);
            if (!url || parsed.links.length === 0 || parsed.invalid.length > 0 || overlay.dataset.busy === '1') return;
            if (!document.body.contains(ocDiv)) return;
            var seq = ++previewSeq;
            failedUrl = '';
            delete overlay.dataset.notice;
            overlay.dataset.busy = '1';
            bar.start('<%:Downloading...%>');
            var formData = new FormData();
            formData.append('url', url);
            var progress = ocProgressBarUpdater(bar, '<%:Downloading...%>');
            ocPostNdjson('/cgi-bin/luci/admin/services/openclash/overwrite_module_preview', formData, function(received, total) {
                if (seq === previewSeq) progress(received, total);
            }).then(function(data) {
                overlay.dataset.busy = '0';
                if (seq !== previewSeq || !document.body.contains(ocDiv) || urlInput.value.trim() !== url) {
                    bar.hide();
                    self.refreshAddWizard();
                    return;
                }
                if (ApiCredentialManager.isAuthError(data)) {
                    bar.hide();
                    self.refreshAddWizard();
                    return;
                }
                if (!data || data.status !== 'success') {
                    failedUrl = url;
                    var failMessage = (data && data.message) ? data.message : '<%:Download failed%>';
                    overlay.dataset.notice = failMessage;
                    bar.fail(failMessage);
                    setTimeout(function() { bar.hide(); }, 1500);
                    self.refreshAddWizard();
                    return;
                }
                bar.done('<%:Download completed%>');
                setTimeout(function() { bar.hide(); }, 900);
                self.applyOverwriteMetaBackfill(model, self.parseOverwriteModuleMeta(data.content || ''));
                goToAddInfo();
            });
        }

        urlInput.addEventListener('input', function() {
            var parsedLinks = ocParseOverwriteLinks(urlInput.value);
            var firstLink = parsedLinks.links[0];
            if ((!nameInput.value.trim() || nameInput.dataset.auto === '1') && firstLink) {
                var candidate = ocResolveDedicatedModuleName({
                    explicit: firstLink.name,
                    url: firstLink.url
                });
                if (candidate && self.isValidOverwriteModuleName(candidate)) {
                    nameInput.value = candidate;
                    nameInput.dataset.auto = '1';
                }
            }
            delete overlay.dataset.notice;
            failedUrl = '';
            self.refreshAddWizard();
        });
        urlInput.addEventListener('keydown', function(e) {
            if (e.key === 'Enter' && (e.ctrlKey || e.metaKey) && !nextBtn.disabled) {
                e.preventDefault();
                nextBtn.click();
            }
        });

        model.querySelector('#overwrite-add-close').onclick = function() {
            bar.hide();
            document.body.removeChild(ocDiv);
        };
        cancelBtn.onclick = function() {
            bar.hide();
            document.body.removeChild(ocDiv);
        };
        backBtn.onclick = function() {
            self.setAddWizardStep('source');
        };
        nextBtn.onclick = function() {
            if (nextBtn.disabled) return;
            if (currentSource() !== 'subscribe') {
                goToAddInfo();
                return;
            }
            // the second click after a failed read continues without the file info
            if (failedUrl && urlInput.value.trim() === failedUrl) {
                delete overlay.dataset.notice;
                goToAddInfo();
                return;
            }
            startSubscribeDownload();
        };

        var selectedFile = null;
        function handleAddFile(file) {
            if (!file) return;
            selectedFile = file;
            fileInput.dataset.picked = '1';
            ocSetUploadZoneFile(uploadZone, file);
            if (!nameInput.value.trim() || nameInput.dataset.auto === '1') {
                nameInput.value = file.name;
                nameInput.dataset.auto = '1';
            }
            delete overlay.dataset.notice;
            self.refreshAddWizard();
            self.readOverwriteFileHead(file).then(function(text) {
                self.applyOverwriteMetaBackfill(model, self.parseOverwriteModuleMeta(text));
                self.refreshAddWizard();
            });
        }
        ocBindUploadZone(uploadZone, fileInput, {
            canPick: function() { return overlay.dataset.busy !== '1'; },
            onSelect: handleAddFile
        });

        [nameInput, descInput].forEach(function(input) {
            input.addEventListener('input', function() {
                input.dataset.auto = '';
                delete overlay.dataset.notice;
                self.refreshAddWizard();
            });
        });

        self.buildOverwriteParamRows(paramContainer, '');
        model.querySelector('#overwrite-add-param-add').addEventListener('click', function() {
            self.addOverwriteParamRow(paramContainer, '', '');
        });

        self.setAddWizardStep('source');

        model.querySelector('#overwrite-upload-submit').onclick = function() {
            if (submitBtn.disabled) return;
            var filename = nameInput.value.trim();
            if (!filename) {
                ocAlert('<%:Please enter a module name%>');
                return;
            }
            if (filename === OC_CUSTOM_OVERWRITE) {
                ocAlert('<%:openclash_custom_overwrite.sh already exists and cannot be added again%>');
                return;
            }
            var source = currentSource();
            var url = urlInput.value.trim();
            if (source === 'subscribe') {
                if (!url) {
                    ocAlert('<%:Please enter subscription URL%>');
                    return;
                }
                var parsedSubmitLinks = ocParseOverwriteLinks(url);
                if (parsedSubmitLinks.links.length === 0 || parsedSubmitLinks.invalid.length > 0) {
                    ocAlert('<%:Invalid URL format%>');
                    return;
                }
            }
            var selectedConfigPaths = self.getOverwriteConfigSelection(model, 'overwrite-add-config');
            if (!selectedConfigPaths.length) {
                selectedConfigPaths = ['all'];
            }
            var desc = descInput.value.trim();
            var param = self.collectOverwriteParams(paramContainer);

            overlay.dataset.busy = '1';
            nextBtn.disabled = true;
            backBtn.disabled = true;
            cancelBtn.disabled = true;
            submitBtn.disabled = true;

            var fail = function(message) {
                overlay.dataset.busy = '0';
                overlay.dataset.notice = message;
                bar.fail('<%:Process failed%>');
                setTimeout(function() { bar.hide(); }, 1500);
                backBtn.disabled = false;
                cancelBtn.disabled = false;
                self.refreshAddWizard();
            };

            var abortAuth = function() {
                overlay.dataset.busy = '0';
                bar.hide();
                backBtn.disabled = false;
                cancelBtn.disabled = false;
                submitBtn.disabled = false;
                self.refreshAddWizard();
            };

            var openAddedModule = function() {
                document.body.removeChild(ocDiv);
                self.currentConfigFile = '/etc/openclash/overwrite/' + filename;
                self.isOverwrite = true;
                self.showOverwrite(self.currentConfigFile);
            };

            if (source === 'file') {
                var formData = new FormData();
                var uploadBody = selectedFile || new Blob([self.buildOverwriteModuleTemplate(filename, desc)], { type: 'text/plain' });
                formData.append('config_file', uploadBody, filename);
                formData.append('order', self.getNextOverwriteOrder());
                formData.append('enable', '0');
                formData.append('config', selectedConfigPaths.join('\n'));
                formData.append('param', param);
                formData.append('desc', desc);
                bar.start('<%:Uploading...%>');
                ocPostFormWithProgress(
                    '/cgi-bin/luci/admin/services/openclash/upload_overwrite',
                    formData,
                    ocProgressBarUpdater(bar, '<%:Uploading...%>')
                ).then(function(res) {
                    var data = res.data;
                    if (ApiCredentialManager.isAuthError(data)) {
                        abortAuth();
                        return;
                    }
                    if (data && data.status === 'success') {
                        bar.done('<%:Upload completed%>');
                        statusText.textContent = '<%:Upload successful%>';
                        openAddedModule();
                    } else {
                        fail('<%:Upload failed:%> ' + ((data && data.message) || ''));
                    }
                }).catch(function() {
                    if (!ApiCredentialManager.isValid()) { abortAuth(); return; }
                    fail('<%:Upload failed:%>');
                });
                return;
            }

            var formData = new FormData();
            formData.append('filename', filename);
            formData.append('type', 'http');
            formData.append('stream', '1');
            formData.append('param', param);
            formData.append('desc', desc);
            formData.append('order', self.getNextOverwriteOrder());
            formData.append('enable', '0');
            formData.append('config', selectedConfigPaths.join('\n'));
            formData.append('url', url);
            formData.append('update_days', model.querySelector('#overwrite-add-update-days').value);
            formData.append('update_hour', model.querySelector('#overwrite-add-update-hour').value);
            statusText.textContent = '<%:Downloading subscription content...%>';
            bar.start('<%:Downloading...%>');
            ocPostNdjson('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', formData,
                ocProgressBarUpdater(bar, '<%:Downloading...%>')
            ).then(function(data) {
                if (ApiCredentialManager.isAuthError(data)) {
                    abortAuth();
                    return;
                }
                if (!data || data.status !== 'success') {
                    bar.fail('<%:Download failed%>');
                    fail('<%:Failed to save subscription info:%> ' + ((data && data.message) || ''));
                    return;
                }
                bar.done('<%:Download completed%>');
                statusText.textContent = '<%:Subscription added successfully%>';
                openAddedModule();
            });
        };
    },

    showOverwriteSubmodel: function(name, sub, filePath) {
        var self = this;
        if (document.getElementById('overwrite-sub-model')) return;

        var ocDiv = document.createElement('div');
        ocDiv.className = 'oc';
        if (document.documentElement.getAttribute('data-darkmode') === 'true') {
            ocDiv.setAttribute('data-darkmode', 'true');
        }

        var overlay = document.createElement('div');
        overlay.className = 'config-upload-model-overlay show';
        overlay.style.zIndex = 10001;
        overlay.id = 'overwrite-sub-model';

        var model = document.createElement('div');
        model.className = 'config-upload-model';

        model.innerHTML = `
            <div class="config-upload-header">
                <div class="config-upload-title">
                    <span>${'<%:Overwrite Module Edit%>'}</span>
                </div>
                <div class="config-upload-actions">
                    ${ocIconButtonHtml('close', '<%:Close%>', 'id="overwrite-sub-close"')}
                </div>
            </div>
            <div class="config-upload-content">
                ${self.renderOverwriteEditForm(sub, name)}
            </div>
            <div class="config-upload-footer">
                <div class="config-upload-status">
                    <span id="overwrite-edit-status-text">${'<%:Ready to edit%>'}</span>
                </div>
                <div class="config-upload-buttons">
                    <button type="button" class="btn cancel-btn" id="overwrite-edit-cancel">${'<%:Cancel%>'}</button>
                    <button type="button" class="btn upload-btn" id="overwrite-edit-submit">${'<%:Save%>'}</button>
                </div>
            </div>
        `;

        overlay.appendChild(model);
        ocDiv.appendChild(overlay);
        document.body.appendChild(ocDiv);

        this.bindOverwriteConfigDropdown(model.querySelector('#overwrite-subscribe-config-dropdown'));

        var paramContainer = model.querySelector('#overwrite-subscribe-param-container');
        if (paramContainer && sub && sub.param) {
            self.buildOverwriteParamRows(paramContainer, sub.param);
        }
        var paramAddBtn = model.querySelector('#overwrite-subscribe-param-add');
        if (paramAddBtn) {
            paramAddBtn.addEventListener('click', function() {
                self.addOverwriteParamRow(paramContainer, '', '');
            });
        }

        var typeSelect = model.querySelector('#overwrite-subscribe-type');
        var urlGroup = model.querySelector('#overwrite-subscribe-url-group');
        var updateGroup = model.querySelector('#overwrite-subscribe-update-group');
        if (typeSelect) {
            if (typeSelect.value === 'http') {
                urlGroup.style.display = 'block';
                updateGroup.style.display = 'block';
            } else {
                urlGroup.style.display = 'none';
                updateGroup.style.display = 'none';
            }
            typeSelect.addEventListener('change', function() {
                if (typeSelect.value === 'http') {
                    urlGroup.style.display = 'block';
                    updateGroup.style.display = 'block';
                } else {
                    urlGroup.style.display = 'none';
                    updateGroup.style.display = 'none';
                }
            });
        }

        model.querySelector('#overwrite-sub-close').onclick = function() {
            document.body.removeChild(ocDiv);
        };
        overlay.onclick = function(e) {
            if (e.target === overlay) {
                document.body.removeChild(ocDiv);
            }
        };
        model.querySelector('#overwrite-edit-cancel').onclick = function() {
            document.body.removeChild(ocDiv);
        };

        var submitBtn = model.querySelector('#overwrite-edit-submit');

        function validateEditOverwriteForm() {
            const form = model.querySelector('#overwrite-upload-form-subscribe');
            const filename = form.querySelector('#overwrite-subscribe-filename').value.trim();
            const type = form.querySelector('#overwrite-subscribe-type').value;
            const url = form.querySelector('#overwrite-subscribe-url').value.trim();
            let valid = !!filename && filename !== 'openclash_custom_overwrite.sh';
            if (type === 'http') {
                var parsed = ocParseOverwriteLinks(url);
                valid = valid && parsed.links.length > 0 && parsed.invalid.length === 0;
            }
            submitBtn.disabled = !valid;
        }

        validateEditOverwriteForm();

        model.querySelector('#overwrite-subscribe-filename').addEventListener('input', validateEditOverwriteForm);
        model.querySelector('#overwrite-subscribe-type').addEventListener('change', validateEditOverwriteForm);
        model.querySelector('#overwrite-subscribe-url').addEventListener('input', validateEditOverwriteForm);

        model.querySelector('#overwrite-edit-submit').onclick = function() {
            if (submitBtn.disabled) return;
            submitBtn.disabled = true;
            var form = model.querySelector('#overwrite-upload-form-subscribe');
            var newName = form.querySelector('#overwrite-subscribe-filename').value.trim();
            var type = form.querySelector('#overwrite-subscribe-type').value;
            var url = form.querySelector('#overwrite-subscribe-url').value.trim();
            var param = self.collectOverwriteParams(form.querySelector('#overwrite-subscribe-param-container'));
            var selectedConfigPaths = self.getOverwriteConfigSelection(model, 'overwrite-subscribe-config-dropdown');
            if (!selectedConfigPaths.length) {
                selectedConfigPaths = self.parseOverwriteConfigValue(sub.config);
            }
            if (!selectedConfigPaths.length) {
                selectedConfigPaths = ['all'];
            }

            if (!newName) {
                ocAlert('<%:Please enter a module name%>');
                return;
            }
            if (newName === 'openclash_custom_overwrite.sh') {
                ocAlert('<%:openclash_custom_overwrite.sh already exists and cannot be added again%>');
                return;
            }
            if (type === 'http') {
                if (!url) {
                    ocAlert('<%:Please enter subscription URL%>');
                    return;
                }
                var parsedEditLinks = ocParseOverwriteLinks(url);
                if (parsedEditLinks.links.length === 0 || parsedEditLinks.invalid.length > 0) {
                    ocAlert('<%:Invalid URL format%>');
                    return;
                }
            }

            var formData = new FormData(form);
            if (sub.dedicated == 1) {
                formData.delete('filename');
                formData.append('filename', newName);
                formData.delete('type');
                formData.append('type', type);
                formData.delete('url');
                formData.append('url', url);
            }
            if (type !== 'http') {
                formData.delete('url');
                formData.delete('update_days');
                formData.delete('update_hour');
            } else if (url !== (sub.url || '')) {
                formData.append('refresh', '1');
            }
            formData.delete('config');
            formData.append('config', selectedConfigPaths.join('\n'));
            formData.append('param', param);
            if (newName !== name) {
                formData.append('old_filename', name);
            }
            if (typeof sub.enable !== 'undefined') {
                formData.append('enable', sub.enable);
            } else {
                formData.append('enable', '0');
            }
            var currentOrder = parseInt(sub.order, 10);
            formData.append('order', isNaN(currentOrder) ? self.getNextOverwriteOrder() : currentOrder);

            var editBar = ocCreateProgressBar(
                form.querySelector('#overwrite-upload-progress'),
                form.querySelector('#overwrite-progress-fill'),
                form.querySelector('#overwrite-progress-text')
            );
            var statusText = model.querySelector('#overwrite-edit-status-text');
            var progress = null;
            if (type === 'http') {
                statusText.textContent = '<%:Downloading subscription content...%>';
                editBar.start('<%:Downloading...%>');
                formData.append('stream', '1');
                progress = ocProgressBarUpdater(editBar, '<%:Downloading...%>');
            }
            ocPostNdjson('/cgi-bin/luci/admin/services/openclash/overwrite_subscribe_info', formData, progress).then(function(data) {
                if (ApiCredentialManager.isAuthError(data)) {
                    submitBtn.disabled = false;
                    validateEditOverwriteForm();
                    return;
                }
                if (data && data.status === 'success') {
                    if (type === 'http') {
                        editBar.done('<%:Download completed%>');
                        statusText.textContent = '<%:Subscription saved successfully%>';
                    } else {
                        statusText.textContent = '<%:Saved successfully%>';
                    }
                    var wasActive = self.isOverwriteFileActive(name, filePath || ('/etc/openclash/overwrite/' + name));
                    document.body.removeChild(ocDiv);
                    if (wasActive) {
                        var nextPath = '/etc/openclash/overwrite/' + newName;
                        self.currentConfigFile = nextPath;
                        self.loadConfigContent({ force: true });
                        var configNameElement = document.getElementById('config-file-name');
                        if (configNameElement) {
                            configNameElement.textContent = self.formatDisplayName(nextPath);
                        }
                    }
                    self.loadOverwriteFiles();
                } else {
                    if (type === 'http') {
                        editBar.fail('<%:Download failed%>');
                        setTimeout(function() { editBar.hide(); }, 1500);
                    }
                    statusText.textContent = '<%:Failed to save subscription info:%> ' + ((data && data.message) || '');
                    validateEditOverwriteForm();
                }
            });
        };
    },

    closeEditor: function() {
        var self = this;
        var finish = function() {
            self.hideMergeView(true);
            self.hide();

            if (window.OverwriteSubscribeManager && window.OverwriteSubscribeManager.load) {
                window.OverwriteSubscribeManager.load(true);
            }
            try {
                window.dispatchEvent(new Event('oc-overwrite-updated'));
            } catch (e) {}
        };

        if (!this.isModified) {
            finish();
            return;
        }

        ocConfirm({
            title: '<%:Configuration has unsaved changes%>',
            body: '<%:Closing will discard the changes%>',
            buttons: [
                { label: '<%:Cancel%>', value: null },
                { label: '<%:Close without saving%>', value: 'discard', kind: 'danger' },
                { label: '<%:Save and close%>', value: 'save', kind: 'primary' }
            ]
        }).then(function(choice) {
            if (choice === 'discard') {
                finish();
            } else if (choice === 'save') {
                self.saveConfigContent(function(saved) {
                    if (saved) finish();
                });
            }
        });
    },

    updateZoom: function(newZoom) {
        this.currentZoom = newZoom;
        ocApplyZoom(this.editorInstance, newZoom);
    },

    zoomIn: function() {
        var newZoom = ocZoomIn(this.currentZoom);
        if (newZoom !== this.currentZoom) this.updateZoom(newZoom);
    },

    zoomOut: function() {
        var newZoom = ocZoomOut(this.currentZoom);
        if (newZoom !== this.currentZoom) this.updateZoom(newZoom);
    },

    isPointOnTextContent: function(el, clientX, clientY) {
        if (!el) return false;

        var textWalker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, null, false);
        var textNode;
        while ((textNode = textWalker.nextNode())) {
            if (!textNode.nodeValue || !textNode.nodeValue.trim()) {
                continue;
            }
            var range = document.createRange();
            range.selectNodeContents(textNode);
            var rects = range.getClientRects();
            for (var i = 0; i < rects.length; i++) {
                var rect = rects[i];
                if (clientX >= rect.left && clientX <= rect.right && clientY >= rect.top && clientY <= rect.bottom) {
                    return true;
                }
            }
        }

        return false;
    },

    makeDraggable: function() {
        var self = this;
        var header = this.model.querySelector('.config-editor-header');
        var isDragging = false;
        var startX = 0, startY = 0, startLeft = 0, startTop = 0;

        header.addEventListener('pointerdown', function(e) {
            if (isDragging) return;
            var target = e.target && e.target.nodeType === 1 ? e.target : e.target.parentElement;
            if (target && target.closest('.config-editor-actions')) return;
            var textEl = target ? target.closest('#editTitle, #config-file-name') : null;
            if (textEl && self.isPointOnTextContent(textEl, e.clientX, e.clientY)) return;

            isDragging = true;
            startX = e.clientX;
            startY = e.clientY;

            var rect = self.model.getBoundingClientRect();
            startLeft = rect.left;
            startTop = rect.top;

            self.model.style.position = 'fixed';
            self.model.style.left = startLeft + 'px';
            self.model.style.top = startTop + 'px';
            self.model.style.margin = '0';
            self.model.style.transform = 'none';
            self.model.style.transition = 'none';
            header.style.touchAction = 'none';
            if (header.setPointerCapture) {
                try { header.setPointerCapture(e.pointerId); } catch(err) {}
            }
            e.preventDefault();
        });

        header.addEventListener('pointermove', function(e) {
            if (!isDragging) return;
            var rect = self.model.getBoundingClientRect();
            var newLeft = Math.max(0, Math.min(startLeft + (e.clientX - startX), window.innerWidth - rect.width));
            var newTop = Math.max(0, Math.min(startTop + (e.clientY - startY), window.innerHeight - rect.height));
            self.model.style.left = newLeft + 'px';
            self.model.style.top = newTop + 'px';
        });

        function stopDrag(e) {
            if (!isDragging) return;
            isDragging = false;
            header.style.touchAction = '';
            self.model.style.transition = '';
            if (header.releasePointerCapture) {
                try { header.releasePointerCapture(e.pointerId); } catch(err) {}
            }
        }
        header.addEventListener('pointerup', stopDrag);
        header.addEventListener('pointercancel', stopDrag);
    },

    makeResizable: function() {
        var self = this;
        var resizeHandle = document.getElementById('config-editor-resize-handle');
        var isResizing = false;
        var startX, startY, startWidth, startHeight;

        resizeHandle.addEventListener('mousedown', function(e) {
            isResizing = true;
            startX = e.clientX;
            startY = e.clientY;

            var rect = self.model.getBoundingClientRect();
            startWidth = rect.width;
            startHeight = rect.height;

            self.model.style.transition = 'none';
            self.model.style.width = startWidth + 'px';
            self.model.style.height = startHeight + 'px';

            document.addEventListener('mousemove', onMouseMove);
            document.addEventListener('mouseup', onMouseUp);

            e.preventDefault();
        });

        function onMouseMove(e) {
            if (!isResizing) return;

            var deltaX = e.clientX - startX;
            var deltaY = e.clientY - startY;

            var newWidth = Math.max(400, startWidth + deltaX);
            var newHeight = Math.max(300, startHeight + deltaY);

            var maxWidth = window.innerWidth * 0.98;
            var maxHeight = window.innerHeight * 0.95;

            newWidth = Math.min(newWidth, maxWidth);
            newHeight = Math.min(newHeight, maxHeight);

            self.model.style.width = newWidth + 'px';
            self.model.style.height = newHeight + 'px';
        }

        function onMouseUp() {
            isResizing = false;

            self.model.style.transition = 'all 0.3s ease';

            document.removeEventListener('mousemove', onMouseMove);
            document.removeEventListener('mouseup', onMouseUp);
        }

        resizeHandle.addEventListener('touchstart', function(e) {
            if (e.touches.length !== 1) return;
            isResizing = true;
            startX = e.touches[0].clientX;
            startY = e.touches[0].clientY;

            var rect = self.model.getBoundingClientRect();
            startWidth = rect.width;
            startHeight = rect.height;

            self.model.style.transition = 'none';
            self.model.style.width = startWidth + 'px';
            self.model.style.height = startHeight + 'px';

            document.addEventListener('touchmove', onTouchMove, {passive: false});
            document.addEventListener('touchend', onTouchEnd);

            e.preventDefault();
        });

        function onTouchMove(e) {
            if (!isResizing || e.touches.length !== 1) return;

            var deltaX = e.touches[0].clientX - startX;
            var deltaY = e.touches[0].clientY - startY;

            var newWidth = Math.max(320, startWidth + deltaX);
            var newHeight = Math.max(200, startHeight + deltaY);

            var maxWidth = window.innerWidth * 0.98;
            var maxHeight = window.innerHeight * 0.95;

            newWidth = Math.min(newWidth, maxWidth);
            newHeight = Math.min(newHeight, maxHeight);

            self.model.style.width = newWidth + 'px';
            self.model.style.height = newHeight + 'px';

            e.preventDefault();
        }

        function onTouchEnd() {
            isResizing = false;
            self.model.style.transition = 'all 0.3s ease';

            document.removeEventListener('touchmove', onTouchMove);
            document.removeEventListener('touchend', onTouchEnd);
        }
    }
};

// Call init directly when the script is lazy-loaded after DOMContentLoaded.
if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function() {
        ConfigEditor.init();
    });
} else {
    ConfigEditor.init();
}
