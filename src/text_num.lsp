;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/text_num.lsp
;;; 说明: 模块二 —— 文字极速排版、智能递增排号与图面数值计算
;;; 包含命令: LCNUM, LCSUM, LCCALC, LCALIGN, LCAFFIX
;;; ============================================================================

;; 安全设置 TEXT 或 MTEXT 图元的文本内容
(defun lc:set-entity-text (en new-str / obj el)
  (setq obj (vlax-ename->vla-object en))
  (if (vlax-property-available-p obj 'TextString)
    (vla-put-TextString obj new-str)
    (progn
      (setq el (entget en))
      (lc:update-dxf el 1 new-str)
    )
  )
)

;; 获取文字图元的参考定位点（优先取对齐点组码 11，否则取插入点组码 10）
(defun lc:get-text-anchor (en / el typ jh jv p10 p11)
  (setq el  (entget en)
        typ (lc:dxf 0 el)
        p10 (lc:dxf 10 el)
        p11 (lc:dxf 11 el)
  )
  (if (= typ "TEXT")
    (progn
      (setq jh (lc:dxf 72 el)
            jv (lc:dxf 73 el)
      )
      (if (and p11 (or (and jh (/= jh 0)) (and jv (/= jv 0))))
        p11
        p10
      )
    )
    p10
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 7: LCNUM —— 智能递增编号刷（自动识别前后缀与前导零，支持点选改字与连续布点）
;;; ----------------------------------------------------------------------------
(defun c:LCNUM ( / *error* inp step mode parts prefix cur-num pad-w suffix cur-str sel en txt-h pt cnt)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq inp (getstring T (strcat "\n[LCNUM 递增排号] 请输入起始编号 <" *lc:last-num-token* ">: ")))
  (if (or (not inp) (= (lc:str-trim inp) ""))
    (setq inp *lc:last-num-token*)
    (setq *lc:last-num-token* inp)
  )
  (setq step (getint "\n请输入递增步长 <1>: "))
  (if (not step) (setq step 1))

  (initget "Replace New")
  (setq mode (getkword "\n选择排号方式 [替换已有文字(Replace)/点击新建文字(New)] <Replace>: "))
  (if (not mode) (setq mode "Replace"))

  (setq parts   (lc:split-serial-token inp)
        prefix  (nth 0 parts)
        cur-num (nth 1 parts)
        pad-w   (nth 2 parts)
        suffix  (nth 3 parts)
        cnt     0
  )

  (if (= mode "Replace")
    (progn
      (while (setq sel (entsel (strcat "\n请依次点选要改为 ["
                                       (setq cur-str (strcat prefix (lc:pad-zero cur-num pad-w) suffix))
                                       "] 的文字（回车结束）: ")))
        (setq en (car sel))
        (if (member (lc:dxf 0 (entget en)) '("TEXT" "MTEXT"))
          (progn
            (lc:set-entity-text en cur-str)
            (setq cur-num (+ cur-num step)
                  cnt     (1+ cnt)
            )
          )
          (princ "\n所选对象不是单行文字或多行文字，请重选。")
        )
      )
    )
    (progn
      (setq txt-h (lc:prompt-text-height "请输入新建编号文字高度"))
      (while (setq pt (getpoint (strcat "\n请点击放置编号 ["
                                        (setq cur-str (strcat prefix (lc:pad-zero cur-num pad-w) suffix))
                                        "] 的位置（回车结束）: ")))
        (lc:make-text pt cur-str txt-h nil nil)
        (setq cur-num (+ cur-num step)
              cnt     (1+ cnt)
        )
      )
    )
  )
  ;; 记忆下一个顺延编号方便下次接续
  (setq *lc:last-num-token* (strcat prefix (lc:pad-zero cur-num pad-w) suffix))
  (princ (strcat "\n[LCNUM 完成] 共生成/替换 " (itoa cnt) " 个递增编号。"))
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 8: LCSUM —— 框选图面数字文字一键求和、均值与极值统计
;;; ----------------------------------------------------------------------------
(defun c:LCSUM ( / *error* ss vals raw parts val total cnt avg min-v max-v prec res-str pt txt-h)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCSUM 数字求和] 请框选包含数值的文字（自动忽略单位与说明文字）: ")
  (setq ss (ssget '((0 . "TEXT,MTEXT"))))
  (if (not ss)
    (princ "\n未选择任何文字对象。")
    (progn
      (setq vals '()
            prec 2
      )
      (foreach en (lc:ss->elist ss)
        (setq raw   (lc:get-entity-text en)
              parts (lc:extract-number-parts raw)
        )
        (if parts
          (progn
            (setq val  (nth 3 parts)
                  vals (cons val vals)
                  prec (max prec (nth 4 parts))
            )
          )
        )
      )
      (if (not vals)
        (princ "\n所选文字中未识别到任何有效数字。")
        (progn
          (setq cnt   (length vals)
                total (apply '+ vals)
                avg   (/ total (float cnt))
                min-v (apply 'min vals)
                max-v (apply 'max vals)
                res-str (rtos total 2 prec)
          )
          (princ "\n========================================")
          (princ (strcat "\n  有效数字个数 : " (itoa cnt)))
          (princ (strcat "\n  数值总和 SUM : " res-str))
          (princ (strcat "\n  算术均值 AVG : " (rtos avg 2 prec)))
          (princ (strcat "\n  最小 ~ 最大  : " (rtos min-v 2 prec) " ~ " (rtos max-v 2 prec)))
          (princ "\n========================================")
          (setq pt (getpoint (strcat "\n请点击位置写入求和结果 [" res-str "]（直接回车仅查看不写字）: ")))
          (if pt
            (progn
              (setq txt-h (lc:dxf 40 (entget (ssname ss 0))))
              (if (or (not txt-h) (<= txt-h 0.0))
                (setq txt-h (lc:get-default-text-height))
              )
              (lc:make-text pt res-str txt-h nil 2)
              (princ (strcat "\n已在图面写入总和: " res-str))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 9: LCCALC —— 图面数字/标高文字批量加减乘除（自动保留前后缀与正负号格式）
;;; ----------------------------------------------------------------------------
(defun c:LCCALC ( / *error* ss op operand cnt raw parts prefix suffix old-val dec-cnt plus-p new-val num-out)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCCALC 批量算术/改标高] 请框选需要批量运算的数值或标高文字: ")
  (setq ss (ssget '((0 . "TEXT,MTEXT"))))
  (if (not ss)
    (princ "\n未选择任何文字对象。")
    (progn
      (initget "Add Sub Mul Div + - * /")
      (setq op (getkword "\n选择运算类型 [加(+)/减(-)/乘(*)/除(/)] <+>: "))
      (if (or (not op) (= op "Add")) (setq op "+"))
      (if (= op "Sub") (setq op "-"))
      (if (= op "Mul") (setq op "*"))
      (if (= op "Div") (setq op "/"))

      (setq operand (getreal (strcat "\n请输入要参与 [" op "] 运算的常数: ")))
      (if (not operand)
        (princ "\n未输入运算常数，操作已取消。")
        (if (and (= op "/") (equal operand 0.0 1e-10))
          (princ "\n错误: 除数不能为 0！")
          (progn
            (setq cnt 0)
            (foreach en (lc:ss->elist ss)
              (setq raw   (lc:get-entity-text en)
                    parts (lc:extract-number-parts raw)
              )
              (if parts
                (progn
                  (setq prefix  (nth 0 parts)
                        suffix  (nth 2 parts)
                        old-val (nth 3 parts)
                        dec-cnt (nth 4 parts)
                        plus-p  (nth 5 parts)
                  )
                  (setq new-val
                    (cond
                      ((= op "+") (+ old-val operand))
                      ((= op "-") (- old-val operand))
                      ((= op "*") (* old-val operand))
                      ((= op "/") (/ old-val (float operand)))
                    )
                  )
                  (setq num-out (rtos new-val 2 dec-cnt))
                  ;; 若原标高带显式正号（如 +3.600）且新值大于0，则继续保留正号
                  (if (and plus-p (> new-val 0.0))
                    (setq num-out (strcat "+" num-out))
                  )
                  (lc:set-entity-text en (strcat prefix num-out suffix))
                  (setq cnt (1+ cnt))
                )
              )
            )
            (princ (strcat "\n[LCCALC 完成] 已成功批量更新 " (itoa cnt) " 个数值/标高文字。"))
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 10: LCALIGN —— 独立文字极速对齐与竖向等距排布
;;; ----------------------------------------------------------------------------
(defun c:LCALIGN ( / *error* ss mode ref-pt lst items bb p-min p-max cur-pt target-x dx top-y dy i en obj)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCALIGN 文字排版] 请框选需要对齐或等距排列的文字对象: ")
  (setq ss (ssget '((0 . "TEXT,MTEXT"))))
  (if (or (not ss) (< (sslength ss) 2))
    (princ "\n请至少选择 2 个文字对象。")
    (progn
      (initget "Left Center Right Vertical")
      (setq mode (getkword "\n选择对齐方式 [左对齐(Left)/水平居中(Center)/右对齐(Right)/竖向等距(Vertical)] <Left>: "))
      (if (not mode) (setq mode "Left"))
      (setq lst (lc:ss->elist ss))

      (if (= mode "Vertical")
        ;; 竖向等距排布：按当前 Y 坐标从高到低排序，按指定行距重排 Y 坐标
        (progn
          (setq items
            (vl-sort
              (mapcar
                '(lambda (e / anc)
                   (setq anc (lc:get-text-anchor e))
                   (list e (cadr anc) anc)
                 )
                lst
              )
              '(lambda (a b) (> (cadr a) (cadr b)))
            )
          )
          (setq dy (getdist (strcat "\n请输入竖向行距 <"
                                    (rtos (* (lc:dxf 40 (entget (car lst))) 1.8) 2 2)
                                    ">: ")))
          (if (not dy)
            (setq dy (* (lc:dxf 40 (entget (car lst))) 1.8))
          )
          (setq top-y (cadr (car items))
                i     0
          )
          (foreach item items
            (setq en     (car item)
                  cur-pt (caddr item)
                  obj    (vlax-ename->vla-object en)
            )
            (vla-Move
              obj
              (vlax-3d-point (list (car cur-pt) (cadr cur-pt) 0.0))
              (vlax-3d-point (list (car cur-pt) (- top-y (* i dy)) 0.0))
            )
            (setq i (1+ i))
          )
          (princ (strcat "\n[LCALIGN 完成] 已将 " (itoa (length items)) " 行文字按行距 " (rtos dy 2 2) " 竖向等距排齐。"))
        )
        ;; 左/中/右水平对齐：基于精确文字包围盒平移 X 坐标，不破坏原文字对正属性
        (progn
          (setq ref-pt (getpoint "\n请点击对齐基准点位置: "))
          (if ref-pt
            (progn
              (setq target-x (car ref-pt))
              (foreach en lst
                (setq bb (lc:get-entity-bbox en))
                (if bb
                  (progn
                    (setq p-min (car bb)
                          p-max (cadr bb)
                          dx
                          (cond
                            ((= mode "Left")   (- target-x (car p-min)))
                            ((= mode "Right")  (- target-x (car p-max)))
                            ((= mode "Center") (- target-x (* 0.5 (+ (car p-min) (car p-max)))))
                          )
                    )
                    (vla-Move
                      (vlax-ename->vla-object en)
                      (vlax-3d-point '(0.0 0.0 0.0))
                      (vlax-3d-point (list dx 0.0 0.0))
                    )
                  )
                )
              )
              (princ (strcat "\n[LCALIGN 完成] 已完成 " (itoa (length lst)) " 个文字的 [" mode "] 对齐。"))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 11: LCAFFIX —— 文字批量添加前缀与后缀
;;; ----------------------------------------------------------------------------
(defun c:LCAFFIX ( / *error* ss pre suf cnt raw)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCAFFIX 批量前后缀] 请框选需要添加前后缀的文字对象: ")
  (setq ss (ssget '((0 . "TEXT,MTEXT"))))
  (if (not ss)
    (princ "\n未选择任何文字对象。")
    (progn
      (setq pre (getstring T "\n请输入要添加的前缀（无则直接回车）: "))
      (setq suf (getstring T "\n请输入要添加的后缀（无则直接回车）: "))
      (if (not pre) (setq pre ""))
      (if (not suf) (setq suf ""))
      (if (and (= pre "") (= suf ""))
        (princ "\n前缀与后缀均为空，未作修改。")
        (progn
          (setq cnt 0)
          (foreach en (lc:ss->elist ss)
            (setq raw (lc:get-entity-text en))
            (lc:set-entity-text en (strcat pre raw suf))
            (setq cnt (1+ cnt))
          )
          (princ (strcat "\n[LCAFFIX 完成] 已为 " (itoa cnt) " 个文字批量添加前后缀。"))
        )
      )
    )
  )
  (lc:end-session)
)

(princ)
