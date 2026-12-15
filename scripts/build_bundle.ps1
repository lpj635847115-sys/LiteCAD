<#
.SYNOPSIS
  LiteCAD 单文件合并与旧版 CAD 编码转换构建脚本
.DESCRIPTION
  将 src/*.lsp 与 ui/litecad.dcl 合并打包至 dist/ 目录下的单文件独立版（免子目录即拖即用），
  并可选导出 GBK (CP936) 编码版本以兼容 AutoCAD 2020 及更早版本。
  导出的打包产物文件自动按实际写入完成时间标记 YYYYMMDD_HHMM_ 前缀。
#>

param(
    [switch]$IncludeGbk
)

$ErrorActionPreference = "Stop"
$rootDir = Split-Path -Parent $PSScriptRoot
$distDir = Join-Path $rootDir "dist"

if (-not (Test-Path $distDir)) {
    New-Item -ItemType Directory -Path $distDir | Out-Null
}

# 清理 dist 中旧的同源打包残留文件
Get-ChildItem -Path $distDir -Filter "*LiteCAD_AllInOne*.lsp" -ErrorAction SilentlyContinue | Remove-Item -Force

$dclLines = Get-Content -Path (Join-Path $rootDir "ui\litecad.dcl") -Encoding UTF8
$escapedDcl = foreach ($line in $dclLines) {
    $escaped = $line.Replace('\', '\\').Replace('"', '\"')
    "    `"$escaped`""
}

$moduleFiles = @(
    "src\core.lsp",
    "src\layer_clean.lsp",
    "src\text_num.lsp",
    "src\stat_table.lsp",
    "src\draw_dim.lsp",
    "src\sheet_catalog.lsp",
    "src\block_topo.lsp",
    "src\ux_tools.lsp"
)

$sb = [System.Text.StringBuilder]::new()
[void]$sb.AppendLine(";;; ============================================================================")
[void]$sb.AppendLine(";;; LiteCAD - 单文件独立便携版 (All-In-One Bundle)")
[void]$sb.AppendLine(";;; 说明: 已内嵌全部核心模块与 DCL 面板，单个文件直接拖入 CAD 即可完整使用")
[void]$sb.AppendLine(";;; 协议: MIT License")
[void]$sb.AppendLine(";;; ============================================================================")
[void]$sb.AppendLine("")

foreach ($rel in $moduleFiles) {
    $content = Get-Content -Path (Join-Path $rootDir $rel) -Raw -Encoding UTF8
    [void]$sb.AppendLine($content)
    [void]$sb.AppendLine("")
}

$embeddedLoader = @"
(setq *lc:version* "1.2.0")

;; 动态生成临时 DCL 文件并打开可视化效率面板
(defun c:LC ( / tmp-dcl fp dcl-id chosen cmd-map pair fn)
  (setq tmp-dcl (vl-filename-mktemp "litecad_ui" nil ".dcl"))
  (setq fp (open tmp-dcl "w"))
  (foreach line
    (list
$($escapedDcl -join "`r`n")
    )
    (write-line line fp)
  )
  (close fp)
  (setq dcl-id (load_dialog tmp-dcl))
  (if (>= dcl-id 0)
    (if (new_dialog "litecad_main_dialog" dcl-id)
      (progn
        (setq chosen nil)
        (setq cmd-map
          '(
            ("cmd_LCZ"         . c:LCZ)
            ("cmd_LCPURGE"     . c:LCPURGE)
            ("cmd_LCLOFF"      . c:LCLOFF)
            ("cmd_LCLISO"      . c:LCLISO)
            ("cmd_LCLON"       . c:LCLON)
            ("cmd_LCLMRG"      . c:LCLMRG)
            ("cmd_LCLCUR"      . c:LCLCUR)
            ("cmd_LCNUM"       . c:LCNUM)
            ("cmd_LCSUM"       . c:LCSUM)
            ("cmd_LCCALC"      . c:LCCALC)
            ("cmd_LCALIGN"     . c:LCALIGN)
            ("cmd_LCAFFIX"     . c:LCAFFIX)
            ("cmd_LCTCOPY"     . c:LCTCOPY)
            ("cmd_LCTJOIN"     . c:LCTJOIN)
            ("cmd_LCFIND"      . c:LCFIND)
            ("cmd_LCTHT"       . c:LCTHT)
            ("cmd_LCSTAT"      . c:LCSTAT)
            ("cmd_LCT2CSV"     . c:LCT2CSV)
            ("cmd_LCCSV2T"     . c:LCCSV2T)
            ("cmd_LCCRD"       . c:LCCRD)
            ("cmd_LCIMPCRD"    . c:LCIMPCRD)
            ("cmd_LCAREA"      . c:LCAREA)
            ("cmd_LCCEN"       . c:LCCEN)
            ("cmd_LCDIMALIGN"  . c:LCDIMALIGN)
            ("cmd_LCBOX"       . c:LCBOX)
            ("cmd_LCCAT"       . c:LCCAT)
            ("cmd_LCSPLIT"     . c:LCSPLIT)
            ("cmd_LCBATCHATTR" . c:LCBATCHATTR)
            ("cmd_LCBLKBASE"   . c:LCBLKBASE)
            ("cmd_LCBLKREP"    . c:LCBLKREP)
            ("cmd_LCJ"         . c:LCJ)
            ("cmd_LCOVER"      . c:LCOVER)
            ("cmd_LCGAP"       . c:LCGAP)
            ("cmd_LCDEMO"      . c:LCDEMO)
            ("cmd_LCALIAS"     . c:LCALIAS)
            ("cmd_LCHELP"      . c:LCHELP)
          )
        )
        (foreach pair cmd-map
          (action_tile
            (car pair)
            (strcat "(setq chosen '" (vl-symbol-name (cdr pair)) ")(done_dialog 1)")
          )
        )
        (action_tile "cancel" "(done_dialog 0)")
        (start_dialog)
        (unload_dialog dcl-id)
        (vl-file-delete tmp-dcl)
        (if (and chosen (setq fn (eval chosen)))
          (vl-catch-all-apply fn nil)
        )
      )
      (progn
        (unload_dialog dcl-id)
        (vl-file-delete tmp-dcl)
      )
    )
  )
  (princ)
)

(defun c:LCHELP ()
  (textscr)
  (princ "\n[LiteCAD v1.2.0 单文件版] 35个核心命令: LC(面板) | LCZ, LCPURGE, LCLOFF, LCLISO, LCLON, LCLMRG, LCLCUR | LCNUM, LCSUM, LCCALC, LCALIGN, LCAFFIX, LCTCOPY, LCTJOIN, LCFIND, LCTHT | LCSTAT, LCT2CSV, LCCSV2T, LCCRD, LCIMPCRD | LCAREA, LCCEN, LCDIMALIGN, LCBOX | LCCAT, LCSPLIT, LCBATCHATTR | LCBLKBASE, LCBLKREP, LCJ, LCOVER, LCGAP | LCDEMO, LCALIAS\n")
  (princ)
)

(if (fboundp 'lc:auto-restore-aliases)
  (lc:auto-restore-aliases)
)
(princ "\n>> LiteCAD v1.2.0 单文件版加载成功！输入 [LC] 打开面板，[LCDEMO] 生成测试样图。 <<")
(princ)
"@

[void]$sb.AppendLine($embeddedLoader)

$tempOut = Join-Path $distDir "_tmp_bundle.lsp"
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($tempOut, $sb.ToString(), $utf8NoBom)

$mtime = (Get-Item $tempOut).LastWriteTime.ToString("yyyyMMdd_HHmm")
$finalUtf8 = Join-Path $distDir "${mtime}_LiteCAD_AllInOne.lsp"
Move-Item -Path $tempOut -Destination $finalUtf8 -Force
Write-Output "Built UTF-8 bundle: $finalUtf8"

if ($IncludeGbk) {
    $tempGbk = Join-Path $distDir "_tmp_bundle_gbk.lsp"
    if ("System.Text.CodePagesEncodingProvider" -as [type]) {
        [System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance)
    }
    $gbk = [System.Text.Encoding]::GetEncoding(936)
    [System.IO.File]::WriteAllText($tempGbk, $sb.ToString(), $gbk)
    $mtimeGbk = (Get-Item $tempGbk).LastWriteTime.ToString("yyyyMMdd_HHmm")
    $finalGbk = Join-Path $distDir "${mtimeGbk}_LiteCAD_AllInOne_ANSI.lsp"
    Move-Item -Path $tempGbk -Destination $finalGbk -Force
    Write-Output "Built GBK/ANSI bundle: $finalGbk"
}
