;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/core.lsp
;;; 说明: 公共运行内核（UNDO 事务、系统变量守护、几何与字符串处理、CSV 与图面制表）
;;; 兼容: AutoCAD 2008+ / 中望 CAD (ZWCAD) / 浩辰 CAD (GstarCAD)
;;; 协议: MIT License
;;; ============================================================================

(vl-load-com)

;; 全局状态保存槽（用于错误恢复与默认参数记忆）
(if (not *lc:saved-sysvars*) (setq *lc:saved-sysvars* nil))
(if (not *lc:default-text-height*) (setq *lc:default-text-height* nil))
(if (not *lc:last-num-token*) (setq *lc:last-num-token* "J-01"))

;;; ----------------------------------------------------------------------------
;;; 1. 文档、空间与事务管理
;;; ----------------------------------------------------------------------------

;; 获取当前活动 CAD 文档对象
(defun lc:acdoc ()
  (vla-get-ActiveDocument (vlax-get-acad-object))
)

;; 获取当前活动绘图空间（自动判断模型空间与图纸布局空间）
(defun lc:active-space ( / doc)
  (setq doc (lc:acdoc))
  (if (and (= (getvar "TILEMODE") 0) (= (getvar "CVPORT") 1))
    (vla-get-PaperSpace doc)
    (vla-get-ModelSpace doc)
  )
)

