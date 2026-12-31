#!/usr/bin/env bash
#
# jsoup 1.16 起移除了 Connection.sslSocketFactory(SSLSocketFactory)：
#   jsoup 1.15 是最后一个还带这个方法的版本，1.16+ 直接删掉（改用自建 HttpConnection/SSLContext）。
# mangaLegado 里有 3 处 jsoup 风格的调用：
#     Jsoup.connect(urlStr)
#         .sslSocketFactory(SSLHelper.unsafeSSLSocketFactory)   <-- 1.16+ 不存在
#         .timeout(...)
# 编译期就报：
#     Unresolved reference 'sslSocketFactory' on receiver of type 'Connection'
#
# 但宿主 app 用的是 jsoup 1.18~1.23，运行时根本没有这个方法，所以"把编译期 jsoup 降到 1.15"
# 只会把编译错误换成运行期 NoSuchMethodError。这里直接删掉这一行（放弃"信任所有证书"的
# 附加行为，jsoup 用默认 SSL 上下文，公共站点不受影响）。
#
# 注意区分：OkHttp 的 OkHttpClient.Builder.sslSocketFactory(factory, trustManager) 是两参数
# 调用，在 OkHttp 4/5 里仍然存在，不能一起删。

set -u

[ -d mangaLegado ] || { echo "[012] 跳过: 没有 mangaLegado"; exit 0; }

python3 - <<'PY'
import os, re

# 只匹配 jsoup 的单参数调用：.sslSocketFactory(SSLHelper.unsafeSSLSocketFactory)
pat = re.compile(r'(?m)^[ \t]*\.sslSocketFactory\(\s*SSLHelper\.unsafeSSLSocketFactory\s*\)[ \t]*\r?\n')
done = []

for r, dirs, files in os.walk('mangaLegado'):
    for fn in files:
        if not fn.endswith('.kt'):
            continue
        fp = os.path.join(r, fn)
        s = open(fp, encoding='utf-8', errors='replace').read()
        if 'sslSocketFactory(SSLHelper.unsafeSSLSocketFactory)' not in s:
            continue
        new, n = pat.subn('', s)
        if n:
            open(fp, 'w', encoding='utf-8').write(new)
            done.append((fp, n))

if done:
    for fp, n in done:
        print(f'[012] 删除 jsoup 旧 API 调用 {n} 处: {fp}')
else:
    print('[012] 没有需要处理的 jsoup sslSocketFactory 调用')
PY

# 抽样确认
f="mangaLegado/src/main/java/io/legado/app/help/JsExtensions.kt"
if [ -f "$f" ]; then
    echo "[012] 抽样 $f:"
    grep -n "Jsoup.connect" "$f" | head -3
    grep -n "sslSocketFactory" "$f" | head -3
fi

exit 0
