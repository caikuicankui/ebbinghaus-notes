"""从项目白名单生成可复现的 Android 测试版源码压缩包。仅使用 Python 标准库。"""

import io
from pathlib import Path
import re
import stat
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
FILES = {
    ".gitignore", ".metadata", "AGENTS.md", "CODEX_PROMPT.md", "LICENSE",
    "PRD.md", "README.md", "analysis_options.yaml", "l10n.yaml",
    "CHANGELOG.md", "PRIVACY.md", "CONTRIBUTING.md", "THIRD_PARTY_NOTICES.md",
    ".github/ISSUE_TEMPLATE/bug_report.md", ".github/ISSUE_TEMPLATE/feature_request.md",
    ".github/PULL_REQUEST_TEMPLATE.md", ".github/workflows/android.yml",
    "docs/ARCHITECTURE.md", "docs/licenses/SUPPLEMENT.txt", "tool/check_licenses.py",
    "docs/stage-10/README.md", "docs/stage-10/RELEASE_NOTES.md",
    "pubspec.lock", "pubspec.yaml", "docs/stage-8/test-apk.md", "docs/stage-8/README.md",
    "tool/package_test_source.py", "tool/stage9_sample.dart", "docs/stage-9/README.md",
    "lib/app.dart", "lib/main.dart", "lib/l10n/app_en.arb", "lib/l10n/app_zh.arb",
    "android/.gitignore", "android/app/build.gradle.kts", "android/build.gradle.kts",
    "android/settings.gradle.kts", "android/gradle.properties",
    # Flutter 首次构建时会按这里的版本补齐 Gradle 包装器。
    "android/gradle/wrapper/gradle-wrapper.properties",
    *(f"android/app/src/{variant}/AndroidManifest.xml"
      for variant in ("main", "debug", "profile")),
}
SOURCES = {
    "lib": r"(?:[a-z][a-z0-9_]*/)*[a-z][a-z0-9_]*\.dart",
    "test": r"[a-z][a-z0-9_]*_test\.dart",
    "android/app/src/main/kotlin/org/ebbinghausnotes/ebbinghaus_notes":
        r"[A-Z][a-zA-Z0-9]*\.kt",
    "android/app/src/main/res":
        r"(?:(?:drawable|layout|values|xml)(?:-[a-z0-9]+)?/[a-z0-9_]+\.xml"
        r"|mipmap-(?:m|h|x{1,3}h)dpi/ic_launcher\.png)",
}
PRIVATE = re.compile(
    r"(?<!\w)[a-z]:[\\/][^\s'\"<>]+[\\/]|/(?:users|home)/[^/\s]+/"
    r"|-----BEGIN [A-Z ]*PRIVATE KEY-----|sk-[\w-]{20,}|gh[pousr]_\w{30,}"
    r"|github_pat_\w{30,}|(?:storePassword|keyPassword|sdk\.dir|flutter\.sdk)\s*="
    r"|(?:api_?key|password|token)['\"]?\s*[:=]\s*['\"][\w-]{12,}['\"]",
    re.IGNORECASE,
)


def checked(path):
    """同时拒绝 Windows 目录联接及普通符号链接。"""
    cursor = ROOT
    for part in path.relative_to(ROOT).parts:
        cursor = cursor / part
        info = cursor.lstat()
        if stat.S_ISLNK(info.st_mode) or (
            getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
        ):
            raise ValueError(f"不能打包链接文件或目录 {cursor.relative_to(ROOT)}")
    return path


def source_names():
    names = FILES.copy()
    for folder, rule in SOURCES.items():
        base = checked(ROOT / folder)
        pending = [base]
        included = set()
        while pending:
            for path in pending.pop().iterdir():
                if path.name.startswith("."):
                    continue
                checked(path)
                if path.is_dir():
                    pending.append(path)
                elif re.fullmatch(rule, path.relative_to(base).as_posix()):
                    included.add(path.relative_to(ROOT).as_posix())
        if not included:
            raise ValueError(f"缺少预期源码或资源 {folder}")
        names.update(included)
    return sorted(names)


def package():
    names = source_names()
    archive = io.BytesIO()
    with ZipFile(archive, "w") as bundle:
        for name in names:
            path = checked(ROOT / name)
            if not path.is_file() or path.stat().st_nlink != 1:
                raise ValueError(f"无法确认独立源码文件 {name}")
            content = path.read_bytes()
            if path.suffix != ".png" and PRIVATE.search(content.decode("utf-8-sig")):
                raise ValueError(f"发现本机路径或疑似凭据，请人工核对 {name}")
            # 写入相对路径和固定时间，避免暴露本机文件元数据。
            entry = ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            bundle.writestr(entry, content, compress_type=ZIP_DEFLATED)
    with ZipFile(archive) as bundle:
        if bundle.namelist() != names or bundle.testzip() is not None:
            raise ValueError("源码包校验失败")
    return archive.getvalue()


def main():
    data = package()
    # 版本号与 APK 采用同一个来源，保留旧测试版的配套源码。
    version = re.search(
        r"^version: (\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?)(?:\+\d+)?\s*$",
        (ROOT / "pubspec.yaml").read_text("utf-8"),
        re.MULTILINE,
    )
    if not version:
        raise ValueError("无法读取项目版本号")
    target = ROOT / "build" / "deliverables" / f"Ebbinghaus-{version[1]}-source.zip"
    for folder in [target.parent.parent, target.parent]:
        folder.mkdir(exist_ok=True)
        checked(folder)
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as temp:
        temp.write(data)
    Path(temp.name).replace(target)
    print(f"{target.relative_to(ROOT).as_posix()} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
