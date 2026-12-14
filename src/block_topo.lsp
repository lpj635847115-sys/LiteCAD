;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/block_topo.lsp
;;; 说明: 模块六 —— 图块维护与算量前置拓扑修复
;;; 包含命令: LCBLKBASE, LCBLKREP, LCJ, LCOVER, LCGAP
;;; ============================================================================

;; 临时解锁全部被锁定的图层，返回被解锁图层对象列表以便操作后恢复
(defun lc:unlock-all-layers ( / locked lay-obj)
  (setq locked '())
  (vlax-for lay-obj (vla-get-Layers (lc:acdoc))
    (if (= (vla-get-Lock lay-obj) :vlax-true)
      (progn
        (vl-catch-all-apply 'vla-put-Lock (list lay-obj :vlax-false))
        (setq locked (cons lay-obj locked))
      )
    )
  )
  locked
)

;; 恢复之前临时解锁的图层锁定状态
(defun lc:relock-layers (locked-lst / lay-obj)
  (foreach lay-obj locked-lst
    (vl-catch-all-apply 'vla-put-Lock (list lay-obj :vlax-true))
  )
)

;; 将局部块坐标向量 (dx dy dz) 按块参照的缩放与旋转变换为世界偏移向量
(defun lc:bcs-delta->wcs (delta-b sx sy sz rot / rx ry)
  (setq rx (* (car delta-b) sx)
        ry (* (cadr delta-b) sy)
  )
  (list
    (- (* rx (cos rot)) (* ry (sin rot)))
    (+ (* rx (sin rot)) (* ry (cos rot)))
    (* (caddr delta-b) sz)
  )
)

;; 将世界坐标偏移向量 (vx vy vz) 逆变换回块定义局部坐标系偏移向量
(defun lc:wcs-delta->bcs (delta-w sx sy sz rot / ux uy)
  (setq ux (+ (* (car delta-w) (cos rot)) (* (cadr delta-w) (sin rot)))
        uy (+ (* (- (car delta-w)) (sin rot)) (* (cadr delta-w) (cos rot)))
  )
  (list
    (/ ux sx)
    (/ uy sy)
    (if (not (equal sz 0.0 1e-8)) (/ (caddr delta-w) sz) 0.0)
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 21 (v1.2): LCBLKBASE —— 原位修改图块基点（自动补偿全图同名块，绝不跑位）
;;; ----------------------------------------------------------------------------
(defun c:LCBLKBASE ( / *error* sel en obj blk-name blk-def new-pt ins-pt
                       sx sy sz rot delta-w delta-b locked-lays
                       sub-obj blk-cnt att-var att-pts pair
                       ref-sx ref-sy ref-sz ref-rot ref-dw
                       att old-p cur-p diff-p lay-def)
  (defun *error* (msg)
    (if locked-lays (lc:relock-layers locked-lays))
    (lc:handle-error msg)
  )
  (lc:begin-session '("CMDECHO"))
  (setq locked-lays nil)
  (setq sel (entsel "\n[LCBLKBASE 原位改块基点] 请点选要修改基点的图块参照: "))
  (if (not sel)
    (princ "\n未选择任何对象。")
    (progn
      (setq en (car sel))
      (if (/= (lc:dxf 0 (entget en)) "INSERT")
        (princ "\n所选对象不是图块参照（INSERT）。")
        (progn
          (setq obj      (vlax-ename->vla-object en)
                blk-name (vla-get-Name obj)
                blk-def  (vla-Item (vla-get-Blocks (lc:acdoc)) blk-name)
          )
          (cond
            ((= (vla-get-IsXRef blk-def) :vlax-true)
              (princ "\n不支持直接修改外部参照（XRef）的基点。")
            )
            ((= (substr blk-name 1 1) "*")
              (princ "\n所选图块为匿名块或动态块变体，请先在块定义中处理常规命名图块。")
            )
            (T
              (setq sx  (vla-get-XScaleFactor obj)
                    sy  (vla-get-YScaleFactor obj)
                    sz  (vla-get-ZScaleFactor obj)
                    rot (vla-get-Rotation obj)
              )
              (if (or (equal sx 0.0 1e-8) (equal sy 0.0 1e-8))
                (princ "\n所选图块存在零比例缩放，无法计算逆变换。")
                (progn
                  (setq ins-pt (vlax-safearray->list (vlax-variant-value (vla-get-InsertionPoint obj))))
                  (setq new-pt (getpoint ins-pt "\n请点击该图块的【新基点】位置: "))
                  (if new-pt
                    (progn
                      (setq new-pt (trans new-pt 1 0)
                            delta-w (mapcar '- new-pt ins-pt)
                            delta-b (lc:wcs-delta->bcs delta-w sx sy sz rot)
                      )
                      (if (< (distance '(0.0 0.0 0.0) delta-b) 1e-8)
                        (princ "\n新基点与原基点重合，无需修改。")
                        (progn
                          ;; 临时解锁锁定图层，防止块内图元或锁定层块参照移动失败
                          (setq locked-lays (lc:unlock-all-layers))
                          ;; 1. 反向平移块定义内的全部子图元，使新基点落到局部原点 (0,0,0)
                          (vlax-for sub-obj blk-def
                            (vl-catch-all-apply 'vla-Move
                              (list sub-obj (vlax-3d-point delta-b) (vlax-3d-point '(0.0 0.0 0.0)))
                            )
                          )
                          ;; 2. 遍历所有布局空间，按每个同名块参照各自的旋转/缩放正向补偿插入点
                          (setq blk-cnt 0)
                          (vlax-for lay-def (vla-get-Layouts (lc:acdoc))
                            (vlax-for sub-obj (vla-get-Block lay-def)
                              (if (and (= (vla-get-ObjectName sub-obj) "AcDbBlockReference")
                                       (= (strcase (vla-get-Name sub-obj)) (strcase blk-name))
                                  )
                                (progn
                                  (setq ref-sx  (vla-get-XScaleFactor sub-obj)
                                        ref-sy  (vla-get-YScaleFactor sub-obj)
                                        ref-sz  (vla-get-ZScaleFactor sub-obj)
                                        ref-rot (vla-get-Rotation sub-obj)
                                        ref-dw  (lc:bcs-delta->wcs delta-b ref-sx ref-sy ref-sz ref-rot)
                                        att-pts '()
                                  )
                                  ;; 记录已有属性的原始坐标以便自校验原位钉住
                                  (if (= (vla-get-HasAttributes sub-obj) :vlax-true)
                                    (progn
                                      (setq att-var (vl-catch-all-apply 'vla-GetAttributes (list sub-obj)))
                                      (if (not (vl-catch-all-error-p att-var))
                                        (foreach att (vlax-safearray->list (vlax-variant-value att-var))
                                          (setq old-p (vlax-safearray->list (vlax-variant-value (vla-get-InsertionPoint att)))
                                                att-pts (cons (cons att old-p) att-pts)
                                          )
                                        )
                                      )
                                    )
                                  )
                                  ;; 移动块参照完成补偿
                                  (vl-catch-all-apply 'vla-Move
                                    (list sub-obj (vlax-3d-point '(0.0 0.0 0.0)) (vlax-3d-point ref-dw))
                                  )
                                  ;; 若属性随块移动了位置，自适应反移回原坐标
                                  (foreach pair att-pts
                                    (setq att   (car pair)
                                          old-p (cdr pair)
                                          cur-p (vlax-safearray->list (vlax-variant-value (vla-get-InsertionPoint att)))
                                          diff-p (mapcar '- old-p cur-p)
                                    )
                                    (if (> (distance '(0.0 0.0 0.0) diff-p) 1e-8)
                                      (vl-catch-all-apply 'vla-Move
                                        (list att (vlax-3d-point '(0.0 0.0 0.0)) (vlax-3d-point diff-p))
                                      )
                                    )
                                  )
                                  (setq blk-cnt (1+ blk-cnt))
                                )
                              )
                            )
                          )
                          (lc:relock-layers locked-lays)
                          (setq locked-lays nil)
                          (vla-Regen (lc:acdoc) acAllViewports)
                          (princ (strcat "\n[LCBLKBASE 完成] 图块 [" blk-name "] 基点已更新，已自动原位补偿全图 "
                                         (itoa blk-cnt) " 个同名参照（图面位置零偏移）。"))
                        )
                      )
                    )
                  )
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
;;; 命令 22 (v1.2): LCBLKREP —— 图块批量原位替换（保留坐标/缩放/旋转/图层并继承同名属性）
;;; ----------------------------------------------------------------------------
(defun c:LCBLKREP ( / *error* sel dst-name ss space cnt en old-obj old-name
                      ins-pt sx sy sz rot lay col ltype old-attrs
                      new-obj att-var att-lst att tag kv)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (setq sel (entsel "\n[LCBLKREP 批量替换图块] 第1步 - 请点选作为【目标模板的新图块】（直接回车可手动输入块名）: "))
  (cond
    ((and sel (= (lc:dxf 0 (entget (car sel))) "INSERT"))
      (setq dst-name (lc:get-block-name (car sel)))
    )
    ((not sel)
      (setq dst-name (getstring T "\n请输入图纸中已存在的目标新图块名称: "))
      (if (or (not dst-name) (= (lc:str-trim dst-name) "") (not (tblsearch "BLOCK" dst-name)))
        (progn
          (princ "\n当前图纸中未找到该名称的图块定义。")
          (setq dst-name nil)
        )
      )
    )
    (T
      (princ "\n所选模板对象不是图块参照。")
      (setq dst-name nil)
    )
  )

  (if dst-name
    (progn
      (princ (strcat "\n已选定目标新图块: [" dst-name "]"))
      (princ "\n第2步 - 请框选需要被批量替换的【旧图块参照】: ")
      (setq ss (ssget '((0 . "INSERT"))))
      (if (not ss)
        (princ "\n未选择任何旧图块。")
        (progn
          (setq space (lc:active-space)
                cnt   0
          )
          (foreach en (lc:ss->elist ss)
            (setq old-obj  (vlax-ename->vla-object en)
                  old-name (lc:get-block-name en)
            )
            (if (/= (strcase old-name) (strcase dst-name))
              (progn
                (setq ins-pt    (vla-get-InsertionPoint old-obj)
                      sx        (vla-get-XScaleFactor old-obj)
                      sy        (vla-get-YScaleFactor old-obj)
                      sz        (vla-get-ZScaleFactor old-obj)
                      rot       (vla-get-Rotation old-obj)
                      lay       (vla-get-Layer old-obj)
                      col       (vla-get-Color old-obj)
                      ltype     (vla-get-Linetype old-obj)
                      old-attrs (lc:get-block-attrs en)
                )
                (setq new-obj
                  (vl-catch-all-apply 'vla-InsertBlock
                    (list space ins-pt dst-name sx sy sz rot)
                  )
                )
                (if (not (vl-catch-all-error-p new-obj))
                  (progn
                    (vl-catch-all-apply 'vla-put-Layer (list new-obj lay))
                    (vl-catch-all-apply 'vla-put-Color (list new-obj col))
                    (vl-catch-all-apply 'vla-put-Linetype (list new-obj ltype))
                    ;; 若新旧图块存在同名属性标签，自动无损继承属性值
                    (if (and old-attrs (= (vla-get-HasAttributes new-obj) :vlax-true))
                      (progn
                        (setq att-var (vl-catch-all-apply 'vla-GetAttributes (list new-obj)))
                        (if (not (vl-catch-all-error-p att-var))
                          (foreach att (vlax-safearray->list (vlax-variant-value att-var))
                            (setq tag (strcase (lc:str-trim (vla-get-TagString att)))
                                  kv  (assoc tag old-attrs)
                            )
                            (if kv
                              (vl-catch-all-apply 'vla-put-TextString (list att (cdr kv)))
                            )
                          )
                        )
                      )
                    )
                    (vl-catch-all-apply 'vla-Delete (list old-obj))
                    (setq cnt (1+ cnt))
                  )
                )
              )
            )
          )
          (princ (strcat "\n[LCBLKREP 完成] 已成功将 " (itoa cnt) " 个旧图块原位替换为 [" dst-name "]（位置/角度/比例与同名属性已完整保留）。"))
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 23 (v1.2): LCJ —— 框选零散直线、圆弧与多段线一键智能连接为多段线
;;; ----------------------------------------------------------------------------
(defun c:LCJ ( / *error* ss before-cnt fuzz)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO" "PEDITACCEPT" "OSMODE"))
  (princ "\n[LCJ 一键连多段线] 请框选首尾相接的直线、圆弧或多段线: ")
  (setq ss (ssget '((0 . "LINE,ARC,LWPOLYLINE,POLYLINE"))))
  (if (not ss)
    (princ "\n未选择可连接的曲线对象。")
    (progn
      (setq before-cnt (sslength ss))
      (initget 4)
      (setq fuzz (getdist "\n请输入端点合并容差（模糊距离） <0.01>: "))
      (if (not fuzz) (setq fuzz 0.01))
      (setvar "PEDITACCEPT" 1)
      (setvar "OSMODE" 0)
      (vl-cmdf "_.PEDIT" "_M" ss "" "_J" fuzz "")
      ;; 若极少数情况下命令行仍在 PEDIT 菜单内，补发回车安全退出
      (while (> (getvar "CMDACTIVE") 0)
        (vl-cmdf "")
      )
      (princ (strcat "\n[LCJ 完成] 已对 " (itoa before-cnt) " 个选中曲线对象执行智能合并（合并容差 = " (rtos fuzz 2 4) "）。"))
    )
  )
  (lc:end-session)
)

;; 辅助：根据容差自动推导用于几何去重的格式化小数位
(defun lc:tol->prec (tol)
  (cond
    ((>= tol 1.0)    0)
    ((>= tol 0.1)    1)
    ((>= tol 0.01)   2)
    ((>= tol 0.001)  3)
    ((>= tol 0.0001) 4)
    (T               5)
  )
)

;; 辅助：将实数按容差量化并格式化为规范无负零字符串（用双精度 rtos 避免 32 位整型在大地坐标下溢出）
(defun lc:fmt-quant (val tol prec / snapped)
  (setq snapped (* (float tol) (atof (rtos (/ (float val) tol) 2 0))))
  (if (< (abs snapped) (* tol 0.5))
    "0"
    (rtos snapped 2 prec)
  )
)

;; 辅助：构造单个图元的规范几何签名键（方向无关的 LINE、圆、圆弧、文字）
(defun lc:entity-dup-key (en tol prec / el typ p1 p2 k1 k2 cen r sa ea txt)
  (setq el  (entget en)
        typ (lc:dxf 0 el)
  )
  (cond
    ((= typ "LINE")
      (setq p1 (lc:dxf 10 el)
            p2 (lc:dxf 11 el)
            k1 (strcat (lc:fmt-quant (car p1) tol prec) "," (lc:fmt-quant (cadr p1) tol prec))
            k2 (strcat (lc:fmt-quant (car p2) tol prec) "," (lc:fmt-quant (cadr p2) tol prec))
      )
      ;; 保证反向重合线 A->B 与 B->A 生成完全相同的签名
      (if (<= k1 k2)
        (strcat "L|" k1 "|" k2)
        (strcat "L|" k2 "|" k1)
      )
    )
    ((= typ "CIRCLE")
      (setq cen (lc:dxf 10 el)
            r   (lc:dxf 40 el)
      )
      (strcat "C|" (lc:fmt-quant (car cen) tol prec) "," (lc:fmt-quant (cadr cen) tol prec)
              "|" (lc:fmt-quant r tol prec))
    )
    ((= typ "ARC")
      (setq cen (lc:dxf 10 el)
            r   (lc:dxf 40 el)
            sa  (lc:dxf 50 el)
            ea  (lc:dxf 51 el)
      )
      (strcat "A|" (lc:fmt-quant (car cen) tol prec) "," (lc:fmt-quant (cadr cen) tol prec)
              "|" (lc:fmt-quant r tol prec)
              "|" (lc:fmt-quant sa tol prec)
              "|" (lc:fmt-quant ea tol prec))
    )
    ((member typ '("TEXT" "MTEXT"))
      (setq p1  (lc:dxf 10 el)
            txt (lc:get-entity-text en)
      )
      (strcat "T|" (lc:fmt-quant (car p1) tol prec) "," (lc:fmt-quant (cadr p1) tol prec)
              "|" txt)
    )
    (T nil)
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 24 (v1.2): LCOVER —— 一键清除完全重合的重叠线段、圆弧与重复文字（纯源码 O(N log N) 去重）
;;; ----------------------------------------------------------------------------
(defun c:LCOVER ( / *error* ss tol prec pairs en key sorted prev-key del-geom del-txt item typ)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCOVER 重线与重字清理] 请框选需要查重清理的图形与文字（直接回车扫描全图）: ")
  (setq ss (ssget '((0 . "LINE,CIRCLE,ARC,TEXT,MTEXT"))))
  (if (not ss)
    (setq ss (ssget "_X" (list '(0 . "LINE,CIRCLE,ARC,TEXT,MTEXT") (cons 410 (getvar "CTAB")))))
  )
  (if (not ss)
    (princ "\n未找到可查重的对象。")
    (progn
      (initget 6)
      (setq tol (getreal "\n请输入重合判定容差 <0.001>: "))
      (if (not tol) (setq tol 0.001))
      (setq prec  (lc:tol->prec tol)
            pairs '()
      )
      (foreach en (lc:ss->elist ss)
        (setq key (lc:entity-dup-key en tol prec))
        (if key
          (setq pairs (cons (cons key en) pairs))
        )
      )
      ;; 按签名排序后单遍线性扫描删除重复副本（O(N log N) 高性能）
      (setq sorted   (vl-sort pairs '(lambda (a b) (< (car a) (car b))))
            prev-key nil
            del-geom 0
            del-txt  0
      )
      (foreach item sorted
        (if (and prev-key (= (car item) prev-key))
          (progn
            (setq typ (lc:dxf 0 (entget (cdr item))))
            (entdel (cdr item))
            (if (member typ '("TEXT" "MTEXT"))
              (setq del-txt  (1+ del-txt))
              (setq del-geom (1+ del-geom))
            )
          )
          (setq prev-key (car item))
        )
      )
      (princ (strcat "\n[LCOVER 清理完成] 共扫描 " (itoa (length pairs))
                     " 个对象，已清除完全重合的冗余线段/圆弧 " (itoa del-geom)
                     " 个、重复文字 " (itoa del-txt) " 个。"))
    )
  )
  (lc:end-session)
)

;; 内部辅助：确保缺口检查标记图层 LC_GAP_MARK 存在
(defun lc:ensure-gap-layer ( / layers lay-obj)
  (if (not (tblsearch "LAYER" "LC_GAP_MARK"))
    (progn
      (setq layers  (vla-get-Layers (lc:acdoc))
            lay-obj (vla-Add layers "LC_GAP_MARK")
      )
      (vla-put-Color lay-obj 1)
    )
  )
  "LC_GAP_MARK"
)

;; 内部辅助：在缺口坐标处绘制醒目的红色圆圈与十字标靶
(defun lc:draw-gap-marker (pt rad lay / x y)
  (setq x (car pt)
        y (cadr pt)
  )
  (entmakex
    (list
      '(0 . "CIRCLE")
      (cons 8 lay)
      (cons 10 (list x y 0.0))
      (cons 40 rad)
      '(62 . 1)
    )
  )
  (entmakex
    (list
      '(0 . "LINE")
      (cons 8 lay)
      (cons 10 (list (- x (* rad 1.4)) y 0.0))
      (cons 11 (list (+ x (* rad 1.4)) y 0.0))
      '(62 . 6)
    )
  )
  (entmakex
    (list
      '(0 . "LINE")
      (cons 8 lay)
      (cons 10 (list x (- y (* rad 1.4)) 0.0))
      (cons 11 (list x (+ y (* rad 1.4)) 0.0))
      '(62 . 6)
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 25 (v1.2): LCGAP —— 闭合边界缺口红圈检查器（一眼揪出 HATCH 填充漏气断口）
;;; ----------------------------------------------------------------------------
(defun c:LCGAP ( / *error* mode ss-del cnt ss tol end-pts en closed-p ps pe
                   bb diag rad sorted-pts n i j pi-pt pj-pt deg open-pts lay p)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (initget "Check Clear")
  (setq mode (getkword "\n[LCGAP 缺口检查] 选择操作 [检查缺口并画红圈(Check)/一键清除历史红圈标记(Clear)] <Check>: "))
  (if (not mode) (setq mode "Check"))

  (if (= mode "Clear")
    (progn
      (setq ss-del (ssget "_X" '((8 . "LC_GAP_MARK")))
            cnt    0
      )
      (if ss-del
        (foreach en (lc:ss->elist ss-del)
          (entdel en)
          (setq cnt (1+ cnt))
        )
      )
      (princ (strcat "\n[LCGAP 完成] 已清空图层 [LC_GAP_MARK] 上的 " (itoa cnt) " 个历史缺口标记图元。"))
    )
    (progn
      (princ "\n请框选要检查闭合性的边界曲线（直线、圆弧、多段线、样条曲线）: ")
      (setq ss (ssget '((0 . "LINE,ARC,LWPOLYLINE,POLYLINE,SPLINE"))))
      (if (not ss)
        (princ "\n未选择任何曲线对象。")
        (progn
          (initget 6)
          (setq tol (getreal "\n请输入端点相接容差（超过此距离视为缺口） <0.01>: "))
          (if (not tol) (setq tol 0.01))

          (setq end-pts '())
          (foreach en (lc:ss->elist ss)
            (setq closed-p (vl-catch-all-apply 'vlax-curve-isClosed (list en)))
            (if (or (vl-catch-all-error-p closed-p) (not closed-p))
              (progn
                (setq ps (vl-catch-all-apply 'vlax-curve-getStartPoint (list en))
                      pe (vl-catch-all-apply 'vlax-curve-getEndPoint (list en))
                )
                (if (and (not (vl-catch-all-error-p ps))
                         (not (vl-catch-all-error-p pe))
                         (> (distance (list (car ps) (cadr ps)) (list (car pe) (cadr pe))) tol)
                    )
                  (setq end-pts (cons (list (car ps) (cadr ps) 0.0)
                                      (cons (list (car pe) (cadr pe) 0.0) end-pts)
                                )
                  )
                )
              )
            )
          )

          (if (not end-pts)
            (princ "\n[LCGAP 结果] 恭喜！所有选中曲线均已自身闭合，未发现任何断口。")
            (progn
              ;; 按 X 坐标排序并滑窗统计每个端点的邻域连接度数
              (setq sorted-pts (vl-sort end-pts '(lambda (a b) (< (car a) (car b))))
                    n          (length sorted-pts)
                    open-pts   '()
                    i          0
              )
              (while (< i n)
                (setq pi-pt (nth i sorted-pts)
                      deg   1
                      j     (1- i)
                )
                ;; 向左滑窗检查
                (while (and (>= j 0) (<= (- (car pi-pt) (car (nth j sorted-pts))) tol))
                  (if (<= (distance pi-pt (nth j sorted-pts)) tol)
                    (setq deg (1+ deg))
                  )
                  (setq j (1- j))
                )
                ;; 向右滑窗检查
                (setq j (1+ i))
                (while (and (< j n) (<= (- (car (nth j sorted-pts)) (car pi-pt)) tol))
                  (if (<= (distance pi-pt (nth j sorted-pts)) tol)
                    (setq deg (1+ deg))
                  )
                  (setq j (1+ j))
                )
                ;; 仅出现 1 次的孤立端点即为未闭合漏气缺口
                (if (= deg 1)
                  (setq open-pts (cons pi-pt open-pts))
                )
                (setq i (1+ i))
              )

              (if (not open-pts)
                (princ "\n[LCGAP 结果] 恭喜！所选边界全部首尾严密相接，未发现漏气缺口。")
                (progn
                  (setq bb   (lc:get-ss-bbox (lc:ss->elist ss))
                        diag (if bb (distance (car bb) (cadr bb)) 1000.0)
                        rad  (max (* diag 0.015) (* tol 5.0) 1.0)
                        lay  (lc:ensure-gap-layer)
                  )
                  (foreach p open-pts
                    (lc:draw-gap-marker p rad lay)
                  )
                  (princ (strcat "\n[LCGAP 结果] 共发现 " (itoa (length open-pts))
                                 " 处未闭合悬挂缺口！已在图层 [LC_GAP_MARK] 用红圈标靶定位（修补后运行 LCGAP -> Clear 可一键清除标记）。"))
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
