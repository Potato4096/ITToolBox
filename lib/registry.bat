@echo off
rem ================================================================
rem  registry.bat - 板块注册表（主菜单的唯一数据源）
rem  接口：call registry.bat :Load
rem  新增板块只需两步：
rem    1) 在此追加 IT_MENU_n_NAME / IT_MENU_n_DESC / IT_TARGET_n
rem    2) 在 modules\ 下新建对应脚本
rem  说明：菜单顺序即 n 的序号；IT_TARGET_n 为空表示不跳转，
rem        填写 :Quit 表示退出工具箱。
rem ================================================================

if /i not "%~1"==":Load" exit /b 0

set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=系统信息"
set "IT_MENU_1_DESC=系统版本 / 硬件概况 / 环境变量"
set "IT_TARGET_1=modules\system.bat"

set "IT_MENU_2_NAME=网络工具"
set "IT_MENU_2_DESC=本机 IP / 连通性测试 / 端口探测"
set "IT_TARGET_2=modules\network.bat"

set "IT_MENU_3_NAME=文件工具"
set "IT_MENU_3_DESC=目录体积统计 / 批量重命名"
set "IT_TARGET_3=modules\files.bat"

set "IT_MENU_4_NAME=开发辅助"
set "IT_MENU_4_DESC=编码与代码页 / 常用命令速查"
set "IT_TARGET_4=modules\dev.bat"

set "IT_MENU_5_NAME=设置与关于"
set "IT_MENU_5_DESC=版本信息 / 快捷键 / 项目说明"
set "IT_TARGET_5=modules\settings.bat"

set "IT_MENU_6_NAME=退出"
set "IT_MENU_6_DESC=关闭工具箱"
set "IT_TARGET_6=:Quit"

exit /b 0
