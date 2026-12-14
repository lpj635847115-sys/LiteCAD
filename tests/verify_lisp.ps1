<#
.SYNOPSIS
  LiteCAD 静态语法与跨文件一致性自动校验脚本
.DESCRIPTION
  1. 词法扫描所有 .lsp 文件：验证括号 () 配对平衡、字符串闭合、块注释闭合；
  2. 词法扫描所有 .dcl 文件：验证花括号 {} 配对平衡、字符串闭合；
  3. 跨文件一致性检查：验证 DCL 面板中所有按钮 key 与 LiteCAD.lsp 映射表及各模块 c: 命令定义 100% 对应。
#>

$ErrorActionPreference = "Stop"
$rootDir = Split-Path -Parent $PSScriptRoot
$hasError = $false

function Test-LispSyntax {
    param([string]$FilePath)
    $text = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)
    $len = $text.Length
    $i = 0
    $line = 1
    $depth = 0
    $inString = $false
    $inLineComment = $false
    $inBlockComment = $false
    $openStack = [System.Collections.Generic.Stack[int]]::new()

    while ($i -lt $len) {
        $ch = $text[$i]
        $next = if (($i + 1) -lt $len) { $text[$i + 1] } else { [char]0 }

        if ($ch -eq "`n") {
            $line++
            $inLineComment = $false
            $i++
            continue
        }

        if ($inLineComment) {
            $i++
            continue
        }

        if ($inBlockComment) {
            if ($ch -eq '|' -and $next -eq ';') {
                $inBlockComment = $false
                $i += 2
                continue
            }
            $i++
            continue
        }

        if ($inString) {
            if ($ch -eq '\') {
                $i += 2
                continue
            }
            if ($ch -eq '"') {
                $inString = $false
            }
            $i++
            continue
        }

        # 非注释、非字符串状态
        if ($ch -eq ';' -and $next -eq '|') {
            $inBlockComment = $true
            $i += 2
            continue
        }
        if ($ch -eq ';') {
            $inLineComment = $true
            $i++
            continue
        }
        if ($ch -eq '"') {
            $inString = $true
            $strStartLine = $line
            $i++
            continue
        }
        if ($ch -eq '(') {
            $depth++
            $openStack.Push($line)
        }
        elseif ($ch -eq ')') {
            $depth--
            if ($depth -lt 0) {
                Write-Host "[FAIL] $FilePath : 第 $line 行出现多余右括号 ')'" -ForegroundColor Red
                return $false
            }
            [void]$openStack.Pop()
        }
        $i++
    }

    if ($inString) {
        Write-Host "[FAIL] $FilePath : 字符串未闭合（起始于第 $strStartLine 行）" -ForegroundColor Red
        return $false
    }
    if ($inBlockComment) {
        Write-Host "[FAIL] $FilePath : 块注释 ';|' 未闭合" -ForegroundColor Red
        return $false
    }
    if ($depth -ne 0) {
        $unclosedLine = $openStack.Peek()
        Write-Host "[FAIL] $FilePath : 括号未闭合，剩余深度 $depth（最后未闭合左括号在第 $unclosedLine 行）" -ForegroundColor Red
        return $false
    }

    Write-Host "[PASS] LISP 语法与括号平衡检查通过: $(Split-Path $FilePath -Leaf)" -ForegroundColor Green
    return $true
}

function Test-DclSyntax {
    param([string]$FilePath)
    $text = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)
    $len = $text.Length
    $i = 0
    $line = 1
    $braceDepth = 0
    $inString = $false
    $inLineComment = $false

    while ($i -lt $len) {
        $ch = $text[$i]
        $next = if (($i + 1) -lt $len) { $text[$i + 1] } else { [char]0 }

        if ($ch -eq "`n") {
            $line++
            $inLineComment = $false
            $i++
            continue
        }
        if ($inLineComment) { $i++; continue }
        if ($inString) {
            if ($ch -eq '\') { $i += 2; continue }
            if ($ch -eq '"') { $inString = $false }
            $i++
            continue
        }
        if ($ch -eq '/' -and $next -eq '/') {
            $inLineComment = $true
            $i += 2
            continue
        }
        if ($ch -eq '"') {
            $inString = $true
            $i++
            continue
        }
        if ($ch -eq '{') { $braceDepth++ }
        elseif ($ch -eq '}') {
            $braceDepth--
            if ($braceDepth -lt 0) {
                Write-Host "[FAIL] $FilePath : 第 $line 行出现多余 '}'" -ForegroundColor Red
                return $false
            }
        }
        $i++
    }

    if ($inString -or ($braceDepth -ne 0)) {
        Write-Host "[FAIL] $FilePath : DCL 字符串或花括号未闭合 (depth=$braceDepth)" -ForegroundColor Red
        return $false
    }
    Write-Host "[PASS] DCL 界面语法与花括号检查通过: $(Split-Path $FilePath -Leaf)" -ForegroundColor Green
    return $true
}

