"""Compress a Godot 4.7.2 Web release for static hosting."""

import argparse
import gzip
from pathlib import Path
import shutil


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f"Unexpected Godot export. Expected one occurrence of {old!r}.")
    return source.replace(old, new, 1)


def prepare_release(directory):
    engine_js = directory / "index.js"
    page = directory / "index.html"
    wasm = directory / "index.wasm"
    compressed_wasm = directory / "index.wasm.gz"
    with wasm.open("rb") as original:
        if original.read(4) != b"\0asm":
            raise ValueError(f"Invalid WebAssembly module: {wasm}")

    # Let the HTML shell supply a module already compiled from the download stream.
    engine = engine_js.read_text(encoding="utf-8")
    engine = replace_once(engine, "Engine.load = function (basePath, size)",
                          "Engine.load = function (basePath, size, module)")
    engine = replace_once(engine, "preloader.loadPromise(`${loadPath}.wasm`, size, true)",
                          "module ? Promise.resolve(module) : preloader.loadPromise(`${loadPath}.wasm`, size, true)")
    engine = replace_once(engine, "new Response(response.clone().body,",
                          "response instanceof WebAssembly.Module ? response : new Response(response.clone().body,")
    engine = replace_once(engine, "if (typeof (WebAssembly.instantiateStreaming) !== 'undefined') {",
                          "if (r instanceof WebAssembly.Module) {\n"
                          "\t\t\t\t\tconst module = r;\n"
                          "\t\t\t\t\tWebAssembly.instantiate(module, imports).then(instance => done({ instance, module }));\n"
                          "\t\t\t\t} else if (typeof (WebAssembly.instantiateStreaming) !== 'undefined') {")

    html = page.read_text(encoding="utf-8")
    marker = "const compressedWasmSize = 0;"
    if html.count(marker) != 1:
        raise ValueError("The export must use the project's Web shell.")
    with wasm.open("rb") as original, compressed_wasm.open("wb") as output:
        with gzip.GzipFile(filename="", fileobj=output, mode="wb", compresslevel=9, mtime=0) as compressed:
            shutil.copyfileobj(original, compressed)

    engine_js.write_text(engine, encoding="utf-8")
    page.write_text(replace_once(html, marker,
                                 f"const compressedWasmSize = {compressed_wasm.stat().st_size};"), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="directory of a fresh Web export")
    prepare_release(parser.parse_args().directory)
