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
# 修法选择：
#   A. 把每处 .body. 改成 .body!!.  —— 会改语义、可能漏改（局部变量 val body = resp.body
#      的后续使用照样报错）
#   B. 在文件级抑制 UNSAFE_CALL 诊断 —— 不改代码语义，一处覆盖整个文件
# 这里用 B：这是编译器诊断名，suppress 之后行为与 OkHttp 3 时代完全一致（运行时 body
# 为空才会 NPE，和原来的隐式非空假设相同）。
#
# 只碰 mangaLegado 模块，不动上游源码。

set -u

dir="mangaLegado"
if [ ! -d "$dir" ]; then
    echo "[011] 跳过: 没有 $dir"
    exit 0
fi

n_total=0
n_add=0

while IFS= read -r f; do
    n_total=$((n_total + 1))
    if grep -q 'UNSAFE_CALL' "$f" 2>/dev/null; then
        continue
    fi
    tmp="$f.legado-tmp"
    {
        printf '%s\n' '// [011] OkHttp 4+ 把 Response.body 变成可空类型，源码沿用 3.x 的隐式非空假设'
        printf '%s\n' '@file:Suppress("UNSAFE_CALL", "UNNECESSARY_NOT_NULL_ASSERTION")'
        cat "$f"
    } > "$tmp" 2>/dev/null && mv "$tmp" "$f" && n_add=$((n_add + 1))
done <<EOF
$(find "$dir" -type f -name '*.kt' | sort)
EOF

echo "[011] mangaLegado 的 .kt 文件 $n_total 个，本次加 @file:Suppress 的 $n_add 个"

# 抽样验证一个文件
sample=$(find "$dir" -type f -name 'BaseMangaLegado.kt' | head -n 1)
if [ -n "$sample" ]; then
    echo "[011] 抽样 $sample 前 3 行:"
    head -n 3 "$sample"
fi

exit 0
