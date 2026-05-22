#!/bin/bash
echo "搜索 Godot 可执行文件..."
find /c/Users/韩青璞 -maxdepth 6 -name "Godot*.exe" -type f 2>/dev/null | head -10
echo ""
echo "搜索完成。"
