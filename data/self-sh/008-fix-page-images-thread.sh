#!/usr/bin/env bash

# 出错退出
# 出错退出
# set -e

export HOME="$(cd "`dirname "$0"`"/..; pwd)"

# 这是 yokai 专属的源码补丁：它假设上游 ExtensionLoader / HttpPageLoader / i18n 的
# 具体代码结构，放到别的上游（mihon / komikku / TachiyomiSY / S97）上会把代码改坏
# （实测 mihon 报 Unresolved reference 'runBlocking'，komikku 报 ExtensionLoader:162）。
# 由仓库变量 PATCH_YOKAI_SRC=true 打开，只有 yokai 自己的仓库会设置。
if [ "${LEGADO_PATCH_YOKAI_SRC:-false}" != "true" ]; then
    echo "[008] 跳过: yokai 专属源码补丁（LEGADO_PATCH_YOKAI_SRC != true）"
    exit 0
fi

 echo "fix page images thread ...."
t_file="app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/HttpPageLoader.kt"
if test -f $t_file ; then

 match=`grep "repeat(" $t_file`
 if [ -z "$match" ]; then
  sed -i '/init {/a \        repeat(10) {' $t_file
  sed -i '/_loadPage(it)/a \        }' $t_file
  echo "fix succ."
 fi
 head -n 60 $t_file
fi
exit 0
