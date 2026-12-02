;;; ============================================================================
;;; LiteCAD - 轻量化 CAD 效率插件工具箱
;;; 文件: src/draw_dim.lsp
;;; 说明: 模块四 —— 快速几何绘图与尺寸标注增强
;;; 包含命令: LCAREA, LCCEN, LCDIMALIGN, LCBOX
;;; ============================================================================

;; 确保中心线型 CENTER 已加载，成功返回 "CENTER"，否则返回 nil（使用连续线）
(defun lc:ensure-center-ltype ( / ltypes)
  (if (tblsearch "LTYPE" "CENTER")
    "CENTER"
    (progn
      (setq ltypes (vla-get-Linetypes (lc:acdoc)))
      (vl-catch-all-apply 'vla-Load (list ltypes "CENTER" "acadiso.lin"))
      (if (not (tblsearch "LTYPE" "CENTER"))
        (vl-catch-all-apply 'vla-Load (list ltypes "CENTER" "acad.lin"))
      )
      (if (tblsearch "LTYPE" "CENTER") "CENTER" nil)
    )
  )
)

;;; ----------------------------------------------------------------------------
;;; 命令 15: LCAREA —— 闭合区域一键标注面积与周长
;;; ----------------------------------------------------------------------------
(defun c:LCAREA ( / *error* ss unit-mode a-scale l-scale a-unit l-unit txt-h
                    cnt area-v perim-v bb cx cy total-a)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCAREA 面积周长标注] 请框选闭合多段线、圆或填充图案: ")
  (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE,CIRCLE,ELLIPSE,SPLINE,HATCH"))))
  (if (not ss)
    (princ "\n未选择任何有效图形。")
    (progn
      (initget "MM M")
      (setq unit-mode (getkword "\n选择图形绘图单位 [毫米绘图转m2/m(MM)/米制1:1原值(M)] <MM>: "))
      (if (or (not unit-mode) (= unit-mode "MM"))
        (setq a-scale 0.000001
              l-scale 0.001
              a-unit  "m2"
              l-unit  "m"
        )
        (setq a-scale 1.0
              l-scale 1.0
              a-unit  ""
              l-unit  ""
        )
      )
      (setq txt-h   (lc:prompt-text-height "请输入面积标注文字高度")
            cnt     0
            total-a 0.0
      )
      (foreach en (lc:ss->elist ss)
        (setq area-v  (* (lc:safe-entity-area en) a-scale)
              perim-v (* (lc:safe-curve-length en) l-scale)
        )
        (if (> area-v 0.0)
          (progn
            (setq bb (lc:get-entity-bbox en))
            (if bb
              (progn
                (setq cx (* 0.5 (+ (caar bb) (caadr bb)))
                      cy (* 0.5 (+ (cadar bb) (cadadr bb)))
                )
                (lc:make-text
                  (list cx (+ cy (* txt-h 0.75)))
                  (strcat "S=" (rtos area-v 2 2) a-unit)
                  txt-h
                  T
                  2
                )
                (if (> perim-v 0.0)
                  (lc:make-text
                    (list cx (- cy (* txt-h 0.75)))
                    (strcat "L=" (rtos perim-v 2 2) l-unit)
                    (* txt-h 0.85)
                    T
                    3
                  )
                )
                (setq cnt     (1+ cnt)
                      total-a (+ total-a area-v)
                )
              )
            )
          )
        )
      )
      (princ (strcat "\n[LCAREA 完成] 已标注 " (itoa cnt) " 个闭合区域，合计总面积 = " (rtos total-a 2 2) " " a-unit "。"))
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 16: LCCEN —— 圆、圆弧或闭合矩形一键生成标准十字中心线
;;; ----------------------------------------------------------------------------
(defun c:LCCEN ( / *error* ss ltype cnt bb p1 p2 cx cy w h ext-x ext-y)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCCEN 自动中心线] 请框选圆、圆弧或闭合多段线图形: ")
  (setq ss (ssget '((0 . "CIRCLE,ARC,ELLIPSE,LWPOLYLINE"))))
  (if (not ss)
    (princ "\n未选择任何有效图形。")
    (progn
      (setq ltype (lc:ensure-center-ltype)
            cnt   0
      )
      (foreach en (lc:ss->elist ss)
        (setq bb (lc:get-entity-bbox en))
        (if bb
          (progn
            (setq p1    (car bb)
                  p2    (cadr bb)
                  cx    (* 0.5 (+ (car p1) (car p2)))
                  cy    (* 0.5 (+ (cadr p1) (cadr p2)))
                  w     (- (car p2) (car p1))
                  h     (- (cadr p2) (cadr p1))
                  ext-x (* (max w h) 0.12)
                  ext-y ext-x
            )
            (if (or (> w 1e-6) (> h 1e-6))
              (progn
                (lc:make-line
                  (list (- (car p1) ext-x) cy)
                  (list (+ (car p2) ext-x) cy)
                  1
                  ltype
                )
                (lc:make-line
                  (list cx (- (cadr p1) ext-y))
                  (list cx (+ (cadr p2) ext-y))
                  1
                  ltype
                )
                (setq cnt (1+ cnt))
              )
            )
          )
        )
      )
      (princ (strcat "\n[LCCEN 完成] 已为 " (itoa cnt) " 个图形自动添加十字中心线。"))
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 17: LCDIMALIGN —— 线性与斜向尺寸标注一键平齐
;;; 算法原理: 根据尺寸标注旋转角（组码50）或测量起止点（组码13/14）计算尺寸线法向，
;;;           将尺寸线定位点（组码10）沿法向平移至用户点击的基准线上
;;; ----------------------------------------------------------------------------
(defun c:LCDIMALIGN ( / *error* ss ref-pt cnt el p10 p13 p14 ang dir-ang norm-ang
                        nx ny delta new-p10 dim-type)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCDIMALIGN 标注平齐] 请框选需要拉齐的线性或对齐尺寸标注: ")
  (setq ss (ssget '((0 . "DIMENSION"))))
  (if (not ss)
    (princ "\n未选择任何尺寸标注对象。")
    (progn
      (setq ref-pt (getpoint "\n请点击尺寸线对齐的目标基准点位置: "))
      (if ref-pt
        (progn
          (setq cnt 0)
          (foreach en (lc:ss->elist ss)
            (setq el       (entget en)
                  p10      (lc:dxf 10 el)
                  p13      (lc:dxf 13 el)
                  p14      (lc:dxf 14 el)
                  ang      (lc:dxf 50 el)
                  dim-type (logand (lc:dxf 70 el) 7)
            )
            ;; dim-type: 0=转角线性标注(组码50为尺寸线角度), 1=对齐标注(沿p13->p14方向)
            (cond
              ((= dim-type 0)
                (setq dir-ang (if ang ang 0.0))
              )
              ((and (= dim-type 1) p13 p14 (> (distance p13 p14) 1e-6))
                (setq dir-ang (angle p13 p14))
              )
              (T (setq dir-ang nil))
            )
            (if (and dir-ang p10)
              (progn
                (setq norm-ang (+ dir-ang (* 0.5 pi))
                      nx       (cos norm-ang)
                      ny       (sin norm-ang)
                      delta    (+ (* (- (car ref-pt) (car p10)) nx)
                                  (* (- (cadr ref-pt) (cadr p10)) ny)
                               )
                      new-p10  (list
                                 (+ (car p10) (* delta nx))
                                 (+ (cadr p10) (* delta ny))
                                 (caddr p10)
                               )
                )
                (lc:update-dxf el 10 new-p10)
                (setq cnt (1+ cnt))
              )
            )
          )
          (princ (strcat "\n[LCDIMALIGN 完成] 已将 " (itoa cnt) " 个尺寸标注精准拉齐。"))
        )
      )
    )
  )
  (lc:end-session)
)

;;; ----------------------------------------------------------------------------
;;; 命令 18: LCBOX —— 框选任意复杂对象一键绘制最小外包络矩形框（支持外扩间距）
;;; ----------------------------------------------------------------------------
(defun c:LCBOX ( / *error* ss bb off p1 p2 w h)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO"))
  (princ "\n[LCBOX 最小外包络框] 请框选要生成外轮廓矩形的对象组合: ")
  (setq ss (ssget))
  (if (not ss)
    (princ "\n未选择任何对象。")
    (progn
      (setq bb (lc:get-ss-bbox (lc:ss->elist ss)))
      (if (not bb)
        (princ "\n无法计算所选对象的有效几何边界。")
        (progn
          (setq off (getdist "\n请输入矩形框向外偏移间距 <0.0>: "))
          (if (not off) (setq off 0.0))
          (setq p1 (list (- (caar bb) off) (- (cadar bb) off))
                p2 (list (+ (caadr bb) off) (+ (cadadr bb) off))
                w  (- (car p2) (car p1))
                h  (- (cadr p2) (cadr p1))
          )
          (lc:make-rect p1 p2 3)
          (princ (strcat "\n[LCBOX 完成] 已生成外包络矩形框，总宽 W = "
                         (rtos w 2 2) "，总高 H = " (rtos h 2 2) "。"))
        )
      )
    )
  )
  (lc:end-session)
)

(princ)
