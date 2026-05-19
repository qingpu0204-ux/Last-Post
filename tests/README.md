# Test Infrastructure

**Engine**: Godot 4.6
**Test Framework**: GdUnit4（已安装到 `addons/gdUnit4/`，git clone 方式）
**CI**: `.github/workflows/tests.yml`
**Setup date**: 2026-05-19

## Directory Layout

```
tests/
  unit/                 # 单元测试（公式 / 状态机 / 纯逻辑）
  integration/          # 集成测试（跨系统 / 存档往返）
  smoke/                # /smoke-check 关键路径清单
  evidence/             # 截图与人工签字证据
  gdunit4_runner.gd     # 文档锚点（实际入口见下方）
```

## 安装方式（已完成）

由于 AssetLib 暂时搜不到 GdUnit4，本项目采用 git clone 方式安装：

```powershell
git clone --depth 1 --branch master https://github.com/MikeSchulze/gdUnit4.git temp_gdunit
mkdir -p addons
Copy-Item -Recurse temp_gdunit/addons/gdUnit4 addons/
Remove-Item -Recurse -Force temp_gdunit
```

后续启用：
1. 打开 Godot → Project → Project Settings → Plugins → 勾选 `gdUnit4`
2. 重启编辑器
3. 编辑器内会出现 GdUnit4 Inspector 面板

## 运行测试

### 编辑器内（推荐日常用）
打开 GdUnit4 Inspector → 右键 `tests/` 目录 → Run Tests

### 命令行（headless）

Windows：
```powershell
addons\gdUnit4\runtest.cmd --godot_binary "C:\path\to\Godot.exe" -a tests/unit -a tests/integration
```

Linux/Mac/CI：
```bash
addons/gdUnit4/runtest.sh --godot_binary /path/to/godot -a tests/unit -a tests/integration
```

或者直接调 CmdTool：
```bash
godot --headless -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit -a tests/integration
```

## 测试命名

- **文件**：`[system]_[feature]_test.gd`
- **函数**：`test_[scenario]_[expected]`
- **示例**：`route_planning_cost_test.gd` → `test_base_route_returns_expected_cost()`

## Story 类型 → 测试证据

| Story 类型 | 必需证据 | 位置 |
|---|---|---|
| Logic | 自动化单元测试 — 必须通过 | `tests/unit/[system]/` |
| Integration | 集成测试 或 playtest 文档 | `tests/integration/[system]/` |
| Visual/Feel | 截图 + lead 签字 | `tests/evidence/` |
| UI | 人工走查文档 或 交互测试 | `tests/evidence/` |
| Config/Data | smoke check 通过 | `production/qa/smoke-*.md` |

## CI

每次推送到 `main` 和每个 PR 自动跑测试。失败阻塞合并。
配置：`.github/workflows/tests.yml`（用 `MikeSchulze/gdUnit4-action@v1`）

## 写第一个测试

`tests/unit/route_planning/route_planning_cost_test.gd`：

```gdscript
extends GdUnitTestSuite

func test_base_route_returns_expected_cost() -> void:
	# Arrange
	var route := RoutePlanner.new()
	# Act
	var cost := route.calculate_cost([0, 1, 2])
	# Assert
	assert_int(cost).is_equal(3)
```

更多 API：https://mikeschulze.github.io/gdUnit4/
