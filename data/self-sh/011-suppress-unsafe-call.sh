#!/usr/bin/env bash
#
# mangaLegado 的源码是在 OkHttp 3/4 早期写的，里面大量直接解引用可空类型：
#     response.body.bytes()      // OkHttp 4+ 里 Response.body 的类型是 ResponseBody?
#     newResponse.body.string()
# 在 Kotlin 2.x（K2 编译器）下这是 error：
#     Kotlin compiler: UNSAFE_CALL
#     Unsafe call on receiver of nullable type 'ResponseBody?'
#     Only safe (?.) or non-null asserted (!!.) calls are allowed on a nullable receiver
#
# 这些代码在 OkHttp 3 下是"平台类型"所以能编过；升级到 OkHttp 4/5 之后就编不过了。
# 而 mihon / komikku / TachiyomiSY / TachiyomiS97 的 catalog 全都是 OkHttp 4/5。
#
# 修法：在文件级抑制 UNSAFE_CALL 诊断（不改代码语义，运行时 body 为空才会 NPE，
# 与 OkHttp 3 时代的隐式非空假设一致）。
#
# 关键细节：有些文件本来就有 @file:Suppress(...)，而 @file:Suppress 不是 repeatable
# annotation，再加一条会报
#     Kotlin compiler: REPEATED_ANNOTATION / This annotation is not repeatable
# 所以这里必须"合并进已有的注解"，而不是插入新的一行。

set -u

dir="mangaLegado"
if [ ! -d "$dir" ]; then
    echo "[011] 跳过: 没有 $dir"
    exit 0
fi

python3 - "$dir" <<'PY'
import os, re, sys

root = sys.argv[1]
WANT = ['UNSAFE_CALL', 'UNNECESSARY_NOT_NULL_ASSERTION']
MARK = '// [011] OkHttp 4+ 把 Response.body 变成可空类型，源码沿用 3.x 的隐式非空假设'

total = merged = added = 0
for r, dirs, files in os.walk(root):
    for fn in sorted(files):
        if not fn.endswith('.kt'):
            continue
        fp = os.path.join(r, fn)
        total += 1
        s = open(fp, encoding='utf-8', errors='replace').read()
        if 'UNSAFE_CALL' in s:
            continue
        if MARK in s:
            continue

        # 把 WANT 合并进所有已存在的 @file:Suppress("...") 里
        def repl(m):
            inner = m.group(1)
            have = set(re.findall(r'"([^"]+)"', inner))
            add = [w for w in WANT if w not in have]
            if not add:
                return m.group(0)
            return '@file:Suppress(%s, %s)' % (
                inner, ', '.join('"%s"' % a for a in add))

        new = re.sub(r'@file:Suppress\(([^)]*)\)', repl, s)

        if new != s:
            new = MARK + '\n' + new
            merged += 1
        elif '@file:Suppress' in s:
            # 理论上不会走到（上面的正则已覆盖），留个兜底：不动，避免重复注解
            continue
        else:
            new = MARK + '\n@file:Suppress(%s)\n' % ', '.join('"%s"' % w for w in WANT) + s
            added += 1

        open(fp, 'w', encoding='utf-8').write(new)

print(f'[011] mangaLegado 的 .kt 文件 {total} 个：合并进已有 @file:Suppress 的 {merged} 个，'
      f'新增注解的 {added} 个')

sample = os.path.join(root, 'src/main/java/eu/kanade/tachiyomi/extension/zh/mangalegado/BaseMangaLegado.kt')
if os.path.exists(sample):
    print('[011] 抽样 BaseMangaLegado.kt 前 3 行:')
    for line in open(sample, encoding='utf-8').read().splitlines()[:3]:
        print('    ' + line)
PY

exit 0
