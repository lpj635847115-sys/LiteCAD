// ============================================================================
// LiteCAD - 轻量化 CAD 效率插件工具箱
// 文件: ui/litecad.dcl
// 说明: 可视化总控面板对话框定义（输入命令 LC 打开，点击按钮即刻启动功能）
// ============================================================================

litecad_main_dialog : dialog {
  label = "LiteCAD 轻量化效率工具箱 v1.2 (输入 LC 随时呼出)";
  spacer_1;

  : row {
    // 左侧功能区：图层急救 (7) + 算量与双向导表 (5) + 图框拆图 (3) + 上手体验 (2)
    : column {
      : boxed_column {
        label = "一、图层控制与图纸急救";
        : button { key = "cmd_LCZ";     label = "[LCZ]     一键 Z 轴归零 (拍平图纸)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCPURGE"; label = "[LCPURGE] 图纸深度瘦身 (清卡顿垃圾)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCLOFF";  label = "[LCLOFF]  点选对象极速关层";         width = 36; fixed_width = true; }
        : button { key = "cmd_LCLISO";  label = "[LCLISO]  框选对象图层隔离";         width = 36; fixed_width = true; }
        : button { key = "cmd_LCLON";   label = "[LCLON]   一键全开并解冻图层";       width = 36; fixed_width = true; }
        : button { key = "cmd_LCLMRG";  label = "[LCLMRG]  点选源层归并至目标层";     width = 36; fixed_width = true; }
        : button { key = "cmd_LCLCUR";  label = "[LCLCUR]  点选对象置其图层为当前层";   width = 36; fixed_width = true; }
      }

      : boxed_column {
        label = "三、工程算量与 Excel 双向互通";
        : button { key = "cmd_LCSTAT";   label = "[LCSTAT]   框选综合算量汇总 (表/CSV)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCT2CSV";  label = "[LCT2CSV]  CAD 假表格智能导出 Excel";  width = 36; fixed_width = true; }
        : button { key = "cmd_LCCSV2T";  label = "[LCCSV2T]  CSV 导入生成 CAD 原生表格"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCCRD";    label = "[LCCRD]    拐点坐标批量提取与展号";    width = 36; fixed_width = true; }
        : button { key = "cmd_LCIMPCRD"; label = "[LCIMPCRD] 读取 CSV 坐标批量展点连线"; width = 36; fixed_width = true; }
      }

      : boxed_column {
        label = "五、图框目录与批量拆图";
        : button { key = "cmd_LCCAT";       label = "[LCCAT]       多图框生成《图纸目录》";   width = 36; fixed_width = true; }
        : button { key = "cmd_LCSPLIT";     label = "[LCSPLIT]     多图框批量拆分为独立 DWG"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCBATCHATTR"; label = "[LCBATCHATTR] 多图框属性批量同步修改";   width = 36; fixed_width = true; }
      }

      : boxed_column {
        label = "上手体验与快捷配置";
        : button { key = "cmd_LCDEMO";  label = "[LCDEMO]  一键生成全功能测试样图"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCALIAS"; label = "[LCALIAS] 两字母极速短别名开关";   width = 36; fixed_width = true; }
      }
    }

    // 右侧功能区：文字排版与三剑客 (9) + 快速绘图标注 (4) + 图块维护与拓扑修复 (5)
    : column {
      : boxed_column {
        label = "二、文字排版、编号与深度编辑";
        : button { key = "cmd_LCNUM";   label = "[LCNUM]   智能递增编号刷 (替换/新建)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCSUM";   label = "[LCSUM]   框选数字文字一键求和统计";   width = 36; fixed_width = true; }
        : button { key = "cmd_LCCALC";  label = "[LCCALC]  数字/标高批量加减乘除";      width = 36; fixed_width = true; }
        : button { key = "cmd_LCALIGN"; label = "[LCALIGN] 独立文字对齐与竖向等距";     width = 36; fixed_width = true; }
        : button { key = "cmd_LCAFFIX"; label = "[LCAFFIX] 文字批量添加前后缀";         width = 36; fixed_width = true; }
        : button { key = "cmd_LCTCOPY"; label = "[LCTCOPY] 文字内容刷 (保留目标格式)";  width = 36; fixed_width = true; }
        : button { key = "cmd_LCTJOIN"; label = "[LCTJOIN] 零碎单行/多行文字智能合并";  width = 36; fixed_width = true; }
        : button { key = "cmd_LCFIND";  label = "[LCFIND]  框选区域极速批量查找替换";   width = 36; fixed_width = true; }
        : button { key = "cmd_LCTHT";   label = "[LCTHT]   框选文字批量统一字高";       width = 36; fixed_width = true; }
      }

      : boxed_column {
        label = "四、快速绘图与标注增强";
        : button { key = "cmd_LCAREA";     label = "[LCAREA]     闭合区域标面积与周长";   width = 36; fixed_width = true; }
        : button { key = "cmd_LCCEN";      label = "[LCCEN]      圆/矩形自动加十字中心线"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCDIMALIGN"; label = "[LCDIMALIGN] 尺寸标注一键拉齐";       width = 36; fixed_width = true; }
        : button { key = "cmd_LCBOX";      label = "[LCBOX]      生成最小外包络矩形框";   width = 36; fixed_width = true; }
      }

      : boxed_column {
        label = "六、图块维护与拓扑修复";
        : button { key = "cmd_LCBLKBASE"; label = "[LCBLKBASE] 原位修改图块基点 (不跑位)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCBLKREP";  label = "[LCBLKREP]  图块批量原位替换 (留属性)"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCJ";       label = "[LCJ]       散碎线段一键连为多段线";   width = 36; fixed_width = true; }
        : button { key = "cmd_LCOVER";    label = "[LCOVER]    清除完全重合的重线与重字"; width = 36; fixed_width = true; }
        : button { key = "cmd_LCGAP";     label = "[LCGAP]     闭合边界缺口红圈检查";     width = 36; fixed_width = true; }
      }
    }
  }

  spacer_1;
  : row {
    alignment = centered;
    : button {
      key = "cmd_LCHELP";
      label = "[LCHELP] 命令行 35 命令速查表";
      width = 32;
      fixed_width = true;
    }
    : button {
      key = "cancel";
      label = "关闭面板 (ESC)";
      width = 20;
      fixed_width = true;
      is_cancel = true;
      is_default = true;
    }
  }
}
