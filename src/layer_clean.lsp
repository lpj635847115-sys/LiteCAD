;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/layer_clean.lsp
;;; 说明: 模块一 —— 图层极速控制与图纸急救清理
;;; 包含命令: LCZ, LCPURGE, LCLOFF, LCLISO, LCLON, LCLMRG, LCLCUR
;;; ============================================================================

;; 将单个三维坐标点的 Z 值归零
(defun lc:pt-z0 (pt)
  (if (and pt (>= (length pt) 2))
    (list (car pt) (cadr pt) 0.0)
    pt
  )
)

;; 将单个图元在 WCS 下的标高与 Z 坐标归零（成功修改返回 T）
(defun lc:flatten-one (en / el typ norm changed pair code new-el sub sub-el obj pt)
  (setq el (entget en)
        typ (lc:dxf 0 el)
        norm (lc:dxf 210 el)
        changed nil
  )
  (cond
    ((= typ "LWPOLYLINE")
      (if (and (lc:dxf 38 el) (not (equal (lc:dxf 38 el) 0.0 1e-8)))
        (progn
          (lc:update-dxf el 38 0.0)
          (setq changed T)
        )
      )
    )
    ((= typ "POLYLINE")
      (if (and (lc:dxf 10 el) (not (equal (caddr (lc:dxf 10 el)) 0.0 1e-8)))
        (progn
          (lc:update-dxf el 10 (lc:pt-z0 (lc:dxf 10 el)))
          (setq changed T)
        )
      )
      (setq sub (entnext en))
      (while (and sub (/= (lc:dxf 0 (setq sub-el (entget sub))) "SEQEND"))
        (if (and (lc:dxf 10 sub-el) (not (equal (caddr (lc:dxf 10 sub-el)) 0.0 1e-8)))
          (progn
            (lc:update-dxf sub-el 10 (lc:pt-z0 (lc:dxf 10 sub-el)))
            (setq changed T)
          )
        )
        (setq sub (entnext sub))
      )
      (if changed (entupd en))
    )
    ((member typ '("LINE" "POINT" "CIRCLE" "ARC" "INSERT" "TEXT" "MTEXT" "DIMENSION" "SOLID" "TRACE" "3DFACE" "ELLIPSE" "HATCH"))
      (if (or (not norm)
              (and (equal (car norm) 0.0 1e-6)
                   (equal (cadr norm) 0.0 1e-6)
                   (> (caddr norm) 0.0)
              )
          )
        (progn
          (setq new-el '())
          (foreach pair el
            (setq code (car pair))
            (if (and (member code '(10 11 12 13 14 15 16))
                     (listp (cdr pair))
                     (= (length (cdr pair)) 3)
                     (not (equal (caddr (cdr pair)) 0.0 1e-8))
                )
              (progn
                (setq new-el (cons (cons code (lc:pt-z0 (cdr pair))) new-el))
                (setq changed T)
              )
              (setq new-el (cons pair new-el))
            )
          )
          (if changed (entmod (reverse new-el)))
        )
        (progn
          (setq obj (vlax-ename->vla-object en))
          (if (vlax-property-available-p obj 'InsertionPoint)
            (progn
              (setq pt (vlax-safearray->list (vlax-variant-value (vla-get-InsertionPoint obj))))
              (if (not (equal (caddr pt) 0.0 1e-8))
                (progn
                  (vl-catch-all-apply 'vla-Move
                    (list obj (vlax-3d-point pt) (vlax-3d-point (lc:pt-z0 pt)))
                  )
                  (setq changed T)
                )
              )
            )
          )
        )
      )
    )
  )
  changed
)

;;; ----------------------------------------------------------------------------
;;; 命令 1: LCZ —— 一键 Z 轴归零（拍平图纸，解决无法倒角/修剪/斜交测距错误）
;;; ----------------------------------------------------------------------------
(defun c:LCZ ( / *error* ss lst cnt)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCZ Z轴归零] 请框选要拍平的图元（直接回车则处理全图）: ")
  (setq ss (ssget))
  (if (not ss)
    (setq ss (ssget "_X" (list (cons 410 (getvar "CTAB")))))
  )
  (if (not ss)
    (princ "\n未找到可处理的图元。")
    (progn
      (setq lst (lc:ss->elist ss)
            cnt 0
      )
      (foreach en lst
        (if (lc:flatten-one en)
          (setq cnt (1+ cnt))
        )
      )
      (princ (strcat "\n[LCZ 完成] 共扫描 " (itoa (length lst)) " 个对象，已成功将 " (itoa cnt) " 个非零标高图元拍平至 Z=0。"))
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 2: LCPURGE —— 图纸深度瘦身（清理零长度线、空白文字、冗余块层与复制卡顿 Regapps）
;;; ----------------------------------------------------------------------------
(defun c:LCPURGE ( / *error* ss lst el typ zero-cnt empty-cnt p1 p2 len-ok val)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq zero-cnt 0
        empty-cnt 0
  )
  ;; 1. 扫描当前空间删除零长度线段与空白文字
  (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,TEXT,MTEXT"))))
  (if ss
    (foreach en (lc:ss->elist ss)
      (setq el  (entget en)
            typ (lc:dxf 0 el)
      )
      (cond
        ((= typ "LINE")
          (setq p1 (lc:dxf 10 el)
                p2 (lc:dxf 11 el)
          )
          (if (and p1 p2 (< (distance p1 p2) 1e-6))
            (progn (entdel en) (setq zero-cnt (1+ zero-cnt)))
          )
        )
        ((= typ "LWPOLYLINE")
          (setq len-ok (vl-catch-all-apply 'vlax-curve-getDistAtParam
                         (list en (vlax-curve-getEndParam en))
                       )
          )
          (if (and (not (vl-catch-all-error-p len-ok)) (< len-ok 1e-6))
            (progn (entdel en) (setq zero-cnt (1+ zero-cnt)))
          )
        )
        ((member typ '("TEXT" "MTEXT"))
          (setq val (lc:get-entity-text en))
          (if (= val "")
            (progn (entdel en) (setq empty-cnt (1+ empty-cnt)))
          )
        )
      )
    )
  )
  ;; 2. 执行三次标准 Purge 与 Regapps 清理（解决嵌套依赖与复制粘贴卡顿）
  (repeat 2
    (vl-catch-all-apply 'vla-PurgeAll (list (lc:acdoc)))
  )
  (vl-cmdf "_.-PURGE" "_R" "*" "_N")
  (vl-catch-all-apply 'vla-PurgeAll (list (lc:acdoc)))
  (princ
    (strcat
      "\n[LCPURGE 深度清理完成] 已清除零长度曲线 " (itoa zero-cnt)
      " 个、空白文字 " (itoa empty-cnt)
      " 个，并已完成未使用图层/图块/样式及冗余注册应用（RegApps）深度瘦身。"
    )
  )
  (lc:end-session)
)

;; 内部辅助：修改指定名称图层的开关状态（on-p 为 T 打开，nil 关闭）
(defun lc:set-layer-on (lay-name on-p / layers lay-obj)
  (setq layers (vla-get-Layers (lc:acdoc)))
  (setq lay-obj (vl-catch-all-apply 'vla-Item (list layers lay-name)))
  (if (not (vl-catch-all-error-p lay-obj))
    (vl-catch-all-apply 'vla-put-LayerOn (list lay-obj (if on-p :vlax-true :vlax-false)))
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 3: LCLOFF —— 点选对象极速关闭图层（支持连续点选）
;;; ----------------------------------------------------------------------------
(defun c:LCLOFF ( / *error* sel en lay cur-lay cnt)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq cnt 0)
  (while (setq sel (entsel "\n[LCLOFF 点选关层] 请点选要关闭图层的对象（回车结束）: "))
    (setq en      (car sel)
          lay     (lc:dxf 8 (entget en))
          cur-lay (getvar "CLAYER")
    )
    (if (= (strcase lay) (strcase cur-lay))
      (princ (strcat "\n提示: 图层 [" lay "] 为当前活动图层，已自动跳过以防误操作（请切换当前层后再关）。"))
      (progn
        (lc:set-layer-on lay nil)
        (setq cnt (1+ cnt))
        (princ (strcat "\n已关闭图层: " lay))
      )
    )
  )
  (princ (strcat "\n[LCLOFF 完成] 共关闭 " (itoa cnt) " 个图层。"))
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 4: LCLISO —— 框选隔离图层（仅保留选中对象的图层可见，隐藏其余图层）
;;; ----------------------------------------------------------------------------
(defun c:LCLISO ( / *error* ss keep-lays lay-up layers cnt)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCLISO 图层隔离] 请选择需要保留显示的图元: ")
  (setq ss (ssget))
  (if (not ss)
    (princ "\n未选择任何对象。")
    (progn
      (setq keep-lays '())
      (foreach en (lc:ss->elist ss)
        (setq lay-up (strcase (lc:dxf 8 (entget en))))
        (if (not (member lay-up keep-lays))
          (setq keep-lays (cons lay-up keep-lays))
        )
      )
      ;; 将第一个选中对象的图层设为当前图层，避免关闭当前层冲突
      (setvar "CLAYER" (lc:dxf 8 (entget (ssname ss 0))))
      (setq layers (vla-get-Layers (lc:acdoc))
            cnt 0
      )
      (vlax-for lay-obj layers
        (if (member (strcase (vla-get-Name lay-obj)) keep-lays)
          (vl-catch-all-apply 'vla-put-LayerOn (list lay-obj :vlax-true))
          (progn
            (vl-catch-all-apply 'vla-put-LayerOn (list lay-obj :vlax-false))
            (setq cnt (1+ cnt))
          )
        )
      )
      (princ (strcat "\n[LCLISO 完成] 已保留 " (itoa (length keep-lays)) " 个图层，隐藏其余 " (itoa cnt) " 个无关图层（输入 LCLON 可一键全开）。"))
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 5: LCLON —— 一键全开并解冻所有图层
;;; ----------------------------------------------------------------------------
(defun c:LCLON ( / *error* layers cur-up cnt)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq layers (vla-get-Layers (lc:acdoc))
        cur-up (strcase (getvar "CLAYER"))
        cnt    0
  )
  (vlax-for lay-obj layers
    (vl-catch-all-apply 'vla-put-LayerOn (list lay-obj :vlax-true))
    (if (/= (strcase (vla-get-Name lay-obj)) cur-up)
      (vl-catch-all-apply 'vla-put-Freeze (list lay-obj :vlax-false))
    )
    (setq cnt (1+ cnt))
  )
  (vla-Regen (lc:acdoc) acActiveViewport)
  (princ (strcat "\n[LCLON 完成] 已全部打开并解冻共 " (itoa cnt) " 个图层。"))
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 6: LCLMRG —— 点选合并图层（将源图层所有图元归并至目标图层）
;;; ----------------------------------------------------------------------------
(defun c:LCLMRG ( / *error* s1 s2 src-lay dst-lay ss cnt el)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq s1 (entsel "\n[LCLMRG 图层合并] 第1步 - 请点选【要被合并移走的源图层】上的任意对象: "))
  (if s1
    (progn
      (setq src-lay (lc:dxf 8 (entget (car s1))))
      (princ (strcat "\n已选源图层: [" src-lay "]"))
      (setq s2 (entsel "\n[LCLMRG 图层合并] 第2步 - 请点选【要并入的目标图层】上的任意对象: "))
      (if s2
        (progn
          (setq dst-lay (lc:dxf 8 (entget (car s2))))
          (if (= (strcase src-lay) (strcase dst-lay))
            (princ "\n源图层与目标图层相同，无需合并。")
            (progn
              (if (= (strcase src-lay) (strcase (getvar "CLAYER")))
                (setvar "CLAYER" dst-lay)
              )
              (setq ss  (ssget "_X" (list (cons 8 src-lay)))
                    cnt 0
              )
              (if ss
                (foreach en (lc:ss->elist ss)
                  (setq el (entget en))
                  (lc:update-dxf el 8 dst-lay)
                  (setq cnt (1+ cnt))
                )
              )
              ;; 尝试清理已排空的源图层
              (if (/= (strcase src-lay) "0")
                (vl-cmdf "_.-PURGE" "_LA" src-lay "_N")
              )
              (princ (strcat "\n[LCLMRG 完成] 已将源图层 [" src-lay "] 的 " (itoa cnt) " 个对象全部归并至 [" dst-lay "]。"))
            )
          )
        )
      )
    )
  )
  (lc:end-session)
)

(princ)

;;; ----------------------------------------------------------------------------
;;; 命令 7: LCLCUR —— 点选对象，将其所在图层置为当前图层（支持连续点选）
;;; ----------------------------------------------------------------------------
(defun c:LCLCUR ( / *error* sel en lay layers lay-obj res cnt going)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq cnt 0)
  (setq going T)
  (while going
    (setvar "ERRNO" 0)
    (setq sel (entsel "\n[LCLCUR 点选置为当前层] 请点选对象（回车结束）: "))
    (cond
      (sel
        (setq en  (car sel)
              lay (lc:dxf 8 (entget en))
        )
        (setq layers  (vla-get-Layers (lc:acdoc))
              lay-obj (vl-catch-all-apply 'vla-Item (list layers lay))
        )
    (if (vl-catch-all-error-p lay-obj)
      (princ (strcat "\n无法读取图层 [" lay "]，已跳过。"))
      (progn
        ;; 目标层若被冻结或关闭，先解冻并打开，否则无法设为当前层
        (if (= (vla-get-Freeze lay-obj) :vlax-true)
          (progn
            (vl-catch-all-apply 'vla-put-Freeze (list lay-obj :vlax-false))
            (princ (strcat "\n提示: 图层 [" lay "] 原为冻结状态，已自动解冻。"))
          )
        )
        (if (= (vla-get-LayerOn lay-obj) :vlax-false)
          (progn
            (vl-catch-all-apply 'vla-put-LayerOn (list lay-obj :vlax-true))
            (princ (strcat "\n提示: 图层 [" lay "] 原为关闭状态，已自动打开。"))
          )
        )
        (setq res (vl-catch-all-apply 'setvar (list "CLAYER" lay)))
        (if (vl-catch-all-error-p res)
          (princ (strcat "\n警告: 无法将图层 [" lay "] 置为当前层（可能为外部参照依赖层）。"))
          (progn
            (setq cnt (1+ cnt))
            (princ (strcat "\n当前图层已切换为: " lay))
          )
        )
      )
    )
      )
      ;; ERRNO = 7 表示点到空白处: 提示后继续; 否则(回车)结束
      ((= (getvar "ERRNO") 7)
        (princ "\n未点中对象，请重新点选（回车结束）。")
      )
      (T (setq going nil))
    )
  )
  (if (> cnt 0)
    (princ (strcat "\n[LCLCUR 完成] 当前图层: " (getvar "CLAYER")))
    (princ "\n[LCLCUR] 未切换图层。")
  )
  (lc:end-session)
  (princ)
)
