#!/usr/bin/env bash
#
# 百灵写作 - Flutter 客户端初始化脚本
# 在已安装 Flutter SDK (>= 3.19) 的开发机上运行一次即可
#
# 用途：
#   1. 生成 android/macos/windows/linux 平台目录
#   2. 拉取 pubspec 依赖
#   3. 配置安卓网络权限（允许访问自建 HTTP 服务器）
#
set -e

cd "$(dirname "$0")/frontend"

echo "==> 1/4 生成各平台目录（保留已有的 lib/ 与 pubspec.yaml）"
flutter create . \
  --platforms=android,macos,windows,linux \
  --project-name=bailing_writer \
  --org com.bailing \
  --description "百灵写作 - 跨平台码字软件"

echo "==> 2/4 拉取 Dart 依赖"
flutter pub get

echo "==> 3/4 配置安卓网络权限"
MANIFEST="android/app/src/main/AndroidManifest.xml"
if [ -f "$MANIFEST" ]; then
  # 添加 INTERNET 权限
  grep -q "android.permission.INTERNET" "$MANIFEST" || \
    sed -i 's|<application|<uses-permission android:name="android.permission.INTERNET" />\n    <application|' "$MANIFEST"
  # 允许 HTTP 明文（自建服务器若未启用 HTTPS）
  grep -q "usesCleartextTraffic" "$MANIFEST" || \
    sed -i 's|<application|<application\n        android:usesCleartextTraffic="true"|' "$MANIFEST"
  echo "   已配置 $MANIFEST"
fi

echo "==> 4/4 创建资源目录占位"
mkdir -p assets/images
touch assets/images/.gitkeep

cat <<'TIP'

============================================================
  初始化完成！
============================================================

后续命令（在 frontend/ 目录下）：
  # 安卓真机/模拟器运行
  flutter run -d android

  # 桌面端运行
  flutter run -d macos      # macOS
  flutter run -d windows    # Windows
  flutter run -d linux      # Linux

  # 打包发布
  flutter build apk --release           # 安卓 APK
  flutter build appbundle --release     # 安卓 AAB
  flutter build macos --release
  flutter build windows --release
  flutter build linux --release

提示：
  - 安卓 applicationId 默认为 com.bailing.bailing_writer，如需上架请自行修改
  - 桌面端依赖 sqflite_common_ffi（已在 pubspec 声明），首次运行自动初始化
  - 首次启动 App 需在「设置」里填写服务器地址和 Token
TIP
