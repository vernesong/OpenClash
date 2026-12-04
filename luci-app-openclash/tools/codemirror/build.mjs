// Build the three CodeMirror bundles: node build.mjs (or npm run build)
//
// The @codemirror/view viewport margin is a compile-time constant upstream (still hardcoded in
// 6.44.2, with no facet to configure it). It is rewritten here to read window.__ocViewportMargin
// so entry.js can widen the rendered range during a scroll gesture: re-rendering the virtualized
// range mid-scroll makes Chromium paint one frame with the previous rows visible (the scrollbar
// drag flash).
import { build } from 'esbuild'
import { readFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const ANCHOR = '1000 /* VP.Margin */'
const PATCHED = '(window.__ocViewportMargin || 1000) /* VP.Margin */'
const HERE = path.dirname(fileURLToPath(import.meta.url))
const JS_OUT = path.join(HERE, '../../root/www/luci-static/resources/openclash/js')

const patchViewportMargin = {
    name: 'oc-viewport-margin',
    setup(ctx) {
        ctx.onLoad({ filter: /@codemirror[\\/]view[\\/]dist[\\/]index\.js$/ }, async args => {
            const src = await readFile(args.path, 'utf8')
            if (src.indexOf(ANCHOR) < 0) throw new Error('viewport margin anchor missing in ' + args.path)
            return { contents: src.split(ANCHOR).join(PATCHED), loader: 'js' }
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
