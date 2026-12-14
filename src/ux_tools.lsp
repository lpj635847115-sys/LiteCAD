;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/ux_tools.lsp
;;; 说明: 体验增强模块 —— 一键生成全功能演示测试样图 & 可选两字母极速短别名开关
;;; 包含命令: LCDEMO, LCALIAS
;;; ============================================================================

;; 精选 12 个与 CAD 原生快捷键零冲突的两字母极速短别名映射表
(setq *lc:alias-table*
  '(
    ("ZZ" . ("c:LCZ"      "一键 Z 轴归零 (拍平图纸)"))
    ("QQ" . ("c:LCPURGE"  "图纸深度瘦身 (清卡顿垃圾)"))
    ("GG" . ("c:LCLOFF"   "点选对象极速关层"))
    ("II" . ("c:LCLISO"   "框选对象隔离图层"))
    ("KK" . ("c:LCLON"    "一键全开并解冻图层"))
    ("NN" . ("c:LCNUM"    "智能递增编号刷"))
    ("QH" . ("c:LCSUM"    "框选数字文字一键求和"))
    ("BG" . ("c:LCT2CSV"  "CAD 假表格智能导出 Excel"))
    ("TJ" . ("c:LCSTAT"   "框选综合算量汇总"))
    ("MJ" . ("c:LCAREA"   "闭合区域标注面积周长"))
    ("LJ" . ("c:LCJ"      "散碎线段一键连多段线"))
    ("CF" . ("c:LCSPLIT"  "多图框一键批量拆图"))
  )
)

;; 动态启用所有两字母短别名命令
(defun lc:apply-aliases (save-reg / pair short target-sym)
  (foreach pair *lc:alias-table*
    (setq short      (car pair)
          target-sym (read (cadr pair))
    )
    (eval
      (list 'defun (read (strcat "c:" short)) '()
        (list target-sym)
      )
    )
  )
  (setq *lc:aliases-enabled* T)
  (if save-reg
    (vl-registry-write "HKEY_CURRENT_USER\\Software\\LiteCAD" "EnableAliases" "1")
  )
  T
)

;; 卸载已启用的两字母短别名命令
(defun lc:remove-aliases (save-reg / pair)
  (foreach pair *lc:alias-table*
    (set (read (strcat "c:" (car pair))) nil)
  )
  (setq *lc:aliases-enabled* nil)
  (if save-reg
    (vl-registry-write "HKEY_CURRENT_USER\\Software\\LiteCAD" "EnableAliases" "0")
  )
  T
)

;; 启动时按用户上次偏好自动静默恢复短别名状态
(defun lc:auto-restore-aliases ( / flag)
  (setq flag (vl-registry-read "HKEY_CURRENT_USER\\Software\\LiteCAD" "EnableAliases"))
  (if (= flag "1")
    (lc:apply-aliases nil)
  )
  (princ)
)

;; 打印两字母短别名对照表
(defun lc:print-alias-table ( / pair)
  (princ "\n------------------------------------------------------------")
  (princ (strcat "\n  LiteCAD 两字母短别名状态: " (if *lc:aliases-enabled* "[已启用]" "[未启用]")))
  (princ "\n------------------------------------------------------------")
  (foreach pair *lc:alias-table*
    (princ (strcat "\n   " (car pair) "  ->  " (substr (cadr pair) 3) "   (" (caddr pair) ")"))
  )
  (princ "\n------------------------------------------------------------\n")
)

;;; ----------------------------------------------------------------------------
;;; 命令 26 (v1.2): LCALIAS —— 可选两字母极速短别名开关（零冲突且自动记忆偏好）
;;; ----------------------------------------------------------------------------
(defun c:LCALIAS ( / *error* mode)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (initget "On Off List")
  (setq mode (getkword "\n[LCALIAS 快捷短别名] 请选择 [启用两字母短命令(On)/关闭短命令(Off)/查看映射表(List)] <List>: "))
  (if (not mode) (setq mode "List"))
  (cond
    ((= mode "On")
      (lc:apply-aliases T)
      (lc:print-alias-table)
      (princ "\n[LCALIAS 完成] 已启用 12 个零冲突两字母短命令，并已自动记忆下次启动生效。")
    )
    ((= mode "Off")
      (lc:remove-aliases T)
      (princ "\n[LCALIAS 完成] 已关闭所有两字母短命令，仅保留标准 LC 前缀命令。")
    )
    (T
      (lc:print-alias-table)
    )
  )
  (lc:end-session)
)

