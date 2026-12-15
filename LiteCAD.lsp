;;; ============================================================================
;;; LiteCAD - 轻量化开源 CAD 效率插件工具箱
;;; 文件: LiteCAD.lsp (主加载入口)
;;; 理念: 去繁就简、100% 纯明文源码、免安装无黑盒、不污染原生快捷键
;;; 兼容: AutoCAD 2008~2026 / 中望 CAD (ZWCAD) / 浩辰 CAD (GstarCAD)
;;; 协议: MIT License
;;;
;;; 快速上手:
;;;   1. 将 LiteCAD.lsp 直接拖入 CAD 绘图窗口（或输入 APPLOAD 加载）；
;;;   2. 在命令行输入 LC 回车，即可打开可视化效率总控面板；
;;;   3. 输入 LCHELP 可在命令行查看全部 35 个精选命令速查表；
;;;   4. 空白图输入 LCDEMO 可 1 秒生成全功能体验样图，输入 LCALIAS 可开关短别名。
;;; ============================================================================

(vl-load-com)

(setq *lc:version* "1.2.0")

;; 提取文件完整路径所在的目录（保留末尾反斜杠）
(defun lc:dir-of-file (filepath / dir)
  (if filepath
    (progn
      (setq dir (vl-filename-directory filepath))
      (if (and dir (/= dir ""))
        (if (member (substr dir (strlen dir) 1) '("\\" "/"))
          dir
          (strcat dir "\\")
        )
        nil
      )
    )
    nil
  )
)

;; 智能定位 LiteCAD 项目根目录（支持搜索路径查找、注册表记忆与首次引导定位）
(defun lc:resolve-root-dir ( / found reg-dir picked)
  (cond
    ;; 1. 当前会话已解析且核心文件存在
    ((and *lc:root-dir* (vl-file-systime (strcat *lc:root-dir* "src\\core.lsp")))
      *lc:root-dir*
    )
    ;; 2. 已加入 CAD 支持文件搜索路径
    ((and (setq found (findfile "LiteCAD.lsp"))
          (setq found (lc:dir-of-file found))
          (vl-file-systime (strcat found "src\\core.lsp"))
     )
      (setq *lc:root-dir* found)
    )
    ;; 3. 读取上次成功加载时自动记忆的目录
    ((and (setq reg-dir (vl-registry-read "HKEY_CURRENT_USER\\Software\\LiteCAD" "RootDir"))
          (vl-file-systime (strcat reg-dir "src\\core.lsp"))
     )
      (setq *lc:root-dir* reg-dir)
    )
    ;; 4. 当前图纸所在目录恰好为插件目录
    ((vl-file-systime (strcat (getvar "DWGPREFIX") "src\\core.lsp"))
      (setq *lc:root-dir* (getvar "DWGPREFIX"))
    )
    ;; 5. 首次从任意目录直接拖入时，弹窗定位一次并永久记忆路径
    (T
      (princ "\n[LiteCAD] 首次直接拖入加载，请选择一次 LiteCAD.lsp 所在位置（后续将自动记忆）...")
      (setq picked (getfiled "首次定位 LiteCAD.lsp 文件位置（仅需一次）" "LiteCAD.lsp" "lsp" 0))
      (if (and picked (setq found (lc:dir-of-file picked)))
        (progn
          (vl-registry-write "HKEY_CURRENT_USER\\Software\\LiteCAD" "RootDir" found)
          (setq *lc:root-dir* found)
        )
        nil
      )
    )
  )
  ;; 若成功解析根目录，同步写入注册表记忆
  (if *lc:root-dir*
    (vl-registry-write "HKEY_CURRENT_USER\\Software\\LiteCAD" "RootDir" *lc:root-dir*)
  )
  *lc:root-dir*
)

;; 依次加载所有子模块源码
(defun lc:load-modules ( / root modules rel full ok-all err)
  (setq root (lc:resolve-root-dir))
  (if (not root)
    (progn
      (princ "\n[LiteCAD 错误] 未能定位插件目录，加载已取消。")
      nil
    )
    (progn
      (setq modules
        '(
          "src\\core.lsp"
          "src\\layer_clean.lsp"
          "src\\text_num.lsp"
          "src\\stat_table.lsp"
          "src\\draw_dim.lsp"
          "src\\sheet_catalog.lsp"
          "src\\block_topo.lsp"
          "src\\ux_tools.lsp"
        )
        ok-all T
      )
      (foreach rel modules
        (setq full (strcat root rel))
        (if (not (findfile full))
          (progn
            (princ (strcat "\n[LiteCAD 错误] 缺少模块文件: " full))
            (setq ok-all nil)
          )
          (progn
            (setq err (vl-catch-all-apply 'load (list full)))
            (if (vl-catch-all-error-p err)
              (progn
                (princ (strcat "\n[LiteCAD 错误] 加载模块失败 (" rel "): " (vl-catch-all-error-message err)))
                (setq ok-all nil)
              )
            )
          )
        )
      )
      ok-all
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 总控命令: LC —— 打开 LiteCAD 可视化效率面板
;;; ----------------------------------------------------------------------------
(defun c:LC ( / dcl-path dcl-id chosen cmd-map pair fn)
  (setq dcl-path
    (cond
      ((and *lc:root-dir* (findfile (strcat *lc:root-dir* "ui\\litecad.dcl")))
        (strcat *lc:root-dir* "ui\\litecad.dcl")
      )
      ((findfile "litecad.dcl"))
      (T nil)
    )
  )
  (if (not dcl-path)
    (progn
      (princ "\n[LiteCAD 提示] 未找到 ui\\litecad.dcl 界面文件，已自动为您打印命令行速查表：")
      (c:LCHELP)
    )
    (progn
      (setq dcl-id (load_dialog dcl-path))
      (if (< dcl-id 0)
        (princ (strcat "\n[LiteCAD 错误] 无法加载对话框文件: " dcl-path))
        (if (not (new_dialog "litecad_main_dialog" dcl-id))
          (progn
            (unload_dialog dcl-id)
            (princ "\n[LiteCAD 错误] 对话框定义 litecad_main_dialog 初始化失败。")
          )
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
            ;; 为每个功能按钮绑定点击动作：记录目标函数并安全关闭对话框后再执行图面交互
            (foreach pair cmd-map
              (action_tile
                (car pair)
                (strcat "(setq chosen '" (vl-symbol-name (cdr pair)) ")(done_dialog 1)")
              )
            )
            (action_tile "cancel" "(done_dialog 0)")
            (start_dialog)
            (unload_dialog dcl-id)
            ;; 对话框完全卸载后，调用用户点选的交互式命令
            (if (and chosen (setq fn (eval chosen)))
              (vl-catch-all-apply fn nil)
            )
          )
        )
      )
    )
  )
  (princ)
)

;;; ----------------------------------------------------------------------------
;;; 辅助命令: LCHELP —— 在命令行输出分类命令速查卡片
;;; ----------------------------------------------------------------------------
(defun c:LCHELP ()
  (textscr)
  (princ "\n======================================================================")
  (princ (strcat "\n  LiteCAD 轻量化 CAD 效率插件工具箱 v" *lc:version* "  (输入 LC 打开图形面板)"))
  (princ "\n======================================================================")
  (princ "\n 【一、图层控制与图纸急救】")
  (princ "\n   LCZ          一键 Z 轴归零（拍平图纸，解决无法倒角/修剪/斜交测距）")
  (princ "\n   LCPURGE      图纸深度瘦身（清零长线、空文字及复制卡顿元凶 RegApps）")
  (princ "\n   LCLOFF       点选对象极速关闭所在图层（支持连续点选）")
  (princ "\n   LCLISO       框选对象隔离图层（隐藏其余无关图层）")
  (princ "\n   LCLON        一键全开并解冻所有图层")
  (princ "\n   LCLMRG       点选源图层对象一键归并至目标图层")
  (princ "\n   LCLCUR       点选对象一键将其所在图层设为当前图层（支持连续点选）")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【二、文字排版、编号与深度编辑】")
  (princ "\n   LCNUM        智能递增编号刷（保留前导零，支持替换文字或连续布点）")
  (princ "\n   LCSUM        框选图面数值文字一键求和、均值统计并写入结果")
  (princ "\n   LCCALC       图面数字/标高批量加减乘除（保留原前后缀与正负号）")
  (princ "\n   LCALIGN      独立文字极速左/中/右对齐与竖向等距排列")
  (princ "\n   LCAFFIX      框选文字批量添加统一前缀与后缀")
  (princ "\n   LCTCOPY      文字内容刷（点选源文字刷向目标文字，保留目标位置与格式）")
  (princ "\n   LCTJOIN      零碎单行/多行文字按阅读顺序一键智能合并")
  (princ "\n   LCFIND       框选区域或全图文字/块属性极速批量查找替换")
  (princ "\n   LCTHT        框选文字批量统一字高（单行/多行文字）")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【三、工程算量与 Excel 双向互通】")
  (princ "\n   LCSTAT       框选综合算量汇总（统计数量/长度/面积，制表或导 CSV）")
  (princ "\n   LCT2CSV      CAD“假表格”智能识别行列还原导出 Excel (CSV)")
  (princ "\n   LCCSV2T      读取本地 CSV 表格直接在图面生成原生矢量表格")
  (princ "\n   LCCRD        多段线顶点/点坐标批量提取、拐点编号与导表")
  (princ "\n   LCIMPCRD     读取 CSV 坐标文件批量展点、标点号并自动连多段线")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【四、快速绘图与标注增强】")
  (princ "\n   LCAREA       闭合多段线/圆/填充一键居中标注面积与周长")
  (princ "\n   LCCEN        圆/弧/矩形框一键生成标准红色十字中心线")
  (princ "\n   LCDIMALIGN   参差不齐的线性/斜向尺寸标注一键拉齐")
  (princ "\n   LCBOX        框选复杂图形一键生成最小外包络矩形框（支持外扩）")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【五、图框目录与批量拆图】")
  (princ "\n   LCCAT        多图框自动按行列排序并生成《图纸目录》（制表+导CSV）")
  (princ "\n   LCSPLIT      多图框按“序号_图号_图名”一键批量拆分为独立 DWG 文件")
  (princ "\n   LCBATCHATTR  跨多张图框批量修改指定块属性（如日期/版次/项目名）")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【六、图块维护与拓扑修复】")
  (princ "\n   LCBLKBASE    原位修改图块基点并自动补偿全图同名块（图面零偏移）")
  (princ "\n   LCBLKREP     图块批量原位替换（完整保留坐标/比例/角度与同名属性）")
  (princ "\n   LCJ          框选散碎直线、圆弧与多段线一键智能连接为多段线")
  (princ "\n   LCOVER       一键清除完全重合的冗余线段、圆弧与重复文字")
  (princ "\n   LCGAP        闭合边界缺口红圈检查器（一眼揪出 HATCH 填充漏气点）")
  (princ "\n----------------------------------------------------------------------")
  (princ "\n 【上手体验与快捷配置】")
  (princ "\n   LCDEMO       在空白图一键生成六大分区全功能交互测试样图")
  (princ "\n   LCALIAS      开关 12 个零冲突两字母极速短别名（自动记忆偏好）")
  (princ "\n======================================================================\n")
  (princ)
)

;; 启动时自动执行模块加载、按需恢复短别名并打印欢迎提示
(if (lc:load-modules)
  (progn
    (if (fboundp 'lc:auto-restore-aliases)
      (lc:auto-restore-aliases)
    )
    (princ
      (strcat
        "\n>> LiteCAD v" *lc:version*
        " 加载成功！输入 [LC] 打开面板，[LCDEMO] 生成体验样图，[LCHELP] 查命令。 <<"
      )
    )
  )
)

(princ)
