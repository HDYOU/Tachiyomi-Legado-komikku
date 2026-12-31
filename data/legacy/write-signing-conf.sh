#!/usr/bin/env bash
# 【已退役 / 仅供查阅】签名配置现在由 data/init-d/20-signing.init.gradle 用 AGP API 完成，
# 这个脚本的 sed 注入方式非常脆弱（依赖 `android {` 恰好在 app/build.gradle.kts 里的位置和缩进），
# 上游改一次缩进就会把 signingConfigs 插到错误的地方。
# 如无特殊原因不要再调用它。


# 出错退出
# set -e

export HOME="$(cd "`dirname "$0"`"/..; pwd)"

echo "run path: $PWD"


ls -lh app/build.gradle.kts

sed -i '/android {/a \' app/build.gradle.kts
sed -i '/android {/a \    }' app/build.gradle.kts
sed -i '/android {/a \        }' app/build.gradle.kts
sed -i '/android {/a \            storePassword = "12345678"' app/build.gradle.kts
sed -i '/android {/a \            storeFile = file("12345678.jks")' app/build.gradle.kts
sed -i '/android {/a \            keyPassword = "12345678"' app/build.gradle.kts
sed -i '/android {/a \            keyAlias = "12345678"' app/build.gradle.kts
sed -i '/android {/a \        create("keyStore") {' app/build.gradle.kts
sed -i '/android {/a \   signingConfigs {' app/build.gradle.kts


match=$(grep "named(" app/build.gradle.kts)
if [ -n "$match" ]; then
    sed -i '/ named(/a \            signingConfig = signConfig' app/build.gradle.kts
else
    sed -i '/ getByName(/a \            signingConfig = signConfig' app/build.gradle.kts
fi

sed -i '/ buildTypes {/a \        val signConfig = signingConfigs.getByName("keyStore")' app/build.gradle.kts

sed -i 's/signingConfigs.getByName("debug")/signConfig/g' app/build.gradle.kts


##
echo "cat app/build.gradle.kts:"
echo ""
cat app/build.gradle.kts
echo ""

exit 0
