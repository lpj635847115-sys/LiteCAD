;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/stat_table.lsp
;;; 说明: 模块三 —— 工程算量分类汇总、CAD“假表格”导出 Excel 与坐标提取
;;; 包含命令: LCSTAT, LCT2CSV, LCCRD
;;; ============================================================================

;; 获取图块对象的真实块名（自动兼容动态块 EffectiveName）
(defun lc:get-block-name (en / obj)
  (setq obj (vlax-ename->vla-object en))
  (if (vlax-property-available-p obj 'EffectiveName)
    (vla-get-EffectiveName obj)
    (vla-get-Name obj)
  )
)

;; 安全获取曲线对象的几何总长度（非曲线返回 0.0）
(defun lc:safe-curve-length (en / ep res)
  (setq ep (vl-catch-all-apply 'vlax-curve-getEndParam (list en)))
  (if (vl-catch-all-error-p ep)
    0.0
    (progn
      (setq res (vl-catch-all-apply 'vlax-curve-getDistAtParam (list en ep)))
      (if (vl-catch-all-error-p res) 0.0 res)
    )
  )
)

;; 安全获取闭合图元或填充的面积（非闭合或无面积属性返回 0.0）
(defun lc:safe-entity-area (en / el typ obj closed-p res)
  (setq el  (entget en)
        typ (lc:dxf 0 el)
        obj (vlax-ename->vla-object en)
  )
  (cond
    ((member typ '("CIRCLE" "HATCH" "REGION"))
      (setq res (vl-catch-all-apply 'vla-get-Area (list obj)))
      (if (vl-catch-all-error-p res) 0.0 res)
    )
    ((member typ '("LWPOLYLINE" "POLYLINE" "SPLINE" "ELLIPSE"))
      (setq closed-p (vl-catch-all-apply 'vlax-curve-isClosed (list en)))
      (if (and (not (vl-catch-all-error-p closed-p)) closed-p)
        (progn
          (setq res (vl-catch-all-apply 'vlax-curve-getArea (list en)))
          (if (vl-catch-all-error-p res) 0.0 res)
        )
        0.0
      )
    )
    (T 0.0)
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 12: LCSTAT —— 框选一键综合算量汇总（按图层/图块统计数量、总长、总面积）
;;; ----------------------------------------------------------------------------
(defun c:LCSTAT ( / *error* ss unit-mode len-scale area-scale len-unit area-unit
                    buckets el typ lay cat key old rec cnt sum-l sum-a
                    rows idx pt txt-h out-mode csv-path headers)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCSTAT 综合算量] 请框选要统计长度、面积与图块数量的图纸区域: ")
  (setq ss (ssget '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC,CIRCLE,ELLIPSE,SPLINE,HATCH,INSERT"))))
  (if (not ss)
    (princ "\n未选择可统计的几何图元或图块。")
    (progn
      (initget "MM M")
      (setq unit-mode (getkword "\n选择当前绘图单位换算 [毫米绘图转米/平米(MM)/米制1:1原值(M)] <MM>: "))
      (if (or (not unit-mode) (= unit-mode "MM"))
        (setq len-scale  0.001
              area-scale 0.000001
              len-unit   "m"
              area-unit  "m2"
        )
        (setq len-scale  1.0
              area-scale 1.0
              len-unit   "单位"
              area-unit  "平方单位"
        )
      )

      ;; 分桶聚合结构: ((key lay cat count total-len total-area) ...)
      (setq buckets '())
      (foreach en (lc:ss->elist ss)
        (setq el  (entget en)
              typ (lc:dxf 0 el)
              lay (lc:dxf 8 el)
              cat (if (= typ "INSERT")
                    (strcat "图块:" (lc:get-block-name en))
                    typ
                  )
              key (strcat (strcase lay) "|" (strcase cat))
              sum-l (* (lc:safe-curve-length en) len-scale)
              sum-a (* (lc:safe-entity-area en) area-scale)
              old (assoc key buckets)
        )
        (if old
          (setq rec
            (list
              key
              (nth 1 old)
              (nth 2 old)
              (1+ (nth 3 old))
              (+ (nth 4 old) sum-l)
              (+ (nth 5 old) sum-a)
            )
            buckets (subst rec old buckets)
          )
          (setq buckets
            (cons (list key lay cat 1 sum-l sum-a) buckets)
          )
        )
      )

      ;; 按图层与类别字母顺序排列并格式化表格行
      (setq buckets (vl-sort buckets '(lambda (a b) (< (car a) (car b))))
            rows    '()
            idx     1
      )
      (foreach b buckets
        (setq rows
          (append rows
            (list
              (list
                (itoa idx)
                (nth 1 b)
                (nth 2 b)
                (itoa (nth 3 b))
                (if (> (nth 4 b) 0.0) (rtos (nth 4 b) 2 2) "-")
                (if (> (nth 5 b) 0.0) (rtos (nth 5 b) 2 2) "-")
              )
            )
          )
        )
        (setq idx (1+ idx))
      )

      (setq headers
        (list
          "序号"
          "图层名称"
          "对象/图块类别"
          "数量"
          (strcat "总长度(" len-unit ")")
          (strcat "总面积(" area-unit ")")
        )
      )

      (initget "Table CSV Both")
      (setq out-mode (getkword "\n选择输出方式 [绘制图面表格(Table)/导出Excel表格(CSV)/同时输出(Both)] <Both>: "))
      (if (not out-mode) (setq out-mode "Both"))

      (if (or (= out-mode "Table") (= out-mode "Both"))
        (progn
          (setq pt (getpoint "\n请点击统计表左上角放置点: "))
          (if pt
            (progn
              (setq txt-h (lc:prompt-text-height "请输入表格正文字高"))
              (lc:draw-table pt "工程量分类统计汇总表" headers rows txt-h)
              (princ "\n已在图面生成《工程量分类统计汇总表》。")
            )
          )
        )
      )

      (if (or (= out-mode "CSV") (= out-mode "Both"))
        (progn
          (setq csv-path (getfiled "导出工程量汇总 CSV（可直接用 Excel 打开）" "工程量汇总表.csv" "csv" 1))
          (if csv-path
            (if (lc:export-csv csv-path (cons headers rows))
              (princ (strcat "\n已成功导出表格文件: " csv-path))
              (princ "\n导出失败: 文件可能正被 Excel 占用，请关闭后重试。")
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 13: LCT2CSV —— CAD“假表格”智能识别还原导出 CSV/Excel
;;; 算法原理: 提取选中文字的几何中心与字高，通过自适应字高阈值进行 Y 轴行聚类与 X 轴列网格对齐
;;; ----------------------------------------------------------------------------
(defun c:LCT2CSV ( / *error* ss items bb cx cy th txt avg-h row-tol col-tol
                     row-groups placed-r grp col-centers placed-c
                     csv-rows row-cells c-idx best-c min-d d csv-path)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCT2CSV 假表格转Excel] 请框选由单行/多行文字组成的 CAD 图面表格区域: ")
  (setq ss (ssget '((0 . "TEXT,MTEXT"))))
  (if (not ss)
    (princ "\n未选择任何文字对象。")
    (progn
      (setq items '()
            avg-h 0.0
      )
      (foreach en (lc:ss->elist ss)
        (setq txt (lc:get-entity-text en))
        (if (/= txt "")
          (progn
            (setq bb (lc:get-entity-bbox en)
                  th (lc:dxf 40 (entget en))
            )
            (if (or (not th) (<= th 0.0)) (setq th 2.5))
            (if bb
              (setq cx (* 0.5 (+ (caar bb) (caadr bb)))
                    cy (* 0.5 (+ (cadar bb) (cadadr bb)))
              )
              (setq cx (car (lc:dxf 10 (entget en)))
                    cy (cadr (lc:dxf 10 (entget en)))
              )
            )
            (setq items (cons (list cx cy txt th) items)
                  avg-h (+ avg-h th)
            )
          )
        )
      )

      (if (not items)
        (princ "\n所选范围内无有效非空文字。")
        (progn
          (setq avg-h   (/ avg-h (float (length items)))
                row-tol (* avg-h 0.85)
                col-tol (* avg-h 2.0)
          )
          ;; 1. 按 Y 坐标从上到下排序并聚类成行
          (setq items (vl-sort items '(lambda (a b) (> (cadr a) (cadr b))))
                row-groups '()
          )
          (foreach it items
            (setq cy (cadr it)
                  placed-r nil
            )
            (setq row-groups
              (mapcar
                '(lambda (g)
                   (if (and (not placed-r) (< (abs (- cy (car g))) row-tol))
                     (progn
                       (setq placed-r T)
                       (cons (* 0.5 (+ (car g) cy)) (append (cdr g) (list it)))
                     )
                     g
                   )
                 )
                row-groups
              )
            )
            (if (not placed-r)
              (setq row-groups (append row-groups (list (list cy it))))
            )
          )

          ;; 2. 收集所有文字 X 坐标从左到右聚类生成全局列中心网格
          (setq col-centers '())
          (foreach it (vl-sort items '(lambda (a b) (< (car a) (car b))))
            (setq cx (car it)
                  placed-c nil
            )
            (setq col-centers
              (mapcar
                '(lambda (cc)
                   (if (and (not placed-c) (< (abs (- cx cc)) col-tol))
                     (progn
                       (setq placed-c T)
                       (* 0.5 (+ cc cx))
                     )
                     cc
                   )
                 )
                col-centers
              )
            )
            (if (not placed-c)
              (setq col-centers (append col-centers (list cx)))
            )
          )
          (setq col-centers (vl-sort col-centers '<))

          ;; 3. 将每一行的文字投射到最近列槽位（同格多文字自动空格拼接）
          (setq csv-rows '())
          (foreach g row-groups
            ;; 创建空行数组
            (setq row-cells (mapcar '(lambda (x) "") col-centers))
            (foreach it (vl-sort (cdr g) '(lambda (a b) (< (car a) (car b))))
              (setq cx     (car it)
                    txt    (caddr it)
                    best-c 0
                    min-d  1e99
                    c-idx  0
              )
              (foreach cc col-centers
                (setq d (abs (- cx cc)))
                (if (< d min-d)
                  (setq min-d  d
                        best-c c-idx
                  )
                )
                (setq c-idx (1+ c-idx))
              )
              ;; 写入对应列槽位
              (setq c-idx 0)
              (setq row-cells
                (mapcar
                  '(lambda (old-cell)
                     (setq c-idx (1+ c-idx))
                     (if (= (1- c-idx) best-c)
                       (if (= old-cell "") txt (strcat old-cell " " txt))
                       old-cell
                     )
                   )
                  row-cells
                )
              )
            )
            (setq csv-rows (append csv-rows (list row-cells)))
          )

          ;; 4. 保存 CSV 文件
          (setq csv-path (getfiled "保存提取的表格 CSV 文件" "提取表格.csv" "csv" 1))
          (if csv-path
            (if (lc:export-csv csv-path csv-rows)
              (princ (strcat "\n[LCT2CSV 完成] 共识别还原 "
                             (itoa (length csv-rows)) " 行 × "
                             (itoa (length col-centers)) " 列，已导出至: " csv-path))
              (princ "\n导出失败: 目标文件可能正在被其他程序占用。")
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;; 提取轻量多段线或三维多段线的所有顶点列表 ((x y z) ...)
(defun lc:get-poly-vertices (en / el typ pts pair sub sub-el elev)
  (setq el  (entget en)
        typ (lc:dxf 0 el)
        pts '()
  )
  (cond
    ((= typ "LWPOLYLINE")
      (setq elev (if (lc:dxf 38 el) (lc:dxf 38 el) 0.0))
      (foreach pair el
        (if (= (car pair) 10)
          (setq pts (append pts (list (list (cadr pair) (caddr pair) elev))))
        )
      )
    )
    ((= typ "POLYLINE")
      (setq sub (entnext en))
      (while (and sub (/= (lc:dxf 0 (setq sub-el (entget sub))) "SEQEND"))
        (if (= (lc:dxf 0 sub-el) "VERTEX")
          (setq pts (append pts (list (lc:dxf 10 sub-el))))
        )
        (setq sub (entnext sub))
      )
    )
    ((= typ "POINT")
      (setq pts (list (lc:dxf 10 el)))
    )
  )
  pts
)

;;; ----------------------------------------------------------------------------
;;; 命令 14: LCCRD —— 多段线顶点/点对象坐标批量提取、拐点编号与导表
;;; ----------------------------------------------------------------------------
(defun c:LCCRD ( / *error* ss pts p coord-sys pre txt-h idx rows label headers base-pt csv-path out-mode)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCCRD 坐标提取] 请选择多段线或点对象以提取拐点坐标: ")
  (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE,POINT"))))
  (if (not ss)
    (princ "\n未选择多段线或点对象。")
    (progn
      (setq pts '())
      (foreach en (lc:ss->elist ss)
        (setq pts (append pts (lc:get-poly-vertices en)))
      )
      (if (not pts)
        (princ "\n未提取到任何有效顶点。")
        (progn
          (initget "CAD Survey")
          (setq coord-sys (getkword "\n选择坐标体系 [CAD数学坐标 X,Y(CAD)/工程测量大地坐标 N=Y,E=X(Survey)] <CAD>: "))
          (if (not coord-sys) (setq coord-sys "CAD"))

          (setq pre (getstring "\n请输入点号前缀 <P>: "))
          (if (or (not pre) (= pre "")) (setq pre "P"))
          (setq txt-h (lc:prompt-text-height "请输入拐点编号与表格字高"))

          (setq idx  1
                rows '()
          )
          (foreach p pts
            (setq label (strcat pre (itoa idx)))
            ;; 在拐点旁自动标注点号与小圆圈标记
            (entmakex
              (list
                '(0 . "CIRCLE")
                (cons 8 (getvar "CLAYER"))
                (cons 10 (list (car p) (cadr p) 0.0))
                (cons 40 (* txt-h 0.35))
                '(62 . 1)
              )
            )
            (lc:make-text
              (list (+ (car p) (* txt-h 0.5)) (+ (cadr p) (* txt-h 0.5)))
              label
              txt-h
              nil
              2
            )
            (if (= coord-sys "Survey")
              (setq rows
                (append rows
                  (list (list label (rtos (cadr p) 2 3) (rtos (car p) 2 3) (rtos (caddr p) 2 3)))
                )
              )
              (setq rows
                (append rows
                  (list (list label (rtos (car p) 2 3) (rtos (cadr p) 2 3) (rtos (caddr p) 2 3)))
                )
              )
            )
            (setq idx (1+ idx))
          )

          (setq headers
            (if (= coord-sys "Survey")
              '("点号" "北坐标 N(Y)" "东坐标 E(X)" "高程 Z")
              '("点号" "横坐标 X" "纵坐标 Y" "标高 Z")
            )
          )

          (initget "Table CSV Both")
          (setq out-mode (getkword "\n选择坐标表输出方式 [图面制表(Table)/导出Excel(CSV)/同时输出(Both)] <Both>: "))
          (if (not out-mode) (setq out-mode "Both"))

          (if (or (= out-mode "Table") (= out-mode "Both"))
            (progn
              (setq base-pt (getpoint "\n请点击《坐标成果表》左上角放置点: "))
              (if base-pt
                (lc:draw-table base-pt "控制点/拐点坐标成果表" headers rows txt-h)
              )
            )
          )

          (if (or (= out-mode "CSV") (= out-mode "Both"))
            (progn
              (setq csv-path (getfiled "导出坐标成果表 CSV" "坐标成果表.csv" "csv" 1))
              (if csv-path
                (if (lc:export-csv csv-path (cons headers rows))
                  (princ (strcat "\n已成功导出 " (itoa (length rows)) " 个坐标点至: " csv-path))
                  (princ "\n导出失败: 文件可能正被占用。")
                )
              )
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

(princ)
