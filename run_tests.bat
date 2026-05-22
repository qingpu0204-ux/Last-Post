@echo off
cd /d D:\Claude-Code-Game-Studios-main\Claude-Code-Game-Studios-main
echo 搜索 Godot 可执行文件...
for /r C:\Users\韩青璞 %%f in (Godot*.exe) do (
    echo 找到: %%f
    goto :found
)
echo 未找到 Godot
goto :end

:found
echo 使用: %%f
"%%f" --headless --ignoreHeadlessMode -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests

:end
pause
