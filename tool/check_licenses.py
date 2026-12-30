"""对照本次 Flutter 构建目录与通用 Release APK 中的许可。只读，无网络请求。"""

import argparse
from collections import Counter
import gzip
import json
from pathlib import Path
import re
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname
from zipfile import BadZipFile, ZipFile


ROOT = Path(__file__).resolve().parents[1]
ASSETS = "assets/flutter_assets/"
SUPPLEMENT = "docs/licenses/SUPPLEMENT.txt"
SDK_SHARED = {"flutter_localizations", "flutter_test", "flutter_web_plugins"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def normalized(text):
    return " ".join(text.lstrip("\ufeff").split())


def notices(text):
    """Flutter 会把许可正文相同的多个包合并到同一段。"""
    result = {}
    for block in text.replace("\r\n", "\n").split("\n" + "-" * 80 + "\n"):
        names, _, body = block.partition("\n\n")
        for name in names.strip().splitlines():
            result.setdefault(name, set()).add(normalized(body))
    return result


def dependencies():
    # 读取 pub 自动生成的锁文件固定格式。若缩进或字段变化则终止核验。
    lock = (ROOT / "pubspec.lock").read_text("utf-8")
    pairs = re.findall(r'^  (\w+):\n    dependency: "?([^"\n]+)"?$', lock, re.M)
    kinds = Counter(kind for _, kind in pairs)
    require(kinds == {"direct main": 24, "direct dev": 2, "transitive": 94},
            "依赖清单有变化，请复核第三方声明与锁文件")
    config = ROOT / ".dart_tool/package_config.json"
    paths = {}
    for package in json.loads(config.read_text("utf-8"))["packages"]:
        url = urlsplit(urljoin(config.as_uri(), package["rootUri"]))
        require(url.scheme == "file" and not url.netloc, "依赖必须来自本地构建目录")
        paths[package["name"]] = Path(url2pathname(url.path))
    locked = {name for name, _ in pairs}
    require(locked == paths.keys() - {"ebbinghaus_notes"}, "锁文件与本地依赖不一致")
    return {name: paths[name] for name in locked}


def check(apk):
    paths = dependencies()
    sdk = paths["flutter"].parents[1]
    for file in ("LICENSE", SUPPLEMENT):
        require(apk.read(ASSETS + file) == (ROOT / file).read_bytes(), f"资源不一致 {file}")
    extra = normalized((ROOT / SUPPLEMENT).read_text("utf-8"))
    registry = notices(gzip.decompress(apk.read(ASSETS + "NOTICES.Z")).decode("utf-8"))
    for name, root in paths.items():
        if name in SDK_SHARED or name == "sky_engine":
            continue
        license_text = normalized((root / "LICENSE").read_text("utf-8"))
        require(license_text and license_text in registry.get(name, set()),
                f"NOTICES.Z 未覆盖 {name} 的许可")
    engine = notices((paths["sky_engine"] / "LICENSE").read_text("utf-8"))
    require(engine and all(texts <= registry.get(name, set()) for name, texts in engine.items()),
            "Flutter 引擎许可不完整")
    math = paths["flutter_math_fork"] / "lib/katex_fonts"
    for file in [
        sdk / "LICENSE",
        sdk / "bin/cache/artifacts/material_fonts/MaterialIcons_LICENSE.txt",
        math / "LICENSE",
        *(paths["re_highlight"] / "vendor" / name / "LICENSE"
          for name in ("highlight.js", "highlightjs-GN", "highlightjs-vue")),
    ]:
        require(normalized(file.read_text("utf-8")) in extra,
                f"补充文本未覆盖 {file.parent.name}/{file.name}")
    fonts = list((math / "fonts").glob("*.ttf"))
    prefix = ASSETS + "packages/flutter_math_fork/lib/katex_fonts/fonts/"
    expected = {prefix + file.name for file in fonts} | {ASSETS + "fonts/MaterialIcons-Regular.otf"}
    actual = {n for n in apk.namelist() if n.lower().endswith((".ttf", ".otf"))}
    require(len(fonts) == 20 and expected == actual, "APK 字体清单有变化")
    for file in fonts:
        require(apk.read(prefix + file.name) == file.read_bytes(), f"字体有变化 {file.name}")
    template = sdk / "packages/flutter_tools/templates/app/android.tmpl/app/src/main/res"
    icons = list((ROOT / "android/app/src/main/res").glob("mipmap-*/ic_launcher.png"))
    require(len(icons) == 5 and all(
        file.read_bytes() == (template / file.parent.name / file.name).read_bytes()
        for file in icons), "启动图标已变化，请重新核实来源")
    native = {n for n in apk.namelist() if n.endswith("/LICENSE.txt")}
    require(native and all(normalized(apk.read(n).decode("utf-8")) in extra for n in native),
            "补充文本未覆盖 APK 中的原生许可")
    libraries = {"libapp.so", "libdartjni.so", "libdatastore_shared_counter.so",
                 "libflutter.so", "libsqlite3.so"}
    expected = {f"lib/{abi}/{name}" for abi in ("armeabi-v7a", "arm64-v8a", "x86_64")
                for name in libraries}
    require({n for n in apk.namelist() if n.endswith(".so")} == expected,
            "原生库或 ABI 清单有变化，请重新核对")
    print(f"核验通过，共 {len(paths)} 个锁定包、{len(actual)} 个字体、"
          f"{len(icons)} 个启动图标、{len(native)} 项原生许可、{len(expected)} 个原生库文件。")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    args = parser.parse_args()
    try:
        with ZipFile(args.apk) as bundle:
            check(bundle)
    except (BadZipFile, OSError, ValueError, KeyError) as error:
        parser.exit(1, f"许可核验失败，{error}\n")
