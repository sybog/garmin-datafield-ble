# AGENTS.md

## 构建

- 构建真相源：`.vscode/tasks.json` 的 `build: device (arc-<product>)`（`Cmd+Shift+B`）。
- 本机配置来自 `.env` 的 `CONNECTIQ_SDK`、`DEV_KEY`（已 gitignore，模板见 `.env.example`）。
- 产物命名：`bin/arc-<product id>.prg`。

## 单元测试

- 测试须通过 strict 类型检查（`-l 3`）编译。
- 不可实例化的类型用 `as` 强转伪造。
