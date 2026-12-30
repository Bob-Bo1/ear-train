# Ear Train · 吉他听音训练

用 Flutter 编写的听音和指板练习工具，支持网页和 Android。

- 练单音、音程、和弦，查看答题反馈。
- 在吉他指板上找音，跟着节拍练习换和弦。
- 自定义练习范围，记录本机的练习情况。

## 运行

安装 Flutter（自带的 Dart 版本需满足 pubspec.yaml），进入项目目录执行

```sh
flutter pub get
flutter run -d chrome
```

Android 构建需要 Android SDK，运行 `flutter build apk --debug`。运行测试用 `flutter test`。

麦克风功能需要浏览器或 Android 授权。网页请使用 localhost 或 HTTPS。练习数据在本机保存，清除应用或浏览器数据前请注意备份。

公开版使用独立合成的 88 个单音样本（MIDI 21–108，24 kHz，单声道 16 位小端 PCM，每音 2 秒），音色与自用版有区别。未附带第三方音色库、录音或个人练习记录。
