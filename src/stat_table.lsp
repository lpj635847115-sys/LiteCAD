;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/stat_table.lsp
;;; 说明: 模块三 —— 工程算量分类汇总、CAD↔Excel 双向表格互通与坐标展点提取
;;; 包含命令: LCSTAT, LCT2CSV, LCCRD, LCCSV2T, LCIMPCRD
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

;; 判断字符串是否为纯数值（支持正负号与小数点，不含多余字母）
(defun lc:numeric-str-p (s / trimmed parts)
  (setq trimmed (lc:str-trim s))
  (if (= trimmed "")
    nil
    (progn
      (setq parts (lc:extract-number-parts trimmed))
      (and parts
           (= (nth 0 parts) "")
           (= (nth 2 parts) "")
      )
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 14A (v1.1): LCCSV2T —— 读取本地 CSV 表格直接在 CAD 图面绘制原生矢量表格
;;; ----------------------------------------------------------------------------
(defun c:LCCSV2T ( / *error* csv-path raw-rows max-cols norm-rows r pad-len
                     def-title title headers data-rows base-pt txt-h)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq csv-path (getfiled "选择要导入生成 CAD 原生表格的 CSV 文件" "" "csv" 0))
  (if (not csv-path)
    (princ "\n未选择 CSV 文件。")
    (progn
      (setq raw-rows (lc:read-csv csv-path))
      (if (not raw-rows)
        (princ "\n读取失败或 CSV 文件内容为空。")
        (progn
          ;; 计算最大列数并补齐不等长行
          (setq max-cols (apply 'max (mapcar 'length raw-rows))
                norm-rows '()
          )
          (foreach r raw-rows
            (setq pad-len (- max-cols (length r)))
            (while (> pad-len 0)
              (setq r       (append r '(""))
                    pad-len (1- pad-len)
              )
            )
            (setq norm-rows (append norm-rows (list r)))
          )

          (setq def-title (vl-filename-base csv-path))
          (setq title (getstring T (strcat "\n请输入表格总标题 <" def-title ">: ")))
          (if (or (not title) (= (lc:str-trim title) ""))
            (setq title def-title)
          )

          (setq headers   (car norm-rows)
                data-rows (cdr norm-rows)
                txt-h     (lc:prompt-text-height "请输入导入表格正文字高")
                base-pt   (getpoint "\n请点击表格左上角放置点: ")
          )
          (if base-pt
            (progn
              (lc:draw-table base-pt title headers data-rows txt-h)
              (princ (strcat "\n[LCCSV2T 完成] 已成功将 CSV 导入为原生矢量表格（共 "
                             (itoa (length norm-rows)) " 行 × " (itoa max-cols) " 列）。"))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 14B (v1.1): LCIMPCRD —— 读取 CSV 坐标文件批量展点、标号并自动连多段线
;;; ----------------------------------------------------------------------------
(defun c:LCIMPCRD ( / *error* csv-path raw-rows coord-sys line-mode txt-h
                      pts-data auto-idx r c0 c1 c2 c3 pt-id v1 v2 vz x y
                      poly-dxf min-x min-y max-x max-y margin item p)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO" "OSMODE"))
  (setq csv-path (getfiled "选择要展点的坐标表文件 (CSV / TXT)" "" "csv;txt" 0))
  (if (not csv-path)
    (princ "\n未选择坐标文件。")
    (progn
      (setq raw-rows (lc:read-csv csv-path))
      (if (not raw-rows)
        (princ "\n坐标文件为空或无法读取。")
        (progn
          (initget "CAD Survey")
          (setq coord-sys (getkword "\n选择文件中坐标列顺序 [CAD数学坐标 X,Y(CAD)/测量大地坐标 N=Y,E=X(Survey)] <CAD>: "))
          (if (not coord-sys) (setq coord-sys "CAD"))

          (initget "None Open Closed")
          (setq line-mode (getkword "\n选择展点连线方式 [仅展点不连线(None)/顺次连折线(Open)/连闭合多段线(Closed)] <Open>: "))
          (if (not line-mode) (setq line-mode "Open"))

          (setq txt-h    (lc:prompt-text-height "请输入展点编号字高")
                pts-data '()
                auto-idx 1
          )
          (setvar "OSMODE" 0)

          (foreach r raw-rows
            (setq c0 (if (nth 0 r) (nth 0 r) "")
                  c1 (if (nth 1 r) (nth 1 r) "")
                  c2 (if (nth 2 r) (nth 2 r) "")
                  c3 (if (nth 3 r) (nth 3 r) "")
                  pt-id nil
            )
            (cond
              ;; 格式 A: 无点号列，前两列直接为数值 (X, Y, [Z])
              ((and (lc:numeric-str-p c0) (lc:numeric-str-p c1))
                (setq pt-id (strcat "P" (itoa auto-idx))
                      v1    (atof c0)
                      v2    (atof c1)
                      vz    (if (lc:numeric-str-p c2) (atof c2) 0.0)
                )
              )
              ;; 格式 B: 第1列为点号，第2、3列为数值 (点号, X, Y, [Z])
              ((and (/= c0 "") (lc:numeric-str-p c1) (lc:numeric-str-p c2))
                (setq pt-id c0
                      v1    (atof c1)
                      v2    (atof c2)
                      vz    (if (lc:numeric-str-p c3) (atof c3) 0.0)
                )
              )
            )
            (if pt-id
              (progn
                (if (= coord-sys "Survey")
                  ;; 测量坐标系: 第1个数为北坐标 N(对应CAD的Y)，第2个数为东坐标 E(对应CAD的X)
                  (setq x v2
                        y v1
                  )
                  (setq x v1
                        y v2
                  )
                )
                (setq pts-data (append pts-data (list (list pt-id x y vz)))
                      auto-idx (1+ auto-idx)
                )
              )
            )
          )

          (if (not pts-data)
            (princ "\n未在文件中识别到有效的坐标数据行，请检查列分隔符。")
            (progn
              (setq min-x (nth 1 (car pts-data))
                    max-x min-x
                    min-y (nth 2 (car pts-data))
                    max-y min-y
              )
              ;; 绘制点、圆圈标记与点号文字
              (foreach item pts-data
                (setq p (list (nth 1 item) (nth 2 item) (nth 3 item)))
                (entmakex (list '(0 . "POINT") (cons 8 (getvar "CLAYER")) (cons 10 p)))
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
                  (nth 0 item)
                  txt-h
                  nil
                  2
                )
                (setq min-x (min min-x (car p))
                      max-x (max max-x (car p))
                      min-y (min min-y (cadr p))
                      max-y (max max-y (cadr p))
                )
              )

              ;; 按需连接多段线
              (if (and (/= line-mode "None") (>= (length pts-data) 2))
                (progn
                  (setq poly-dxf
                    (list
                      '(0 . "LWPOLYLINE")
                      '(100 . "AcDbEntity")
                      (cons 8 (getvar "CLAYER"))
                      '(62 . 3)
                      '(100 . "AcDbPolyline")
                      (cons 90 (length pts-data))
                      (cons 70 (if (= line-mode "Closed") 1 0))
                    )
                  )
                  (foreach item pts-data
                    (setq poly-dxf
                      (append poly-dxf (list (cons 10 (list (nth 1 item) (nth 2 item)))))
                    )
                  )
                  (entmakex poly-dxf)
                )
              )

              ;; 自动缩放视图聚焦至展点区域
              (setq margin (max (* (- max-x min-x) 0.15) (* (- max-y min-y) 0.15) (* txt-h 10.0)))
              (vl-catch-all-apply 'vla-ZoomWindow
                (list
                  (vlax-get-acad-object)
                  (vlax-3d-point (list (- min-x margin) (- min-y margin) 0.0))
                  (vlax-3d-point (list (+ max-x margin) (+ max-y margin) 0.0))
                )
              )
              (princ (strcat "\n[LCIMPCRD 完成] 已成功展点 " (itoa (length pts-data)) " 个，并已自动定位至展点视图范围。"))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

(princ)
