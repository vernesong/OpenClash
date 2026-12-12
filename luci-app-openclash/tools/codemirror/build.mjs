// Build the three CodeMirror bundles: node build.mjs (or npm run build)
//
// The @codemirror/view viewport margin is a compile-time constant upstream (still hardcoded in
// 6.44.2, with no facet to configure it). It is rewritten here to read view.__ocMargin so
// entry.js can widen the rendered range per editor during a scroll gesture: re-rendering the
// virtualized range mid-scroll makes Chromium paint one frame with the previous rows visible (the
// scrollbar drag flash).
//
// getViewport lives on ViewState, which only holds the state and no back reference to its editor,
// so ViewState is handed the editor on construction. Without it a per-editor margin cannot be
// read there and the expression silently degrades to the default.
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
