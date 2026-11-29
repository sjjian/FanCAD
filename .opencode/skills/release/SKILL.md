---
name: Release
description: 发布 FanCAD Release：先询问版本号，跑 analyze 与全部单测，再更新 pubspec.yaml 和 changelog_latest.md，最后提交并打 tag。Use when the user mentions 发布、release、打 tag、版本号、changelog、发版。
---

# 发布 Release

按顺序做，不要跳步，不要并行改文件。

1. 先询问版本号（例如 `0.2.0`），停下来等用户回答。未得到版本号之前不要改文件、不要提交、不要打 tag。
2. 得到版本号之后、改任何文件之前，先跑分析和单测，与 CI 一致：
   - `flutter analyze`
   - `dart test pkg/fancad_core`
   - `dart test pkg/fancad_ai`
   - `dart test pkg/fancad_updater`
   - `flutter test`
   五项都通过才能继续。任一失败就中止：不要改 `pubspec.yaml`、不要改 changelog、不要提交、不要打 tag。把失败摘要告诉用户，问是否先修复，然后停下来等用户回答。
3. 检查通过之后：
   - 只改根目录 `pubspec.yaml` 的 `version:`。不带 `v` 前缀，也不要构建号，写成 `<version>`（例如 `0.2.0`），不要写成 `0.2.0+1`。不要改 `pkg/` 下各包的 pubspec。
   - 用上一个 tag 到当前 `HEAD` 之间的提交，重写 `changelog_latest.md`。先看该文件的历史版本，沿用同样的英文格式。没有条目的小节整节省略。

写 changelog：

- 格式与历史版本一致：`##  Features ✨`、`## Improvements 🛠`，条目用 `*`。
- 无关紧要的小变更不写，例如打包、CI、README、子模块同步、文案或样式微调。
- 本版本新功能自己的缺陷修复不单独写，并进该功能即可。只记录已有功能上的修复。

```markdown
##  Features ✨
* Added snap to grid.

## Improvements 🛠
* Fixed line selection so a click picks the nearest edge.
```

4. 只把这两个文件放进一次提交，说明用 `release <version>`。不要顺手提交其他改动。
5. 在这个新 commit 上打 tag `<version>`，不带 `v` 前缀，例如版本 `0.2.0` 对应 tag `0.2.0`。tag 必须指向刚才的提交。不要 push，除非用户明确要求。
