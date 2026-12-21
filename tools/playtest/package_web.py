#!/usr/bin/env python3
"""Repackages a Godot web export so it can be hosted on a static page host
that only serves common web file types (html/js/png...) and caps file size.

The engine binary (index.wasm, ~40 MB) and the game data pack (index.pck)
are not servable there, so this script embeds them in two JavaScript files
(the wasm gzip-compressed, both base64-encoded) and injects a small fetch
shim into index.html that hands them to the Godot loader.

Audio worklets: the playtest host runs the game in a sandboxed iframe. When
that sandbox has no "allow-same-origin" the page's origin is opaque, and the
browser then refuses to load the two audio worklet modules
(index.audio.worklet.js, index.audio.position.worklet.js) from their URLs:
worklet modules are always fetched in CORS mode and a static host sends no
CORS headers. Godot's web audio waits for the position worklet before
starting ANY sound, so the game was completely silent there (measured with
tools/playtest/audio_probe; see docs/ARCHITECTURE.md, Audio). This script
therefore also embeds both worklet sources in audio_worklets.js and the shim
loads them from blob: URLs, which work in every iframe configuration and are
allowed by the host's "scripts only from own files or blob:" rule.

Usage: package_web.py <godot_web_export_dir> <output_dir>
"""
import base64
import gzip
import json
import pathlib
import shutil
import sys

SEARCH_DESCRIPTION = (
    "Playtest web build of City Sim Game, a casual 3D city builder and life sim. "
    "Build roads and buildings on a grid, look after the residents, and play "
    "Match-3, Memory, merge, sorting and block-puzzle mini-games to earn coins, "
    "materials and supplies."
)

# The worklet files Godot's web export writes next to index.html.
WORKLET_FILES = ("index.audio.worklet.js", "index.audio.position.worklet.js")

SHIM = """<meta name="claude:search" content="%s">
<script src="engine_wasm.js"></script>
<script src="game_pck.js"></script>
<script src="audio_worklets.js"></script>
<script>
// This host only serves a fixed set of file types, so the engine binary and the
// game data pack are shipped inside the two scripts above. This shim hands them
// to the Godot loader when it asks for index.wasm and index.pck.
(function () {
	const realFetch = window.fetch.bind(window);
	function decodeBase64(text) {
		const binary = atob(text);
		const bytes = new Uint8Array(binary.length);
		for (let i = 0; i < binary.length; i++) { bytes[i] = binary.charCodeAt(i); }
		return bytes;
	}
	function respond(body, type) {
		return new Response(body, { status: 200, headers: { 'Content-Type': type } });
	}
	window.fetch = function (resource, options) {
		const url = typeof resource === 'string' ? resource : resource.url;
		if (/index\\.wasm(\\?.*)?$/.test(url)) {
			const zipped = new Blob([decodeBase64(window.GAME_ENGINE_WASM_GZ_B64)]);
			const unzipped = zipped.stream().pipeThrough(new DecompressionStream('gzip'));
			return new Response(unzipped).arrayBuffer().then((buffer) => respond(buffer, 'application/wasm'));
		}
		if (/index\\.pck(\\?.*)?$/.test(url)) {
			return Promise.resolve(respond(decodeBase64(window.GAME_PCK_B64), 'application/octet-stream'));
		}
		return realFetch(resource, options);
	};
})();
// Audio worklets load from blob: URLs built from the embedded sources (see
// audio_worklets.js): loading them by URL fails in an opaque-origin sandboxed
// iframe, which silenced the whole game. Falls back to the URL if needed.
(function () {
	if (!window.AudioWorklet || !window.GAME_AUDIO_WORKLETS) { return; }
	const realAddModule = AudioWorklet.prototype.addModule;
	AudioWorklet.prototype.addModule = function (url, options) {
		const name = String(url).split(/[?#]/)[0].split('/').pop();
		const source = window.GAME_AUDIO_WORKLETS[name];
		if (!source) { return realAddModule.call(this, url, options); }
		const blobUrl = URL.createObjectURL(new Blob([source], { type: 'text/javascript' }));
		return realAddModule.call(this, blobUrl, options).catch(() => realAddModule.call(this, url, options));
	};
})();
</script>""" % SEARCH_DESCRIPTION

# Files copied through unchanged (everything the export writes except wasm/pck/html).
PASS_THROUGH_SUFFIXES = {".js", ".png"}


def main() -> None:
    source = pathlib.Path(sys.argv[1])
    output = pathlib.Path(sys.argv[2])
    output.mkdir(parents=True, exist_ok=True)

    wasm = gzip.compress((source / "index.wasm").read_bytes(), 9)
    (output / "engine_wasm.js").write_text(
        "// Godot engine binary (WebAssembly), gzip-compressed and base64-encoded.\n"
        'window.GAME_ENGINE_WASM_GZ_B64 = "%s";\n' % base64.b64encode(wasm).decode()
    )
    pck = (source / "index.pck").read_bytes()
    (output / "game_pck.js").write_text(
        "// Game data pack (Godot .pck), base64-encoded.\n"
        'window.GAME_PCK_B64 = "%s";\n' % base64.b64encode(pck).decode()
    )
    worklets = {name: (source / name).read_text() for name in WORKLET_FILES if (source / name).exists()}
    (output / "audio_worklets.js").write_text(
        "// Godot's audio worklet sources, loaded from blob: URLs by the shim in index.html.\n"
        "window.GAME_AUDIO_WORKLETS = %s;\n" % json.dumps(worklets)
    )

    html = (source / "index.html").read_text()
    if "</title>" not in html:
        raise SystemExit("index.html has no <title>; cannot inject the loader shim")
    (output / "index.html").write_text(html.replace("</title>", "</title>\n" + SHIM, 1))

    for item in source.iterdir():
        if item.suffix in PASS_THROUGH_SUFFIXES:
            shutil.copy(item, output / item.name)


if __name__ == "__main__":
    main()
