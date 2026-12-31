#!/usr/bin/env bash
#
# 清理 firebase / google-services 相关配置。分两层：
#
# 第一层（对所有上游都做，安全且必要）：
#   - 删掉所有 build.gradle(.kts) 里 plugins {} 块中的 firebase / google-services 行
#     （这些插件需要 google-services.json，CI 里没有真凭据）
#   - 整块删掉 configure<CrashlyticsExtension> {...}（插件没了，留着就是悬空引用，
#     例如 mihon 的 app/build.gradle.kts:111）
#
# 第二层（只有 yokai 自己的仓库做，LEGADO_PATCH_YOKAI_SRC=true）：
#   - 把源码 / 依赖声明里所有含 firebase、Firebase 的行删掉
#     这套"删源码"的补丁只对 yokai 的文件结构成立。放到 mihon / TachiyomiSY 上会把文件
#     删坏，例如：
#       app/src/main/java/exh/log/CrashlyticsPrinter.kt:16
#         Modifier 'override' is not applicable to 'top level function'
#     （类声明那一行含 Firebase 被删掉，只剩 override 悬空）
#
# 不碰 gradle/*.versions.toml：catalog 别名被删会让不在白名单里的模块报
#   Unresolved reference 'firebase'（komikku / mihon 的 telemetry/build.gradle.kts 就是）

set -u

YOKAI="${LEGADO_PATCH_YOKAI_SRC:-false}"

python3 - "$YOKAI" <<'PYEOF'
import os, re, sys

yokai = sys.argv[1] == 'true'

PLUGIN_HINT = re.compile(r'firebase|google\.services|googleServices|google-gms|\bgms\b', re.I)
CRASH_KEYS = [r'configure\s*<\s*CrashlyticsExtension\s*>', r'(?m)^[ \t]*crashlytics\s*\{']

def iter_files(exts):
    for root, dirs, files in os.walk('.'):
        if '/.git' in root or '/build/' in root or root.startswith('./build'):
            continue
        for f in files:
            if f.endswith(exts):
                yield os.path.join(root, f)

def strip_plugin_lines(text):
    """只删 plugins {} 块内命中的行。"""
    out, removed = [], 0
    depth = 0
    in_plugins = False
    for line in text.splitlines(keepends=True):
        stripped = line.strip()
        if re.match(r'^plugins\s*\{', stripped):
            in_plugins, depth = True, 1
            out.append(line)
            continue
        if in_plugins:
            depth += line.count('{') - line.count('}')
            if PLUGIN_HINT.search(line) and not stripped.startswith('//'):
                removed += 1
                if depth <= 0:
                    in_plugins = False
                continue
            if depth <= 0:
                in_plugins = False
        out.append(line)
    return ''.join(out), removed

def drop_block(text, key):
    total = 0
    while True:
        m = re.search(key, text)
        if not m:
            break
        i = text.find('{', m.end())
        if i < 0:
            break
        depth, j = 0, i
        while j < len(text):
            if text[j] == '{':
                depth += 1
            elif text[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        k = text.find('\n', j)
        k = len(text) if k < 0 else k
        text = text[:m.start()] + text[k:]
        total += 1
    return text, total

n_plugin = n_crash = n_src = 0

for fp in iter_files(('.kts', '.gradle')):
    try:
        s = open(fp, encoding='utf-8').read()
    except Exception:
        continue
    orig = s
    s, a = strip_plugin_lines(s)
    n_plugin += a
    for key in CRASH_KEYS:
        s, b = drop_block(s, key)
        n_crash += b
    if s != orig:
        open(fp, 'w', encoding='utf-8').write(s)

if yokai:
    for fp in iter_files(('.kt', '.kts', '.gradle', '.xml', '.pro')):
        try:
            s = open(fp, encoding='utf-8').read()
        except Exception:
            continue
        lines = s.splitlines(keepends=True)
        keep = [l for l in lines if 'firebase' not in l and 'Firebase' not in l]
        if len(keep) != len(lines):
            n_src += len(lines) - len(keep)
            open(fp, 'w', encoding='utf-8').write(''.join(keep))

print(f'[remove-firebase] 第一层: plugins 行 -{n_plugin}, crashlytics 块 -{n_crash}')
print(f'[remove-firebase] 第二层(yokai={yokai}): 源码/声明 firebase 行 -{n_src}')
PYEOF

exit 0
