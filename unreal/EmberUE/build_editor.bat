@echo off
REM ============================================================
REM  余烬 EMBER · UE5 工程编译脚本
REM  用法：双击或在终端运行  build_editor.bat
REM  依赖：引擎已装到 D:\Epic Games\UE_5.6，VS2022 + Windows SDK 已装
REM ============================================================

setlocal
set "PROJECT=D:\EmberUE\EmberUE.uproject"
set "ENGINE=D:\Epic Games\UE_5.6"
set "UBT=%ENGINE%\Engine\Binaries\DotNET\UnrealBuildTool\UnrealBuildTool.exe"

if not exist "%UBT%" (
    echo [ERROR] 找不到 UnrealBuildTool: %UBT%
    echo 请确认引擎已安装到 %ENGINE%
    exit /b 1
)

echo [1/2] 生成 Visual Studio 工程文件...
"%UBT%" -projectfiles -project="%PROJECT%" -game -engine -progress
if errorlevel 1 (
    echo [ERROR] 生成工程文件失败
    exit /b 1
)

echo [2/2] 编译 Development Editor Win64...
"%UBT%" EmberUEEditor Win64 Development -project="%PROJECT%" -waitmutex -NoHotReload
if errorlevel 1 (
    echo [ERROR] 编译失败，请查看上方错误
    exit /b 1
)

echo [OK] 编译完成。可用以下命令启动编辑器：
echo "%ENGINE%\Engine\Binaries\Win64\UnrealEditor.exe" "%PROJECT%"
endlocal
