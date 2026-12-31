#!/usr/bin/env bash

# 出错退出
# set -e

HOME="$(cd "`dirname "$0"`"/..; pwd)"

self_sh_path="$HOME/self-sh"
mkdir -p $self_sh_path
# chmod 777 $self_sh_path/*.sh

# ls -lh "$self_sh_path/*.sh"
ls $self_sh_path

# 必须按文件名排序：002 依赖其它脚本产生的状态，顺序随机会让结果不稳定
# 必须用 bash 跑：002 等脚本用了 bash 语法（数组 / [[ ]] / set -u），
# 原来用 `sh`（Ubuntu 上是 dash）会直接 Syntax error 悄悄失效。
find "$self_sh_path" -type f -name "*.sh" | sort | while read -r file_path; do
    echo "run : $file_path"
    bash "$file_path"
done

exit 0