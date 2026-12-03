;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/sheet_catalog.lsp
;;; 说明: 模块五 —— 多图框智能排序、《图纸目录》生成、多图框批量拆图与属性批改
;;; 包含命令: LCCAT, LCSPLIT, LCBATCHATTR
;;; ============================================================================

;; 读取块参照 INSERT 的所有属性列表 ((TAG-UPPER . VALUE) ...)
(defun lc:get-block-attrs (en / obj att-var att-lst res tag val)
  (setq obj (vlax-ename->vla-object en)
        res '()
  )
  (if (and (vlax-property-available-p obj 'HasAttributes)
           (= (vla-get-HasAttributes obj) :vlax-true)
      )
    (progn
      (setq att-var (vl-catch-all-apply 'vla-GetAttributes (list obj)))
      (if (not (vl-catch-all-error-p att-var))
        (progn
          (setq att-lst (vlax-safearray->list (vlax-variant-value att-var)))
          (foreach att att-lst
            (setq tag (strcase (lc:str-trim (vla-get-TagString att)))
                  val (lc:str-trim (vla-get-TextString att))
                  res (append res (list (cons tag val)))
            )
          )
        )
      )
    )
  )
  res
)

;; 在属性关联表中按一组候选关键词模糊查找属性值
(defun lc:match-attr-value (attrs patterns / found)
  (setq found nil)
  (foreach pat patterns
    (if (not found)
      (foreach kv attrs
        (if (and (not found)
                 (/= (cdr kv) "")
                 (wcmatch (car kv) pat)
            )
          (setq found (cdr kv))
        )
      )
    )
  )
  (if found found "")
)

;; 当图框为普通矩形或无属性块时，从图框右下角标题栏区域扫描提取候选图名与图号
(defun lc:scan-titleblock-texts (bb / p1 p2 w h tb-min tb-max ss txts s dwg-no dwg-title scale-s)
  (setq p1 (car bb)
        p2 (cadr bb)
        w  (- (car p2) (car p1))
        h  (- (cadr p2) (cadr p1))
        ;; 工程图框标题栏通常位于右下角 45% 宽度 × 28% 高度范围内
        tb-min (list (+ (car p1) (* w 0.55)) (cadr p1))
        tb-max (list (car p2) (+ (cadr p1) (* h 0.28)))
        ss     (ssget "_C" tb-min tb-max '((0 . "TEXT,MTEXT")))
        dwg-no    ""
        dwg-title ""
        scale-s   ""
  )
  (if ss
    (progn
      (setq txts '())
      (foreach en (lc:ss->elist ss)
        (setq s (lc:get-entity-text en))
        (if (> (strlen s) 1)
          (setq txts (cons (cons (lc:dxf 40 (entget en)) s) txts))
        )
      )
      ;; 按字高从大到小排序（图框中图名字高通常最大）
      (setq txts (vl-sort txts '(lambda (a b) (> (car a) (car b)))))
      (foreach item txts
        (setq s (cdr item))
        (cond
          ;; 识别形如 1:100 的比例字符串
          ((and (= scale-s "") (wcmatch s "1:[0-9]*"))
            (setq scale-s s)
          )
          ;; 识别包含字母与连字符/数字的典型图号（如 JS-01, S-02, DL-01）
          ((and (= dwg-no "")
                (wcmatch (strcase s) "*[A-Z]*-[0-9]*,*[0-9][0-9]*")
                (not (wcmatch s "*:*"))
                (<= (strlen s) 24)
           )
            (setq dwg-no s)
          )
          ;; 识别排除固定标签词后的图名（优先字高最大的中文/长说明）
          ((and (= dwg-title "")
                (> (strlen s) 3)
                (not (member s '("图名" "图号" "比例" "日期" "设计" "校对" "审核" "审定" "制图" "图幅")))
           )
            (setq dwg-title s)
          )
        )
      )
    )
  )
  (list dwg-no dwg-title scale-s)
)

;; 根据图框宽高比与尺寸估算标准图幅代号（自动适配不同绘图比例）
(defun lc:guess-paper-size (w h / long-side)
  (setq long-side (max w h))
  ;; 若以 1:100 毫米放大，自动折算到标准图幅数量级近似参考
  (while (> long-side 2500.0)
    (setq long-side (* long-side 0.1))
  )
  (cond
    ((>= long-side 1100.0) "A0")
    ((>= long-side 780.0)  "A1")
    ((>= long-side 550.0)  "A2")
    ((>= long-side 380.0)  "A3")
    (T                     "A4")
  )
)

;; 公共引擎：从选择集提取有效图框，按从上到下、从左到右排序并识别标题栏信息
;; 返回列表，每项结构: (idx dwg-no dwg-title paper scale-s bb en)
(defun lc:collect-sorted-sheets (ss / en frames bb p1 p2 w h cx cy avg-h row-tol
                                      row-groups placed sorted-frames
                                      res idx paper dwg-no dwg-title scale-s attrs scanned)
  (setq frames '()
        avg-h  0.0
  )
  (foreach en (lc:ss->elist ss)
    (setq bb (lc:get-entity-bbox en))
    (if bb
      (progn
        (setq p1 (car bb)
              p2 (cadr bb)
              w  (- (car p2) (car p1))
              h  (- (cadr p2) (cadr p1))
        )
        (if (and (> w 100.0) (> h 100.0))
          (progn
            (setq cx     (* 0.5 (+ (car p1) (car p2)))
                  cy     (* 0.5 (+ (cadr p1) (cadr p2)))
                  frames (cons (list en cx cy w h bb) frames)
                  avg-h  (+ avg-h h)
            )
          )
        )
      )
    )
  )
  (if (not frames)
    nil
    (progn
      (setq avg-h      (/ avg-h (float (length frames)))
            row-tol    (* avg-h 0.45)
            frames     (vl-sort frames '(lambda (a b) (> (nth 2 a) (nth 2 b))))
            row-groups '()
      )
      (foreach fr frames
        (setq cy     (nth 2 fr)
              placed nil
        )
        (setq row-groups
          (mapcar
            '(lambda (g)
               (if (and (not placed) (< (abs (- cy (car g))) row-tol))
                 (progn
                   (setq placed T)
                   (cons (* 0.5 (+ (car g) cy)) (append (cdr g) (list fr)))
                 )
                 g
               )
             )
            row-groups
          )
        )
        (if (not placed)
          (setq row-groups (append row-groups (list (list cy fr))))
        )
      )

      (setq sorted-frames '())
      (foreach g row-groups
        (setq sorted-frames
          (append sorted-frames
            (vl-sort (cdr g) '(lambda (a b) (< (nth 1 a) (nth 1 b))))
          )
        )
      )

      (setq res '()
            idx 1
      )
      (foreach fr sorted-frames
        (setq en        (nth 0 fr)
              w         (nth 3 fr)
              h         (nth 4 fr)
              bb        (nth 5 fr)
              paper     (lc:guess-paper-size w h)
              dwg-no    ""
              dwg-title ""
              scale-s   ""
        )
        (if (= (lc:dxf 0 (entget en)) "INSERT")
          (progn
            (setq attrs     (lc:get-block-attrs en)
                  dwg-no    (lc:match-attr-value attrs '("*图号*" "*DWG*NO*" "*DRAWING*NO*" "*编号*" "NO" "TUHAO"))
                  dwg-title (lc:match-attr-value attrs '("*图名*" "*图纸名*" "*TITLE*" "*DWG*NAME*" "*NAME*" "TUMING"))
                  scale-s   (lc:match-attr-value attrs '("*比例*" "*SCALE*" "BL"))
            )
          )
        )
        (if (or (= dwg-no "") (= dwg-title ""))
          (progn
            (setq scanned (lc:scan-titleblock-texts bb))
            (if (= dwg-no "")    (setq dwg-no    (nth 0 scanned)))
            (if (= dwg-title "") (setq dwg-title (nth 1 scanned)))
            (if (= scale-s "")   (setq scale-s   (nth 2 scanned)))
          )
        )
        (if (= dwg-no "")    (setq dwg-no    (strcat "DW-" (lc:pad-zero idx 2))))
        (if (= dwg-title "") (setq dwg-title "（待补充图名）"))
        (if (= scale-s "")   (setq scale-s   "-"))

        (setq res
          (append res
            (list (list idx dwg-no dwg-title paper scale-s bb en))
          )
        )
        (setq idx (1+ idx))
      )
      res
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 19: LCCAT —— 多图框自动排序（从上到下、从左到右）并生成《图纸目录》
;;; ----------------------------------------------------------------------------
(defun c:LCCAT ( / *error* ss sheets rows sh headers out-mode base-pt txt-h csv-path)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCCAT 图纸目录生成] 请框选模型空间中的所有图框（支持属性图框块或闭合矩形框）: ")
  (setq ss (ssget '((0 . "INSERT,LWPOLYLINE"))))
  (if (not ss)
    (princ "\n未选择任何图框对象。")
    (progn
      (setq sheets (lc:collect-sorted-sheets ss))
      (if (not sheets)
        (princ "\n未检测到符合图框尺度的图块或矩形框（宽高需大于 100 单位）。")
        (progn
          (setq rows
            (mapcar
              '(lambda (sh)
                 (list
                   (itoa (nth 0 sh))
                   (nth 1 sh)
                   (nth 2 sh)
                   (nth 3 sh)
                   (nth 4 sh)
                   ""
                 )
               )
              sheets
            )
          )
          (setq headers '("序号" "图号" "图纸名称" "图幅" "比例" "备注"))
          (initget "Table CSV Both")
          (setq out-mode (getkword "\n选择《图纸目录》输出方式 [绘制图面目录表(Table)/导出Excel(CSV)/同时输出(Both)] <Both>: "))
          (if (not out-mode) (setq out-mode "Both"))

          (if (or (= out-mode "Table") (= out-mode "Both"))
            (progn
              (setq base-pt (getpoint "\n请点击《图纸目录》左上角放置位置: "))
              (if base-pt
                (progn
                  (setq txt-h (lc:prompt-text-height "请输入目录表正文字高"))
                  (lc:draw-table base-pt "图 纸 目 录" headers rows txt-h)
                  (princ "\n已在图面绘制《图纸目录》。")
                )
              )
            )
          )

          (if (or (= out-mode "CSV") (= out-mode "Both"))
            (progn
              (setq csv-path (getfiled "导出《图纸目录》CSV 文件" "图纸目录.csv" "csv" 1))
              (if csv-path
                (if (lc:export-csv csv-path (cons headers rows))
                  (princ (strcat "\n[LCCAT 完成] 共排序识别 " (itoa (length rows)) " 张图框，已导出目录至: " csv-path))
                  (princ "\n导出失败: 文件可能正被 Excel 占用。")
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

;;; ----------------------------------------------------------------------------
;;; 命令 19A (v1.1): LCSPLIT —— 多图框按“序号_图号_图名”一键批量拆分为独立 DWG 文件
;;; ----------------------------------------------------------------------------
(defun c:LCSPLIT ( / *error* ss sheets pick-file out-dir used-names ok-cnt
                     sh idx dwg-no dwg-title bb p1 p2 sub-ss base-name final-name
                     dup-i full-dwg)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO" "FILEDIA" "EXPERT" "OSMODE"))
  (princ "\n[LCSPLIT 批量拆图] 请框选需要拆分为独立 DWG 的所有图框: ")
  (setq ss (ssget '((0 . "INSERT,LWPOLYLINE"))))
  (if (not ss)
    (princ "\n未选择任何图框对象。")
    (progn
      (setq sheets (lc:collect-sorted-sheets ss))
      (if (not sheets)
        (princ "\n未检测到有效图框（图框宽高需大于 100 绘图单位）。")
        (progn
          (setq pick-file
            (getfiled
              "请选择拆分后独立 DWG 的保存文件夹（直接点击【保存】即可选定当前目录）"
              "在此目录输出拆分图纸"
              "dwg"
              1
            )
          )
          (if (not pick-file)
            (princ "\n未选择输出目录，拆图已取消。")
            (progn
              (setq out-dir (vl-filename-directory pick-file))
              (if (not (member (substr out-dir (strlen out-dir) 1) '("\\" "/")))
                (setq out-dir (strcat out-dir "\\"))
              )
              (setvar "FILEDIA" 0)
              (setvar "EXPERT" 5)
              (setvar "OSMODE" 0)
              (setq used-names '()
                    ok-cnt     0
              )

              (foreach sh sheets
                (setq idx       (nth 0 sh)
                      dwg-no    (nth 1 sh)
                      dwg-title (nth 2 sh)
                      bb        (nth 5 sh)
                      p1        (car bb)
                      p2        (cadr bb)
                )
                ;; 选取该图框窗口内的全部对象（含图框与内部构件）
                (setq sub-ss (ssget "_C" p1 p2))
                (if sub-ss
                  (progn
                    (setq base-name
                      (if (= dwg-title "（待补充图名）")
                        (lc:sanitize-filename (strcat (lc:pad-zero idx 2) "_" dwg-no))
                        (lc:sanitize-filename (strcat (lc:pad-zero idx 2) "_" dwg-no "_" dwg-title))
                      )
                    )
                    (setq final-name base-name
                          dup-i      2
                    )
                    (while (member (strcase final-name) used-names)
                      (setq final-name (strcat base-name "_" (itoa dup-i))
                            dup-i      (1+ dup-i)
                      )
                    )
                    (setq used-names (cons (strcase final-name) used-names)
                          full-dwg   (strcat out-dir final-name ".dwg")
                    )
                    (if (findfile full-dwg)
                      (vl-file-delete full-dwg)
                    )
                    ;; 以图框左下角为新图纸原点执行写块，随后立即用 OOPS 恢复原图对象
                    (vl-cmdf "_.-WBLOCK" full-dwg "" p1 sub-ss "")
                    (vl-cmdf "_.OOPS")
                    (if (findfile full-dwg)
                      (progn
                        (setq ok-cnt (1+ ok-cnt))
                        (princ (strcat "\n  -> 已导出 [" (itoa ok-cnt) "/" (itoa (length sheets)) "]: " final-name ".dwg"))
                      )
                    )
                  )
                )
              )
              (princ (strcat "\n[LCSPLIT 拆图完成] 共成功导出 " (itoa ok-cnt) " 张独立 DWG 图纸至目录: " out-dir))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 20: LCBATCHATTR —— 多图框块指定属性批量同步修改（改日期/版次/项目名）
;;; ----------------------------------------------------------------------------
(defun c:LCBATCHATTR ( / *error* ss tag-kw new-val pat blk-cnt hit-cnt obj att-var att-lst tag)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCBATCHATTR 图框属性批改] 请框选需要批量修改属性的所有图框块: ")
  (setq ss (ssget '((0 . "INSERT"))))
  (if (not ss)
    (princ "\n未选择任何图块对象。")
    (progn
      (setq tag-kw (getstring T "\n请输入要修改的属性标签名或关键词（如 日期 / DATE / 项目名称）: "))
      (if (or (not tag-kw) (= (lc:str-trim tag-kw) ""))
        (princ "\n未输入属性标签名，操作取消。")
        (progn
          (setq new-val (getstring T (strcat "\n请输入属性 [" tag-kw "] 的新文本内容: ")))
          (if (not new-val) (setq new-val ""))
          (setq pat     (strcat "*" (strcase (lc:str-trim tag-kw)) "*")
                blk-cnt 0
                hit-cnt 0
          )
          (foreach en (lc:ss->elist ss)
            (setq obj (vlax-ename->vla-object en))
            (if (and (vlax-property-available-p obj 'HasAttributes)
                     (= (vla-get-HasAttributes obj) :vlax-true)
                )
              (progn
                (setq att-var (vl-catch-all-apply 'vla-GetAttributes (list obj)))
                (if (not (vl-catch-all-error-p att-var))
                  (progn
                    (setq att-lst (vlax-safearray->list (vlax-variant-value att-var))
                          blk-cnt (1+ blk-cnt)
                    )
                    (foreach att att-lst
                      (setq tag (strcase (lc:str-trim (vla-get-TagString att))))
                      (if (wcmatch tag pat)
                        (progn
                          (vla-put-TextString att new-val)
                          (setq hit-cnt (1+ hit-cnt))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
          (princ (strcat "\n[LCBATCHATTR 完成] 共扫描 " (itoa blk-cnt)
                         " 个属性图块，已同步更新 " (itoa hit-cnt) " 处匹配属性。"))
        )
      )
    )
  )
  (lc:end-session)
)

(princ)