Write-Host "=== 1. 执行 AutoLISP 源码词法与括号平衡检查 ==="
$srcFiles = @(Get-ChildItem (Join-Path $rootDir "src") -Filter "*.lsp")
$lspFiles = @(Get-Item (Join-Path $rootDir "LiteCAD.lsp")) + $srcFiles
$definedCommands = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($f in $lspFiles) {
    if (-not (Test-LispSyntax -FilePath $f.FullName)) {
        $hasError = $true
    }
    $raw = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
    $matches = [regex]::Matches($raw, '\(\s*defun\s+c:([A-Za-z0-9_-]+)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    foreach ($m in $matches) {
        $cmdKey = $m.Groups[1].Value.ToUpperInvariant()
        if (-not $definedCommands.Add($cmdKey)) {
            Write-Host "[FAIL] 检测到重复定义的公开命令: c:$cmdKey (文件: $($f.Name))" -ForegroundColor Red
            $hasError = $true
        }
    }
}

Write-Host "`n=== 2. 执行 DCL 对话框语法检查 ==="
$dclPath = Join-Path $rootDir "ui\litecad.dcl"
if (-not (Test-DclSyntax -FilePath $dclPath)) {
    $hasError = $true
}

Write-Host "`n=== 3. 执行跨文件命令、模块覆盖与面板按钮一致性校验 ==="
$dclContent = [System.IO.File]::ReadAllText($dclPath, [System.Text.Encoding]::UTF8)
$loaderContent = [System.IO.File]::ReadAllText((Join-Path $rootDir "LiteCAD.lsp"), [System.Text.Encoding]::UTF8)
$bundleScriptContent = [System.IO.File]::ReadAllText((Join-Path $rootDir "scripts\build_bundle.ps1"), [System.Text.Encoding]::UTF8)

# 校验 src/ 下每个模块是否均被 LiteCAD.lsp 与 build_bundle.ps1 纳入加载/打包
foreach ($sf in $srcFiles) {
    $modName = $sf.Name
    if ($loaderContent -notmatch [regex]::Escape("src\\$modName")) {
        Write-Host "[FAIL] 模块 src/$modName 未在 LiteCAD.lsp 的加载列表中注册" -ForegroundColor Red
        $hasError = $true
    }
    if ($bundleScriptContent -notmatch [regex]::Escape("src\$modName")) {
        Write-Host "[FAIL] 模块 src/$modName 未在 scripts/build_bundle.ps1 的打包列表中注册" -ForegroundColor Red
        $hasError = $true
    }
}

$dclKeys = [regex]::Matches($dclContent, 'key\s*=\s*"cmd_([A-Za-z0-9_-]+)"') | ForEach-Object { $_.Groups[1].Value.ToUpperInvariant() }

foreach ($cmdName in $dclKeys) {
    if (-not $definedCommands.Contains($cmdName)) {
        Write-Host "[FAIL] DCL 按钮 cmd_$cmdName 未找到对应的 (defun c:$cmdName ...)" -ForegroundColor Red
        $hasError = $true
    }
    if ($loaderContent -notmatch "cmd_$cmdName") {
        Write-Host "[FAIL] DCL 按钮 cmd_$cmdName 未在 LiteCAD.lsp 的 cmd-map 中绑定" -ForegroundColor Red
        $hasError = $true
    }
    if ($bundleScriptContent -notmatch "cmd_$cmdName") {
        Write-Host "[FAIL] DCL 按钮 cmd_$cmdName 未在 scripts/build_bundle.ps1 的内嵌 cmd-map 中绑定" -ForegroundColor Red
        $hasError = $true
    }
}

# 若 dist/ 中存在 UTF-8 单文件构建产物，顺带执行词法括号检查
$distDir = Join-Path $rootDir "dist"
if (Test-Path $distDir) {
    $utf8Bundles = Get-ChildItem -Path $distDir -Filter "*LiteCAD_AllInOne.lsp" -ErrorAction SilentlyContinue
    foreach ($bf in $utf8Bundles) {
        Write-Host "`n=== 4. 执行单文件便携包词法与括号平衡检查 ==="
        if (-not (Test-LispSyntax -FilePath $bf.FullName)) {
            $hasError = $true
        }
    }
}

Write-Host "`n已注册公开命令总数: $($definedCommands.Count) -> $($definedCommands -join ', ')"
Write-Host "DCL 面板绑定功能按钮数: $($dclKeys.Count)"

if ($hasError) {
    Write-Host "`n[校验未通过] 请修复上述错误后重试！" -ForegroundColor Red
    exit 1
} else {
    Write-Host "`n[全部校验通过] 所有 LISP/DCL 源码语法平衡且命令映射 100% 一致！" -ForegroundColor Cyan
    exit 0
}
