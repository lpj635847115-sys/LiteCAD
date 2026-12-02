// ============================================================================
// LiteCAD - 轻量化 CAD 效率插件工具箱
// 文件: ui/litecad.dcl
// 说明: 可视化总控面板对话框定义（输入命令 LC 打开，点击按钮即刻启动功能）
// ============================================================================

litecad_main_dialog : dialog {
  label = "LiteCAD 轻量化效率工具箱 v1.0 (输入 LC 随时呼出)";
  spacer_1;

  : row {
    // 左侧功能区：图层急救 + 算量表格 + 图框目录
    : column {
      : boxed_column {
        label = "一、图层控制与图纸急救";
        : button { key = "cmd_LCZ";     label = "[LCZ]     一键 Z 轴归零 (拍平图纸)"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCPURGE"; label = "[LCPURGE] 图纸深度瘦身 (清卡顿垃圾)"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCLOFF";  label = "[LCLOFF]  点选对象极速关层";         width = 34; fixed_width = true; }
        : button { key = "cmd_LCLISO";  label = "[LCLISO]  框选对象图层隔离";         width = 34; fixed_width = true; }
        : button { key = "cmd_LCLON";   label = "[LCLON]   一键全开并解冻图层";       width = 34; fixed_width = true; }
        : button { key = "cmd_LCLMRG";  label = "[LCLMRG]  点选源层归并至目标层";     width = 34; fixed_width = true; }
      }

      : boxed_column {
        label = "三、工程算量与 Excel 互通";
        : button { key = "cmd_LCSTAT";  label = "[LCSTAT]  框选综合算量汇总 (表/CSV)"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCT2CSV"; label = "[LCT2CSV] CAD 假表格智能转 Excel";    width = 34; fixed_width = true; }
        : button { key = "cmd_LCCRD";   label = "[LCCRD]   拐点坐标批量提取与展号";    width = 34; fixed_width = true; }
      }

      : boxed_column {
        label = "五、图框排序与图纸目录";
        : button { key = "cmd_LCCAT";       label = "[LCCAT]       多图框生成《图纸目录》"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCBATCHATTR"; label = "[LCBATCHATTR] 多图框属性批量修改";     width = 34; fixed_width = true; }
      }
    }

    // 右侧功能区：文字编号 + 绘图标注 + 快捷帮助
    : column {
      : boxed_column {
        label = "二、文字排版与智能编号";
        : button { key = "cmd_LCNUM";   label = "[LCNUM]   智能递增编号刷 (替换/新建)"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCSUM";   label = "[LCSUM]   框选数字文字一键求和统计";   width = 34; fixed_width = true; }
        : button { key = "cmd_LCCALC";  label = "[LCCALC]  数字/标高批量加减乘除";      width = 34; fixed_width = true; }
        : button { key = "cmd_LCALIGN"; label = "[LCALIGN] 独立文字对齐与竖向等距";     width = 34; fixed_width = true; }
        : button { key = "cmd_LCAFFIX"; label = "[LCAFFIX] 文字批量添加前后缀";         width = 34; fixed_width = true; }
      }

      : boxed_column {
        label = "四、快速绘图与标注增强";
        : button { key = "cmd_LCAREA";     label = "[LCAREA]     闭合区域标面积与周长";   width = 34; fixed_width = true; }
        : button { key = "cmd_LCCEN";      label = "[LCCEN]      圆/矩形自动加十字中心线"; width = 34; fixed_width = true; }
        : button { key = "cmd_LCDIMALIGN"; label = "[LCDIMALIGN] 尺寸标注一键拉齐";       width = 34; fixed_width = true; }
        : button { key = "cmd_LCBOX";      label = "[LCBOX]      生成最小外包络矩形框";   width = 34; fixed_width = true; }
      }

      : boxed_column {
        label = "使用说明";
        : text { label = "1. 点击任意功能按钮即可进入交互提示；"; }
        : text { label = "2. 熟悉后可直接在命令行输入方括号命令；"; }
        : text { label = "3. 所有操作均支持 Ctrl+Z 一步完整撤销。"; }
        : button { key = "cmd_LCHELP"; label = "[LCHELP] 在命令行打印完整速查表"; width = 34; fixed_width = true; }
      }
    }
  }

  spacer_1;
  : row {
    alignment = centered;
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
