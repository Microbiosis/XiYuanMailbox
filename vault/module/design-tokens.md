# design-tokens

> 最后核对：2026-12-12（依据：`flutter/lib/tokens/design_tokens.dart`、`flutter/lib/app.dart`）

> Flutter 三层令牌架构 (AppColors → SemanticTokens → ComponentTokens)

## 文件

`flutter/lib/tokens/design_tokens.dart`

## 三层架构

```
AppColors (原始)  →  SemanticTokens (语义)  →  ComponentTokens (组件)
主色板 hex         按用途命名, light/dark      组件专用, 引用语义令牌
```

## Layer 1: AppColors (原始令牌)

品牌主色板层。

| 令牌             | 值       | 说明        |
| -------------- | ------- | --------- |
| primary        | #66327C | 深紫 (品牌主色) |
| primaryLight   | #77428D | 紫罗兰       |
| primaryLighter | #8F77B5 | 浅紫        |
| secondary      | #983680 | 辅色        |
| tertiary       | #CC5595 | 洋红 (强调色)  |
| surface        | #F3EFF5 | 浅紫灰       |
| error          | #DC2626 | 错误红       |
| success        | #4DB6AC | 成功绿       |
| warning        | #F59E0B | 警告黄       |
| darkSurface    | #1A1A2E | 深色背景      |

另有灰阶（gray50…gray900）、容器色（primaryBg / surfaceContainer / secondaryContainer / tertiaryContainer）与深色变体（darkSurfaceElevated / darkError）令牌，均为 `static const Color`。

## Layer 2: SemanticTokens (语义令牌)

按用途命名: surface / text / border / action / status / interactive。

| 分类 | 令牌 | 说明 |
|------|------|------|
| Surface | surfaceDefault, surfaceElevated, surfaceDim, surfaceContainer | 表面色 |
| Text | textPrimary, textSecondary, textDisabled, textOnPrimary | 文字色 |
| Border | borderDefault, borderFocus, borderError | 边框色 |
| Action | actionPrimary, actionHover, actionPressed, actionDisabledBg, actionDisabledFg | 操作色 |
| Status | statusSuccess, statusWarning, statusError + statusSuccessBg, statusWarningBg, statusErrorBg | 状态色 |
| Interactive | interactiveHover, interactivePressed | 交互反馈色 |

`SemanticTokens.of(Brightness)` → light / dark 双实例（`static const light` / `static const dark`）。

状态背景色与交互反馈色在语义层内直接写了 hex 字面量（如 `statusSuccessBg: Color(0xFFE8F5F4)`、`interactiveHover: Color(0x1466327C)`），并非全部引用 AppColors。

## Layer 3: ComponentTokens (组件令牌)

组件专用，引用语义令牌。覆盖: Button (Primary/Outline/Text/Icon/FAB), Input, Card, Chip, Dialog, Tab, AppBar, NavigationBar, Scaffold, Divider, Loading, SnackBar。

`ComponentTokens.of(Brightness)` → light / dark 双实例（`static final light` / `static final dark`）。

## 辅助令牌

| 类 | 令牌 |
|----|------|
| AppSpacing | xxs(4), xs(8), sm(12), md(16), lg(24), xl(32), xxl(48) |
| AppRadius | sm(4), md(6), lg(8), xl(12), xxl(16) |
| AppText | xs(12), sm(14), base(16), lg(18), xl(20), xxl(24), xxxl(30) |

## 关联

- [[app]] — XiYuanApp._buildTheme() 使用三层令牌
- [docs/COMPONENT_SPECS.md](../../docs/COMPONENT_SPECS.md) — 组件规格文档
