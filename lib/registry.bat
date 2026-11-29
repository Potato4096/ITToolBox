@echo off
rem ================================================================
rem  registry.bat - 板块注册表（主菜单的唯一数据源）
rem  接口：call registry.bat :Load
rem  新增板块只需两步：
rem    1) 在此追加 IT_MENU_n_NAME / IT_MENU_n_DESC / IT_TARGET_n
rem    2) 在 modules\ 下新建对应脚本
rem  说明：菜单顺序即 n 的序号；IT_TARGET_n 为空表示不跳转，
rem        填写 :Quit 表示退出工具箱。单层最多 9 项（数字键直选）。
rem ================================================================

if /i not "%~1"==":Load" exit /b 0

set "IT_MENU_COUNT=9"

set "IT_MENU_1_NAME=系统信息"
set "IT_MENU_1_DESC=Windows 版本 / 计算机名 / 登录用户 / 环境变量"
set "IT_TARGET_1=modules\system.bat"

set "IT_MENU_2_NAME=硬件配置"
set "IT_MENU_2_DESC=处理器 / 内存 / 硬盘 / 显卡，可直接用于设备登记"
set "IT_TARGET_2=modules\hardware.bat"

set "IT_MENU_3_NAME=机房维护"
set "IT_MENU_3_DESC=结束教学管理软件 / 处理进程 / 放行防火墙"
set "IT_TARGET_3=modules\lab.bat"

set "IT_MENU_4_NAME=网络工具"
set "IT_MENU_4_DESC=本机 IP / MAC 地址 / 连通性测试"
set "IT_TARGET_4=modules\network.bat"

set "IT_MENU_5_NAME=文件工具"
set "IT_MENU_5_DESC=目录体积统计 / 批量重命名"
set "IT_TARGET_5=modules\files.bat"

set "IT_MENU_6_NAME=开发辅助"
set "IT_MENU_6_DESC=编码与代码页 / 常用命令速查"
set "IT_TARGET_6=modules\dev.bat"

set "IT_MENU_7_NAME=电源管理"
set "IT_MENU_7_DESC=关机 / 重启 / 睡眠 / 休眠 / 重启到 BIOS"
set "IT_TARGET_7=modules\power.bat"

set "IT_MENU_8_NAME=设置与关于"
set "IT_MENU_8_DESC=版本信息 / 操作方式 / 运行环境自检"
set "IT_TARGET_8=modules\settings.bat"

set "IT_MENU_9_NAME=退出"
set "IT_MENU_9_DESC=关闭工具箱"
set "IT_TARGET_9=:Quit"

exit /b 0
