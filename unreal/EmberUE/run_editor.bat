@echo off
REM 启动编辑器（编译完成后使用）
setlocal
set "PROJECT=D:\EmberUE\EmberUE.uproject"
set "EDITOR=D:\Epic Games\UE_5.6\Engine\Binaries\Win64\UnrealEditor.exe"
if not exist "%EDITOR%" ( echo [ERROR] 编辑器不存在: %EDITOR% & exit /b 1 )
start "" "%EDITOR%" "%PROJECT%"
endlocal