;; 内部辅助：为演示样图绘制分区外框与标题引导说明
(defun lc:demo-zone (x y w h title tip)
  (lc:make-rect (list x y) (list (+ x w) (+ y h)) 8)
  (lc:make-text (list (+ x 40.0) (+ y h -75.0)) title 42.0 nil 2)
  (lc:make-text (list (+ x 40.0) (+ y h -130.0)) tip 26.0 nil 3)
)

;; 内部辅助：确保演示用的偏心基点示例图块 LC_DEMO_VALVE 存在
(defun lc:ensure-demo-block ( / blocks blk-def)
  (setq blocks (vla-get-Blocks (lc:acdoc)))
  (if (not (tblsearch "BLOCK" "LC_DEMO_VALVE"))
    (progn
      ;; 故意将图形偏离局部原点 (350, 220)，方便直观体验 LCBLKBASE 原位改基点
      (setq blk-def (vla-Add blocks (vlax-3d-point '(0.0 0.0 0.0)) "LC_DEMO_VALVE"))
      (vla-AddCircle blk-def (vlax-3d-point '(350.0 220.0 0.0)) 95.0)
      (vla-AddLine blk-def (vlax-3d-point '(255.0 220.0 0.0)) (vlax-3d-point '(445.0 220.0 0.0)))
      (vla-AddLine blk-def (vlax-3d-point '(350.0 125.0 0.0)) (vlax-3d-point '(350.0 315.0 0.0)))
    )
  )
  "LC_DEMO_VALVE"
)

;; 内部辅助：创建演示样图中的三维 Z≠0 线段
(defun lc:make-line-3d (p1 p2 color)
  (entmakex
    (list
      '(0 . "LINE")
      (cons 8 (getvar "CLAYER"))
      (cons 10 p1)
      (cons 11 p2)
      (cons 62 color)
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 27 (v1.2): LCDEMO —— 一键生成六大分区交互测试样图（30秒上手体验全套功能）
;;; ----------------------------------------------------------------------------
(defun c:LCDEMO ( / *error* base ox oy zw zh gap space blk-name
                    x1 y1 x2 y2 x3 y3 x4 y4 x5 y5 x6 y6
                    r c tx ty row-data cell-w cell-h)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO" "OSMODE"))
  (setq base (getpoint "\n[LCDEMO 测试样图] 请点击测试样图左下角放置点（直接回车默认放在原点 0,0）: "))
  (if (not base) (setq base '(0.0 0.0 0.0)))
  (setvar "OSMODE" 0)

  (setq ox    (car base)
        oy    (cadr base)
        zw    2400.0
        zh    1500.0
        gap   200.0
        space (lc:active-space)
  )

  ;; 六大分区坐标网格 (3 列 × 2 行)
  (setq x1 ox                   y1 (+ oy zh gap)
        x2 (+ ox zw gap)        y2 (+ oy zh gap)
        x3 (+ ox (* 2 (+ zw gap))) y3 (+ oy zh gap)
        x4 ox                   y4 oy
        x5 (+ ox zw gap)        y5 oy
        x6 (+ ox (* 2 (+ zw gap))) y6 oy
  )

  ;; 顶部总标题
  (lc:make-text
    (list ox (+ y1 zh 120.0))
    "LiteCAD 全功能交互体验测试样图（输入 LC 打开面板即可按分区实测全部命令）"
    85.0 nil 4
  )

  ;; --------------------------------------------------------------------------
  ;; 分区 1: Z轴归零 (LCZ) + 重线与重字清理 (LCOVER)
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x1 y1 zw zh
    "1. 图纸急救测试区"
    "实测命令: LCZ (拍平Z=500标高线) | LCOVER (清除3条重合线与重复文字)"
  )
  ;; 带 Z=500 的非平面线段
  (lc:make-line-3d (list (+ x1 160.0) (+ y1 860.0) 500.0) (list (+ x1 1060.0) (+ y1 860.0) 500.0) 1)
  (lc:make-line-3d (list (+ x1 160.0) (+ y1 680.0) 0.0)   (list (+ x1 1060.0) (+ y1 680.0) 320.0) 1)
  (lc:make-text (list (+ x1 160.0) (+ y1 910.0)) "带 Z=500 标高线（用 LCZ 一键归零）" 32.0 nil 1)
  ;; 故意叠加的 3 条完全重合直线（含正反向）与 2 个完全重合文字
  (lc:make-line (list (+ x1 160.0) (+ y1 360.0)) (list (+ x1 1160.0) (+ y1 360.0)) 5 nil)
  (lc:make-line (list (+ x1 1160.0) (+ y1 360.0)) (list (+ x1 160.0) (+ y1 360.0)) 5 nil)
  (lc:make-line (list (+ x1 160.0) (+ y1 360.0)) (list (+ x1 1160.0) (+ y1 360.0)) 5 nil)
  (lc:make-text (list (+ x1 160.0) (+ y1 410.0)) "此处叠加了3条重合线与2个重合文字（用 LCOVER 清理）" 30.0 nil 5)
  (lc:make-text (list (+ x1 160.0) (+ y1 410.0)) "此处叠加了3条重合线与2个重合文字（用 LCOVER 清理）" 30.0 nil 5)

  ;; --------------------------------------------------------------------------
  ;; 分区 2: 缺口检查 (LCGAP) + 一键连线 (LCJ) + 面积与中心线 (LCAREA / LCCEN)
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x2 y2 zw zh
    "2. 拓扑修复与几何标注测试区"
    "实测命令: LCGAP (揪出右上角断口) | LCJ (零散线连多段线) | LCAREA / LCCEN"
  )
  ;; 左半：故意在右上角留出 18 单位微断口的 4 条散碎直线
  (lc:make-line (list (+ x2 180.0) (+ y2 280.0)) (list (+ x2 980.0) (+ y2 280.0)) 7 nil)
  (lc:make-line (list (+ x2 980.0) (+ y2 280.0)) (list (+ x2 980.0) (+ y2 982.0)) 7 nil)
  (lc:make-line (list (+ x2 962.0) (+ y2 1000.0)) (list (+ x2 180.0) (+ y2 1000.0)) 7 nil)
  (lc:make-line (list (+ x2 180.0) (+ y2 1000.0)) (list (+ x2 180.0) (+ y2 280.0)) 7 nil)
  (lc:make-text (list (+ x2 220.0) (+ y2 620.0)) "散碎轮廓(右上角有缺口)" 30.0 nil 7)
  ;; 右半：闭合矩形 + 标准圆（测试 LCAREA 与 LCCEN）
  (lc:make-rect (list (+ x2 1220.0) (+ y2 280.0)) (list (+ x2 2120.0) (+ y2 820.0)) 3)
  (entmakex (list '(0 . "CIRCLE") (cons 8 (getvar "CLAYER")) (cons 10 (list (+ x2 1670.0) (+ y2 1060.0) 0.0)) '(40 . 180.0) '(62 . 4)))

  ;; --------------------------------------------------------------------------
  ;; 分区 3: 文字编号、求和、改标高、对齐、碎字合并与内容刷
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x3 y3 zw zh
    "3. 文字排版与数值计算测试区"
    "实测命令: LCCALC / LCSUM / LCNUM / LCALIGN / LCTJOIN / LCTCOPY / LCFIND"
  )
  ;; 标高文字组（测试 LCCALC 统一 +0.300）
  (lc:make-text (list (+ x3 160.0) (+ y3 1020.0)) "EL +3.600m"  36.0 nil 2)
  (lc:make-text (list (+ x3 230.0) (+ y3 910.0))  "EL +7.200m"  36.0 nil 2)
  (lc:make-text (list (+ x3 120.0) (+ y3 800.0))  "EL +10.800m" 36.0 nil 2)
  ;; 面积数值文字组（测试 LCSUM 求和与 LCALIGN 对齐）
  (lc:make-text (list (+ x3 980.0)  (+ y3 1020.0)) "S=45.50m2" 36.0 nil 4)
  (lc:make-text (list (+ x3 1090.0) (+ y3 910.0))  "S=62.30m2" 36.0 nil 4)
  (lc:make-text (list (+ x3 930.0)  (+ y3 800.0))  "S=28.20m2" 36.0 nil 4)
  ;; 待改号文字组（测试 LCNUM 递增排号）
  (lc:make-text (list (+ x3 160.0) (+ y3 520.0)) "J-00" 38.0 nil 6)
  (lc:make-text (list (+ x3 460.0) (+ y3 520.0)) "J-00" 38.0 nil 6)
  (lc:make-text (list (+ x3 760.0) (+ y3 520.0)) "J-00" 38.0 nil 6)
  ;; 零碎单行文字组（测试 LCTJOIN 一键合并）
  (lc:make-text (list (+ x3 160.0) (+ y3 280.0)) "总建" 38.0 nil 3)
  (lc:make-text (list (+ x3 340.0) (+ y3 280.0)) "筑面" 38.0 nil 3)
  (lc:make-text (list (+ x3 520.0) (+ y3 280.0)) "积:"  38.0 nil 3)
  (lc:make-text (list (+ x3 660.0) (+ y3 280.0)) "136.0m2" 38.0 nil 3)

  ;; --------------------------------------------------------------------------
  ;; 分区 4: CAD“假表格”转 Excel (LCT2CSV) + 道路红线坐标提取 (LCCRD)
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x4 y4 zw zh
    "4. 假表格导出与坐标提取测试区"
    "实测命令: LCT2CSV (框选左侧假表格导出Excel) | LCCRD (选右侧折线提坐标)"
  )
  (setq row-data
    '(
      ("编号" "构件名称" "规格型号" "数量")
      ("M1"   "防火门"   "FM1021"   "12")
      ("C1"   "塑钢窗"   "C1518"    "24")
      ("V1"   "蝶阀"     "DN150"    "8")
    )
    cell-w 270.0
    cell-h 140.0
    r 0
  )
  (lc:make-rect (list (+ x4 140.0) (+ y4 460.0)) (list (+ x4 140.0 (* 4 cell-w)) (+ y4 460.0 (* 4 cell-h))) 7)
  (foreach row row-data
    (setq c 0
          ty (+ y4 460.0 (* (- 3 r) cell-h) (* 0.5 cell-h))
    )
    (if (> r 0)
      (lc:make-line (list (+ x4 140.0) (+ y4 460.0 (* (- 4 r) cell-h)))
                    (list (+ x4 140.0 (* 4 cell-w)) (+ y4 460.0 (* (- 4 r) cell-h))) 8 nil)
    )
    (foreach cell row
      (setq tx (+ x4 140.0 (* c cell-w) (* 0.5 cell-w)))
      (lc:make-text (list tx ty) cell 32.0 T (if (= r 0) 3 7))
      (setq c (1+ c))
    )
    (setq r (1+ r))
  )
  (setq c 1)
  (while (< c 4)
    (lc:make-line (list (+ x4 140.0 (* c cell-w)) (+ y4 460.0))
                  (list (+ x4 140.0 (* c cell-w)) (+ y4 460.0 (* 4 cell-h))) 8 nil)
    (setq c (1+ c))
  )
  ;; 右侧 4 顶点道路折线（测试 LCCRD 与 LCSTAT）
  (entmakex
    (list
      '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (getvar "CLAYER")) '(62 . 1)
      '(100 . "AcDbPolyline") '(90 . 4) '(70 . 0)
      (cons 10 (list (+ x4 1420.0) (+ y4 360.0)))
      (cons 10 (list (+ x4 1680.0) (+ y4 880.0)))
      (cons 10 (list (+ x4 2020.0) (+ y4 720.0)))
      (cons 10 (list (+ x4 2180.0) (+ y4 1080.0)))
    )
  )

  ;; --------------------------------------------------------------------------
  ;; 分区 5: 偏心图块原位改基点 (LCBLKBASE) + 标注拉齐 (LCDIMALIGN) + 综合算量 (LCSTAT)
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x5 y5 zw zh
    "5. 图块维护与标注拉齐测试区"
    "实测命令: LCBLKBASE (点选圆阀改基点至圆心不跑位) | LCDIMALIGN | LCSTAT"
  )
  (setq blk-name (lc:ensure-demo-block))
  (vla-InsertBlock space (vlax-3d-point (list (+ x5 180.0) (+ y5 760.0) 0.0)) blk-name 1.0 1.0 1.0 0.0)
  (vla-InsertBlock space (vlax-3d-point (list (+ x5 960.0) (+ y5 760.0) 0.0)) blk-name 1.0 1.0 1.0 (* 0.25 pi))
  (vla-InsertBlock space (vlax-3d-point (list (+ x5 1680.0) (+ y5 760.0) 0.0)) blk-name 1.2 1.2 1.0 (* 0.5 pi))
  ;; 3 个高度参差不齐的水平线性标注（测试 LCDIMALIGN）
  (lc:make-line (list (+ x5 240.0) (+ y5 260.0)) (list (+ x5 2040.0) (+ y5 260.0)) 7 nil)
  (vl-catch-all-apply 'vla-AddDimAligned
    (list space (vlax-3d-point (list (+ x5 240.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 840.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 540.0) (+ y5 420.0) 0.0)))
  )
  (vl-catch-all-apply 'vla-AddDimAligned
    (list space (vlax-3d-point (list (+ x5 840.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 1440.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 1140.0) (+ y5 560.0) 0.0)))
  )
  (vl-catch-all-apply 'vla-AddDimAligned
    (list space (vlax-3d-point (list (+ x5 1440.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 2040.0) (+ y5 260.0) 0.0))
                (vlax-3d-point (list (+ x5 1740.0) (+ y5 340.0) 0.0)))
  )

  ;; --------------------------------------------------------------------------
  ;; 分区 6: 多图框《图纸目录》(LCCAT) + 批量拆图 (LCSPLIT)
  ;; --------------------------------------------------------------------------
  (lc:demo-zone x6 y6 zw zh
    "6. 图框目录生成与批量拆图测试区"
    "实测命令: LCCAT (框选下方2张图框生成目录) | LCSPLIT (一键拆成2个独立DWG)"
  )
  ;; 示例图框 1
  (lc:make-rect (list (+ x6 140.0) (+ y6 220.0)) (list (+ x6 1120.0) (+ y6 1120.0)) 4)
  (lc:make-rect (list (+ x6 680.0) (+ y6 220.0)) (list (+ x6 1120.0) (+ y6 460.0)) 7)
  (lc:make-text (list (+ x6 700.0) (+ y6 380.0)) "首层平面布置图" 34.0 nil 2)
  (lc:make-text (list (+ x6 700.0) (+ y6 310.0)) "JS-01" 28.0 nil 7)
  (lc:make-text (list (+ x6 700.0) (+ y6 250.0)) "1:100" 24.0 nil 3)
  (lc:make-rect (list (+ x6 260.0) (+ y6 560.0)) (list (+ x6 620.0) (+ y6 980.0)) 3)
  ;; 示例图框 2
  (lc:make-rect (list (+ x6 1280.0) (+ y6 220.0)) (list (+ x6 2260.0) (+ y6 1120.0)) 4)
  (lc:make-rect (list (+ x6 1820.0) (+ y6 220.0)) (list (+ x6 2260.0) (+ y6 460.0)) 7)
  (lc:make-text (list (+ x6 1840.0) (+ y6 380.0)) "二层平面布置图" 34.0 nil 2)
  (lc:make-text (list (+ x6 1840.0) (+ y6 310.0)) "JS-02" 28.0 nil 7)
  (lc:make-text (list (+ x6 1840.0) (+ y6 250.0)) "1:100" 24.0 nil 3)
  (entmakex (list '(0 . "CIRCLE") (cons 8 (getvar "CLAYER")) (cons 10 (list (+ x6 1640.0) (+ y6 780.0) 0.0)) '(40 . 180.0) '(62 . 3)))

  ;; 视图全显缩放
  (vl-catch-all-apply 'vla-ZoomExtents (list (vlax-get-acad-object)))
  (princ "\n[LCDEMO 完成] 已生成六大分区全功能测试样图！输入 [LC] 打开面板，按每个区域的绿色指引即可快速实测全部命令。")
  (lc:end-session)
)

(princ)
