# ITToolBox · 信息技术工具箱

一个基于 Windows 批处理（BAT）的轻量级命令行工具箱。纯脚本实现，无需安装、无需管理员权限，双击即可运行；采用模块化架构，新增功能只需新增一个模块文件并在注册表登记。

当前版本：v0.1.0（主菜单框架 + 五个板块骨架）

## 快速开始

双击 `ITToolBox.bat`，或在命令行执行：

```bat
ITToolBox.bat
```

## 交互约定

| 操作 | 说明 |
| --- | --- |
| `↑` / `↓` | 在同级菜单项之间移动选中 |
| `Enter` | 确认并进入选中项 |
| `1` – `9` | 直接选中对应编号并进入 |
| `Esc` / `←` | 返回上一级菜单 |
| `Home` / `End` | 跳到首项 / 末项 |
| `q` | 退出当前菜单层 |

标准输入被重定向（如在脚本或 CI 中调用）时，按键读取不可用，程序自动退化为"输入编号后回车"的行输入模式，功能保持完整。

## 目录结构

```
ITToolBox/
├─ ITToolBox.bat          入口：初始化环境 → 载入注册表 → 主菜单循环
├─ lib/
│  ├─ core.bat            核心库：终端能力探测、配色变量、暂停与提示
│  ├─ ui.bat              界面库：菜单渲染、页面头部、分隔线
│  ├─ input.bat           输入库：读取单键并归一化为标记
│  ├─ readkey.ps1         按键读取助手（input.bat 的内部实现）
│  ├─ menu.bat            菜单引擎：渲染 → 读键 → 更新选中 → 回传结果
│  └─ registry.bat        板块注册表：主菜单的唯一数据源
├─ modules/
│  ├─ system.bat          系统信息
│  ├─ network.bat         网络工具
│  ├─ files.bat           文件工具
│  ├─ dev.bat             开发辅助
│  └─ settings.bat        设置与关于
└─ README.md
```

## 架构分层

四层结构，依赖方向单向向下，界面层与业务层完全解耦：

1. **入口层**（`ITToolBox.bat`）：只做三件事——初始化环境、载入注册表、循环调度模块。
2. **核心库**（`core.bat`）：终端能力探测（是否支持 ANSI 转义）、配色变量下发、通用提示。不支持 ANSI 时所有配色变量为空，界面自动退化为纯文本，不会输出转义残码。
3. **菜单引擎**（`menu.bat` + `ui.bat` + `input.bat`）：与具体业务无关的通用交互组件。任何层级只要声明 `IT_MENU_*` 数组即可获得完整的键盘导航能力。
4. **业务模块**（`modules\*.bat`）：只负责声明菜单项和执行动作，不关心如何读键、如何绘制。

### 数据约定

主菜单由 `lib\registry.bat` 描述：

```bat
set "IT_MENU_COUNT=6"
set "IT_MENU_1_NAME=系统信息"
set "IT_MENU_1_DESC=系统版本 / 硬件概况 / 环境变量"
set "IT_TARGET_1=modules\system.bat"
```

`IT_TARGET_n` 为空表示不跳转，填 `:Quit` 表示退出工具箱。

### 模块返回约定

`menu.bat :Run` 执行后回传两个变量：

- `IT_MENU_SEL`：选中项序号（从 1 开始）
- `IT_MENU_RESULT`：`OK` 表示确认，`BACK` 表示返回上一级

## 新增一个板块

1. 在 `modules\` 下新建脚本，按下列模板编写：

```bat
@echo off
set "IT_MENU_TITLE=我的板块"
set "IT_MENU_HINT=一句话说明"
set "IT_MENU_COUNT=2"
set "IT_MENU_1_NAME=功能一"
set "IT_MENU_1_DESC=功能说明"
set "IT_MENU_2_NAME=返回主菜单"
set "IT_MENU_2_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="2" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 我的板块 / 功能一
echo.
echo   这里写具体逻辑
call "%IT_LIB%\core.bat" :Wait
goto :Main
```

2. 在 `lib\registry.bat` 中追加 `IT_MENU_n_NAME` / `IT_MENU_n_DESC` / `IT_TARGET_n`，并把 `IT_MENU_COUNT` 加一。

无需改动入口脚本、菜单引擎或界面库。

## 编码与实现约束

- **文件编码：GBK（代码页 936），行尾 CRLF。** 入口脚本启动时执行 `chcp 936`，退出时恢复原代码页。批处理文件必须与 cmd 解析器使用的代码页一致，否则中文字符会导致解析器字节偏移错位（表现为把注释行当成命令执行）。用编辑器修改后请确认仍为 GBK + CRLF。
- **`menu.bat` 与 `input.bat` 不做 `setlocal` 隔离。** `setlocal`/`endlocal` 会把子调用写入的变量回滚到进入前的快照，导致循环内的状态（如按键脚本）被清空。因此这两个文件统一使用 `IT_` 前缀的全局变量，并由入口脚本统一开启延迟展开。
- **括号块内不要用 `%VAR%` 取块内刚赋的值**：`%VAR%` 在块解析阶段就已展开，此时仍是旧值；同理 `endlocal & set "X=!V!"` 也不成立，`endlocal` 会先关掉延迟展开。`input.bat` 因此用 `goto` 组织分支，保证逐行解析。
- 按键读取依赖 Windows 自带的 PowerShell（Windows 10 及以上默认存在）。`input.bat` 是唯一的按键入口，若日后需要更低延迟，可替换为原生小程序，其余代码无需改动。

## 自动化测试

`input.bat` 提供按键注入通道，便于无人值守回归：

```bat
set "IT_INPUT_SCRIPT=146"
ITToolBox.bat
```

`146` 表示依次按下 `1`、`4`、`6`；映射为 `u`=上、`d`=下、`e`=回车、`b`=返回、`1-9`=数字。脚本耗尽后自动回到真实键盘输入。

## 已知限制与后续计划

- 每按一次方向键会启动一次 PowerShell 读取按键，单次开销约 0.1–0.2 秒。这是纯批处理实现方向键导航的固有代价，必要时可用原生小程序替换 `input.bat` 的内部实现。
- 端口探测、批量重命名仍为占位功能，待实现。
- 二级菜单暂未分页，单层菜单超过 9 项时会失去数字直选（方向键仍可用）。
