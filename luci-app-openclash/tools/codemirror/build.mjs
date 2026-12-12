// Build the three CodeMirror bundles: node build.mjs (or npm run build)
//
// @codemirror/view hardcodes five behaviours that entry.js needs to override, with no facet for
// any of them. replaceOnce throws when an anchor disappears, so a version bump fails the build
// instead of silently dropping a fix.
//  - viewport margin (constant 1000) reads view.__ocMargin: the range is sized per editor, because
//    swapping it mid-scroll paints one frame with the previous rows visible
//  - ViewState gets its editor at construction: getViewport lives there, holds no back reference,
//    and without one the margin expression silently degrades to 1000
//  - readSelectionRange: reading the DOM selection flushes whole-page layout on every scroll frame
//  - measure: every scroll frame re-measures the rendered rows; a throttled measure keeps drags
//    smooth while the rows still move with the native scroll
//  - onScrollChanged: defers synchronous view.measure() to requestMeasure() while dragging
import { build } from 'esbuild'
import { readFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = path.dirname(fileURLToPath(import.meta.url))
const JS_OUT = path.join(HERE, '../../root/www/luci-static/resources/openclash/js')

const MARGIN_ANCHOR = '1000 /* VP.Margin */'
const MARGIN_PATCHED = '(this.view ? (this.view.__ocMargin || 1000) : 1000) /* VP.Margin */'
const VS_CTOR_ANCHOR = 'class ViewState {\n    constructor(state) {\n        this.state = state;'
const VS_CTOR_PATCHED = 'class ViewState {\n    constructor(state, view) {\n        this.view = view;\n        this.state = state;'
const VS_NEW_ANCHOR = 'new ViewState(config.state || EditorState.create(config))'
const VS_NEW_PATCHED = 'new ViewState(config.state || EditorState.create(config), this)'
const VS_RESET_ANCHOR = 'new ViewState(newState)'
const VS_RESET_PATCHED = 'new ViewState(newState, this)'
const MEASURE_ANCHOR = '    measure(flush = true) {\n        if (this.destroyed)\n            return;'
const MEASURE_PATCHED = '    measure(flush = true) {\n        if (this.destroyed) return;\n        if (this.__ocFreeze && (this.__ocThrottle = (this.__ocThrottle || 0) + 1) % 3) { this.measureScheduled = -1; return; }'

const SEL_ANCHOR = '    readSelectionRange() {\n        let { view } = this;'
const SEL_PATCHED = '    readSelectionRange() {\n        let { view } = this;\n        if (view.__ocDragging) return false;'
const SCROLL_ANCHOR = '    onScrollChanged(e) {\n        this.view.inputState.runHandlers("scroll", e);\n        if (this.intersecting)\n            this.view.measure();'
const SCROLL_PATCHED = '    onScrollChanged(e) {\n        this.view.inputState.runHandlers("scroll", e);\n        if (this.intersecting) {\n            if (this.view.__ocFreeze) this.view.requestMeasure();\n            else this.view.measure();\n        }'

function replaceOnce(src, anchor, patched, what) {
    const at = src.indexOf(anchor)
    if (at < 0) throw new Error(`${what} anchor missing`)
    if (src.indexOf(anchor, at + 1) >= 0) throw new Error(`${what} anchor is not unique`)
    return src.slice(0, at) + patched + src.slice(at + anchor.length)
}

const patchViewportMargin = {
    name: 'oc-viewport-margin',
    setup(ctx) {
        ctx.onLoad({ filter: /@codemirror[\\/]view[\\/]dist[\\/]index\.js$/ }, async args => {
            let src = await readFile(args.path, 'utf8')
            if (src.indexOf(MARGIN_ANCHOR) < 0) throw new Error('viewport margin anchor missing in ' + args.path)
            src = src.split(MARGIN_ANCHOR).join(MARGIN_PATCHED)
            src = replaceOnce(src, VS_CTOR_ANCHOR, VS_CTOR_PATCHED, 'ViewState constructor')
            src = replaceOnce(src, VS_NEW_ANCHOR, VS_NEW_PATCHED, 'ViewState construction')
            src = replaceOnce(src, VS_RESET_ANCHOR, VS_RESET_PATCHED, 'ViewState reset')
            src = replaceOnce(src, SEL_ANCHOR, SEL_PATCHED, 'readSelectionRange')
            src = replaceOnce(src, MEASURE_ANCHOR, MEASURE_PATCHED, 'EditorView.measure')
            src = replaceOnce(src, SCROLL_ANCHOR, SCROLL_PATCHED, 'onScrollChanged')
            return { contents: src, loader: 'js' }
        })
    },
}

const targets = [
    { entry: 'entry.js', global: 'CM6', out: 'cm6.min.js', css: true },
    { entry: 'entry-md-render.js', global: 'OCMarkdown', out: 'md-render.min.js', css: true },
    { entry: 'entry-lint-worker.js', global: null, out: 'lint-worker.min.js', css: false },
]

for (const target of targets) {
    await build({
        entryPoints: [path.join(HERE, target.entry)],
        bundle: true,
        format: 'iife',
        globalName: target.global || undefined,
        minify: true,
        target: 'es2019',
        legalComments: 'none',
        loader: target.css ? { '.css': 'text' } : {},
        plugins: [patchViewportMargin],
        outfile: path.join(JS_OUT, target.out),
    })
    console.log('built', target.out)
}