;; 开启 UNDO 编组并备份指定系统变量
(defun lc:begin-session (var-names / doc)
  (setq doc (lc:acdoc))
  (vl-catch-all-apply 'vla-EndUndoMark (list doc))
  (vl-catch-all-apply 'vla-StartUndoMark (list doc))
  (setq *lc:saved-sysvars*
    (mapcar '(lambda (v) (cons v (getvar v))) var-names)
  )
  (setvar "CMDECHO" 0)
)

;; 恢复备份的系统变量并关闭 UNDO 编组
(defun lc:end-session ( / doc)
  (if *lc:saved-sysvars*
    (progn
      (foreach pair *lc:saved-sysvars*
        (vl-catch-all-apply 'setvar (list (car pair) (cdr pair)))
      )
      (setq *lc:saved-sysvars* nil)
    )
  )
  (setq doc (lc:acdoc))
  (vl-catch-all-apply 'vla-EndUndoMark (list doc))
  (princ)
)

;; 判断错误消息是否为用户主动取消（ESC / 右键退出）
(defun lc:cancel-msg-p (msg)
  (if (not msg)
    T
    (vl-some
      '(lambda (pat) (wcmatch (strcase msg) pat))
      '("*CANCEL*" "*QUIT*" "*EXIT*" "*取消*" "*中断*")
    )
  )
)

;; 统一错误处理器生成辅助消息打印
(defun lc:handle-error (msg)
  (if (not (lc:cancel-msg-p msg))
    (princ (strcat "\n[LiteCAD 提示] 操作中止: " msg))
  )
  (lc:end-session)
  (princ)
)

;;; ----------------------------------------------------------------------------
;;; 2. DXF 组码与选择集工具
;;; ----------------------------------------------------------------------------

;; 读取图元列表中的指定 DXF 组码值
(defun lc:dxf (code elist)
  (cdr (assoc code elist))
)

;; 更新或追加图元列表中的指定 DXF 组码并提交修改
(defun lc:update-dxf (elist code new-val / old-pair updated)
  (setq old-pair (assoc code elist))
  (if old-pair
    (setq updated (subst (cons code new-val) old-pair elist))
    (setq updated (append elist (list (cons code new-val))))
  )
  (entmod updated)
  updated
)

;; 将选择集 PICKSET 转换为图元名 ename 列表
(defun lc:ss->elist (ss / i lst)
  (setq lst '())
  (if ss
    (progn
      (setq i (sslength ss))
      (while (> i 0)
        (setq i (1- i))
        (setq lst (cons (ssname ss i) lst))
      )
    )
  )
  lst
)

;; 获取合理的默认文字高度（结合当前文字样式与 DIMSCALE / TEXTSIZE）
(defun lc:get-default-text-height ( / h)
  (cond
    ((and *lc:default-text-height* (> *lc:default-text-height* 0.0))
      *lc:default-text-height*
    )
    ((> (setq h (getvar "TEXTSIZE")) 0.0)
      h
    )
    (T 2.5)
  )
)

;; 交互式获取文字高度并记忆默认值
(defun lc:prompt-text-height (prompt-label / def inp)
  (setq def (lc:get-default-text-height))
  (initget 6)
  (setq inp (getdist (strcat "\n" prompt-label " <" (rtos def 2 2) ">: ")))
  (if inp
    (setq *lc:default-text-height* inp)
    def
  )
)

;;; ----------------------------------------------------------------------------
;;; 3. 字符串与智能数值解析工具
;;; ----------------------------------------------------------------------------

;; 去除字符串首尾空白字符
(defun lc:str-trim (s)
  (if s
    (vl-string-trim " \t\r\n" s)
    ""
  )
)

;; 单遍安全全局字符串替换（避免新串包含旧串时引发死循环）
(defun lc:str-replace-all (src old-sub new-sub / old-len pos res start)
  (if (or (not src) (= src "") (not old-sub) (= old-sub ""))
    (if src src "")
    (progn
      (setq old-len (strlen old-sub)
            start   0
            res     ""
      )
      (while (setq pos (vl-string-search old-sub src start))
        (setq res   (strcat res (substr src (1+ start) (- pos start)) new-sub)
              start (+ pos old-len)
        )
      )
      (strcat res (substr src (1+ start)))
    )
  )
)

;; 清洗 Windows 文件名中的非法字符（替换 \ / : * ? " < > | 为下划线）
(defun lc:sanitize-filename (name / bad-chars res i len ch)
  (setq bad-chars '("\\" "/" ":" "*" "?" "\"" "<" ">" "|")
        name      (lc:str-trim name)
        len       (strlen name)
        res       ""
        i         1
  )
  (while (<= i len)
    (setq ch (substr name i 1))
    (if (or (member ch bad-chars) (< (ascii ch) 32))
      (setq res (strcat res "_"))
      (setq res (strcat res ch))
    )
    (setq i (1+ i))
  )
  (setq res (vl-string-trim " ._" res))
  (if (= res "") "未命名图纸" res)
)

;; 清理 MTEXT 中的格式控制符（如 {\fSimSun|...;内容}、\P 等）提取纯文本
(defun lc:clean-mtext (str / len i ch nxt res in-ctrl)
  (if (not str)
    ""
    (progn
      (setq len (strlen str)
            i 1
            res ""
            in-ctrl nil
      )
      (while (<= i len)
        (setq ch (substr str i 1))
        (cond
          (in-ctrl
            (if (= ch ";") (setq in-ctrl nil))
            (setq i (1+ i))
          )
          ((= ch "\\")
            (if (< i len)
              (progn
                (setq nxt (strcase (substr str (1+ i) 1)))
                (cond
                  ((member nxt '("\\" "{" "}"))
                    (setq res (strcat res (substr str (1+ i) 1)))
                    (setq i (+ i 2))
                  )
                  ((= nxt "P")
                    (setq res (strcat res " "))
                    (setq i (+ i 2))
                  )
                  ((member nxt '("F" "C" "H" "T" "Q" "W" "A" "p"))
                    (setq in-ctrl T)
                    (setq i (+ i 2))
                  )
                  ((= nxt "U")
                    ;; 保留 Unicode 转义序列 \U+XXXX
                    (if (and (<= (+ i 6) len) (= (substr str (+ i 2) 1) "+"))
                      (progn
                        (setq res (strcat res (substr str i 7)))
                        (setq i (+ i 7))
                      )
                      (setq i (+ i 2))
                    )
                  )
                  (T
                    (setq i (+ i 2))
                  )
                )
              )
              (setq i (1+ i))
            )
          )
          ((or (= ch "{") (= ch "}"))
            (setq i (1+ i))
          )
          (T
            (setq res (strcat res ch))
            (setq i (1+ i))
          )
        )
      )
      (lc:str-trim res)
    )
  )
)

;; 获取 TEXT 或 MTEXT 图元的纯文本内容
(defun lc:get-entity-text (en / el typ raw)
  (setq el (entget en)
        typ (lc:dxf 0 el)
  )
  (cond
    ((= typ "TEXT") (lc:str-trim (lc:dxf 1 el)))
    ((= typ "MTEXT")
      (setq raw "")
      (foreach pair el
        (if (or (= (car pair) 3) (= (car pair) 1))
          (setq raw (strcat raw (cdr pair)))
        )
      )
      (lc:clean-mtext raw)
    )
    (T "")
  )
)

;; 判断单个字符是否为 ASCII 数字 0-9
(defun lc:digit-char-p (ch / code)
  (if (and ch (= (strlen ch) 1))
    (progn
      (setq code (ascii ch))
      (and (>= code 48) (<= code 57))
    )
    nil
  )
)

;; 从混合字符串中提取首个有效实数及其前后缀信息
;; 返回表: (prefix num-str suffix real-val dec-places explicit-plus-p) 或 nil
;; 示例: "EL +12.50m" -> ("EL " "+12.50" "m" 12.5 2 T)
(defun lc:extract-number-parts (str / len i start end ch has-dot dec-pos num-s prefix suffix dec-cnt plus-p)
  (if (or (not str) (= str ""))
    nil
    (progn
      (setq len (strlen str)
            i 1
            start nil
      )
      (while (and (<= i len) (not start))
        (setq ch (substr str i 1))
        (cond
          ((lc:digit-char-p ch)
            (setq start i)
          )
          ((and (or (= ch "+") (= ch "-"))
                (< i len)
                (or (lc:digit-char-p (substr str (1+ i) 1))
                    (and (= (substr str (1+ i) 1) ".")
                         (< (1+ i) len)
                         (lc:digit-char-p (substr str (+ i 2) 1))
                    )
                )
           )
            (setq start i)
          )
          ((and (= ch ".")
                (< i len)
                (lc:digit-char-p (substr str (1+ i) 1))
           )
            (setq start i)
          )
          (T (setq i (1+ i)))
        )
      )
      (if (not start)
        nil
        (progn
          (setq end start
                has-dot (= (substr str start 1) ".")
          )
          (setq i (1+ start))
          (while (<= i len)
            (setq ch (substr str i 1))
            (cond
              ((lc:digit-char-p ch)
                (setq end i
                      i (1+ i)
                )
              )
              ((and (= ch ".") (not has-dot) (< i len) (lc:digit-char-p (substr str (1+ i) 1)))
                (setq has-dot T
                      end i
                      i (1+ i)
                )
              )
              (T (setq i (1+ len)))
            )
          )
          (setq prefix (if (> start 1) (substr str 1 (1- start)) "")
                num-s  (substr str start (1+ (- end start)))
                suffix (if (< end len) (substr str (1+ end)) "")
                plus-p (= (substr num-s 1 1) "+")
                dec-pos (vl-string-search "." num-s)
                dec-cnt (if dec-pos (- (strlen num-s) dec-pos 1) 0)
          )
          (list prefix num-s suffix (atof num-s) dec-cnt plus-p)
        )
      )
    )
  )
)

;; 拆分末尾整数编号用于递增排号（保留前导零宽度）
;; 示例: "J-01" -> ("J-" 1 2 "") ; "A008B" -> ("A" 8 3 "B")
(defun lc:split-serial-token (token / len i d-start d-end ch num-str prefix suffix)
  (setq len (strlen token)
        i len
        d-end nil
  )
  ;; 从右向左寻找最后一段连续数字
  (while (and (> i 0) (not d-end))
    (if (lc:digit-char-p (substr token i 1))
      (setq d-end i)
      (setq i (1- i))
    )
  )
  (if (not d-end)
    ;; 字符串中无数字时，默认在末尾追加从 1 开始的编号
    (list token 1 1 "")
    (progn
      (setq d-start d-end)
      (while (and (> d-start 1) (lc:digit-char-p (substr token (1- d-start) 1)))
        (setq d-start (1- d-start))
      )
      (setq prefix  (if (> d-start 1) (substr token 1 (1- d-start)) "")
            num-str (substr token d-start (1+ (- d-end d-start)))
            suffix  (if (< d-end len) (substr token (1+ d-end)) "")
      )
      (list prefix (atoi num-str) (strlen num-str) suffix)
    )
  )
)

;; 将整数填充指定前导零位数
(defun lc:pad-zero (num width / s neg)
  (setq neg (< num 0)
        s   (itoa (abs num))
  )
  (while (< (strlen s) width)
    (setq s (strcat "0" s))
  )
  (if neg (strcat "-" s) s)
)

;;; ----------------------------------------------------------------------------
;;; 4. 几何包围盒与图面原生创建工具
;;; ----------------------------------------------------------------------------

;; 获取单个 VLA 对象或图元名的 WCS 二维外包围盒 ((minX minY 0.0) (maxX maxY 0.0))
(defun lc:get-entity-bbox (en / obj min-pt max-pt ok p1 p2)
  (setq obj (if (= (type en) 'ENAME) (vlax-ename->vla-object en) en))
  (setq ok (vl-catch-all-apply 'vla-GetBoundingBox (list obj 'min-pt 'max-pt)))
  (if (not (vl-catch-all-error-p ok))
    (progn
      (setq p1 (vlax-safearray->list min-pt)
            p2 (vlax-safearray->list max-pt)
      )
      (list
        (list (car p1) (cadr p1) 0.0)
        (list (car p2) (cadr p2) 0.0)
      )
    )
    nil
  )
)

;; 合并多个图元的外包围盒
(defun lc:get-ss-bbox (ename-lst / min-x min-y max-x max-y bb p1 p2)
  (foreach en ename-lst
    (setq bb (lc:get-entity-bbox en))
    (if bb
      (progn
        (setq p1 (car bb)
              p2 (cadr bb)
        )
        (if (or (not min-x) (< (car p1) min-x)) (setq min-x (car p1)))
        (if (or (not min-y) (< (cadr p1) min-y)) (setq min-y (cadr p1)))
        (if (or (not max-x) (> (car p2) max-x)) (setq max-x (car p2)))
        (if (or (not max-y) (> (cadr p2) max-y)) (setq max-y (cadr p2)))
      )
    )
  )
  (if min-x
    (list (list min-x min-y 0.0) (list max-x max-y 0.0))
    nil
  )
)

;; 创建单行文字（支持左对齐或正中对齐）
(defun lc:make-text (pt str height center-p color / dxf-lst)
  (setq pt (list (car pt) (cadr pt) 0.0))
  (setq dxf-lst
    (list
      '(0 . "TEXT")
      (cons 8 (getvar "CLAYER"))
      (cons 10 pt)
      (cons 40 height)
      (cons 1 str)
      (cons 7 (getvar "TEXTSTYLE"))
    )
  )
  (if color
    (setq dxf-lst (append dxf-lst (list (cons 62 color))))
  )
  (if center-p
    (setq dxf-lst
      (append dxf-lst
        (list
          '(72 . 1)
          '(73 . 2)
          (cons 11 pt)
        )
      )
    )
  )
  (entmakex dxf-lst)
)

;; 创建二维直线
(defun lc:make-line (p1 p2 color ltype / dxf-lst)
  (setq dxf-lst
    (list
      '(0 . "LINE")
      (cons 8 (getvar "CLAYER"))
      (cons 10 (list (car p1) (cadr p1) 0.0))
      (cons 11 (list (car p2) (cadr p2) 0.0))
    )
  )
  (if color (setq dxf-lst (append dxf-lst (list (cons 62 color)))))
  (if ltype (setq dxf-lst (append dxf-lst (list (cons 6 ltype)))))
  (entmakex dxf-lst)
)

;; 创建闭合矩形轻量多段线
(defun lc:make-rect (p1 p2 color / x1 y1 x2 y2 dxf-lst)
  (setq x1 (min (car p1) (car p2))
        y1 (min (cadr p1) (cadr p2))
        x2 (max (car p1) (car p2))
        y2 (max (cadr p1) (cadr p2))
  )
  (setq dxf-lst
    (list
      '(0 . "LWPOLYLINE")
      '(100 . "AcDbEntity")
      (cons 8 (getvar "CLAYER"))
      '(100 . "AcDbPolyline")
      '(90 . 4)
      '(70 . 1)
      (cons 10 (list x1 y1))
      (cons 10 (list x2 y1))
      (cons 10 (list x2 y2))
      (cons 10 (list x1 y2))
    )
  )
  (if color (setq dxf-lst (append dxf-lst (list (cons 62 color)))))
  (entmakex dxf-lst)
)

;;; ----------------------------------------------------------------------------
;;; 5. CSV 文件导出与 CAD 图面规范统计表生成
;;; ----------------------------------------------------------------------------

;; 标准 CSV 单元格转义（处理逗号、双引号与换行）
(defun lc:csv-escape (val / s pos)
  (setq s (if val (vl-princ-to-string val) ""))
  (if (or (vl-string-search "," s)
          (vl-string-search "\"" s)
          (vl-string-search "\n" s)
      )
    (progn
      ;; 将内部双引号翻倍并用双引号包裹
      (setq pos 0)
      (while (setq pos (vl-string-search "\"" s pos))
        (setq s (strcat (substr s 1 pos) "\"\"" (substr s (+ pos 2))))
        (setq pos (+ pos 2))
      )
      (strcat "\"" s "\"")
    )
    s
  )
)

;; 将二维字符串表 rows 写入本地 CSV 文件（成功返回 T）
(defun lc:export-csv (filepath rows / fp line first-col)
  (setq fp (open filepath "w"))
  (if (not fp)
    nil
    (progn
      (foreach row rows
        (setq line ""
              first-col T
        )
        (foreach cell row
          (if first-col
            (setq line (lc:csv-escape cell)
                  first-col nil
            )
            (setq line (strcat line "," (lc:csv-escape cell)))
          )
        )
        (write-line line fp)
      )
      (close fp)
      T
    )
  )
)

;; 解析单行 CSV / TSV 文本为单元格字符串列表（支持双引号包裹与双引号转义）
(defun lc:parse-csv-line (line / sep len i ch nxt in-quote cur cells)
  (if (not line)
    '()
    (progn
      ;; 若行中不含逗号但含制表符，则自动切换为制表符分隔
      (setq sep (if (and (not (vl-string-search "," line)) (vl-string-search "\t" line)) "\t" ",")
            len (strlen line)
            i   1
            in-quote nil
            cur ""
            cells '()
      )
      (while (<= i len)
        (setq ch (substr line i 1))
        (cond
          (in-quote
            (if (= ch "\"")
              (if (and (< i len) (= (substr line (1+ i) 1) "\""))
                (progn
                  (setq cur (strcat cur "\"")
                        i   (+ i 2)
                  )
                )
                (progn
                  (setq in-quote nil
                        i        (1+ i)
                  )
                )
              )
              (progn
                (setq cur (strcat cur ch)
                      i   (1+ i)
                )
              )
            )
          )
          ((= ch "\"")
            (setq in-quote T
                  i        (1+ i)
            )
          )
          ((= ch sep)
            (setq cells (append cells (list (lc:str-trim cur)))
                  cur   ""
                  i     (1+ i)
            )
          )
          (T
            (setq cur (strcat cur ch)
                  i   (1+ i)
            )
          )
        )
      )
      (append cells (list (lc:str-trim cur)))
    )
  )
)

;; 读取本地 CSV 文件并返回非空二维字符串表（自动剥离首行可能存在的 UTF-8 BOM）
(defun lc:read-csv (filepath / fp line first-line rows cols has-val)
  (setq fp (open filepath "r"))
  (if (not fp)
    nil
    (progn
      (setq rows       '()
            first-line T
      )
      (while (setq line (read-line fp))
        (if first-line
          (progn
            ;; 剥离可能存在的 UTF-8 BOM 头字节 (239 187 191)
            (if (and (>= (strlen line) 3)
                     (= (ascii (substr line 1 1)) 239)
                     (= (ascii (substr line 2 1)) 187)
                     (= (ascii (substr line 3 1)) 191)
                )
              (setq line (substr line 4))
            )
            (setq first-line nil)
          )
        )
        (if (/= (lc:str-trim line) "")
          (progn
            (setq cols    (lc:parse-csv-line line)
                  has-val (vl-some '(lambda (c) (/= c "")) cols)
            )
            (if has-val
              (setq rows (append rows (list cols)))
            )
          )
        )
      )
      (close fp)
      rows
    )
  )
)

;; 估算字符串在 CAD 中的近似视觉字符宽度系数
(defun lc:visual-char-len (str / s len i cnt code)
  (setq s (if str str "")
        len (strlen s)
        i 1
        cnt 0.0
  )
  (while (<= i len)
    (setq code (ascii (substr s i 1)))
    (if (> code 127)
      (setq cnt (+ cnt 0.9))
      (setq cnt (+ cnt 0.85))
    )
    (setq i (1+ i))
  )
  (max cnt 2.0)
)

;; 在图面指定左上角点 base-pt 绘制带标题与表头的工程统计表格
;; title: 表格总标题字符串
;; headers: 列标题字符串表 '("序号" "名称" ...)
;; rows: 数据行二维表 '(("1" "墙体" ...) ...)
;; txt-h: 正文字高
(defun lc:draw-table (base-pt title headers rows txt-h / all-rows col-cnt col-widths r c cell w row-h title-h total-w total-h x0 y0 cur-y cur-x cx cy idx)
  (setq all-rows (cons headers rows)
        col-cnt  (length headers)
        col-widths '()
        c 0
  )
  ;; 计算每列自适应宽度
  (while (< c col-cnt)
    (setq w 4.0)
    (foreach row all-rows
      (setq cell (nth c row))
      (if cell
        (setq w (max w (+ (lc:visual-char-len cell) 2.5)))
      )
    )
    (setq col-widths (append col-widths (list (* w txt-h 0.85))))
    (setq c (1+ c))
  )
  (setq row-h   (* txt-h 2.2)
        title-h (* txt-h 2.8)
        total-w (apply '+ col-widths)
        total-h (+ title-h (* (length all-rows) row-h))
        x0      (car base-pt)
        y0      (cadr base-pt)
  )
  ;; 绘制外框（青色加醒目）
  (lc:make-rect (list x0 y0) (list (+ x0 total-w) (- y0 total-h)) 4)
  ;; 标题栏底线与居中大标题
  (setq cur-y (- y0 title-h))
  (lc:make-line (list x0 cur-y) (list (+ x0 total-w) cur-y) 4 nil)
  (lc:make-text
    (list (+ x0 (* total-w 0.5)) (- y0 (* title-h 0.5)))
    title
    (* txt-h 1.25)
    T
    2
  )
  ;; 绘制表头与数据行横线及单元格文字
  (setq idx 0)
  (foreach row all-rows
    (setq cur-x x0
          cy (- cur-y (* row-h 0.5))
          c 0
    )
    (while (< c col-cnt)
      (setq w (nth c col-widths)
            cx (+ cur-x (* w 0.5))
            cell (if (nth c row) (nth c row) "")
      )
      (lc:make-text
        (list cx cy)
        cell
        txt-h
        T
        (if (= idx 0) 3 nil)
      )
      (setq cur-x (+ cur-x w)
            c (1+ c)
      )
    )
    (setq cur-y (- cur-y row-h))
    (if (< (1+ idx) (length all-rows))
      (lc:make-line (list x0 cur-y) (list (+ x0 total-w) cur-y) 8 nil)
    )
    (setq idx (1+ idx))
  )
  ;; 绘制内部竖向分隔线
  (setq cur-x x0
        c 0
  )
  (while (< c (1- col-cnt))
    (setq cur-x (+ cur-x (nth c col-widths)))
    (lc:make-line (list cur-x (- y0 title-h)) (list cur-x (- y0 total-h)) 8 nil)
    (setq c (1+ c))
  )
  T
)

(princ)
