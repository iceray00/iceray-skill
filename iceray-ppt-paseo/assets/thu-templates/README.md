# 内置清华标准 PPT 模板（按需使用，默认不强套）

> **调用原则**：
> - **默认不使用**：用户没有提模板、也没提要清华风格时，绝不默认套用本目录模板（也不加清华 Logo），由 AI 按主题自由选择干净好看的底子（纯白底、偏淡黄暖米纸底等）。
> - **当用户明确说“使用清华模板”且未另给模板文件时**：直接使用本目录内置模板，无需再去网上搜或手搓校徽。
> - **当用户另行指定了其他清华模板或其他模板文件时**：以用户指定的文件为准。

## 内置文件（16:9，13.33" × 7.50"）

| 文件名 | 风格特点 | 推荐用途 |
|---|---|---|
| `v3顶边白底16-9.pptx` | **默认首选**：顶部紫线/顶边装饰 + 纯净大白底 | 绝大多数答辩、课程 Pre、学术汇报 |
| `v3留边白底16-9.pptx` | 四周留边装饰 + 纯净白底 | 正式答辩、偏典雅学术风 |
| `v2扁平16-9.pptx` | 轻量扁平简约风（体积仅 ~238KB） | 极简扁平风格汇报 |

## `python-pptx` 复用要点

三个模板的版式索引一致：
- `slide_layouts[0]`：标题幻灯片（封面）
- `slide_layouts[3]`：节标题（章节过渡页）
- `slide_layouts[6]`：**仅标题**（最推荐用于代码化自由排版，保留母版顶边/页脚，无多余占位框）
- `slide_layouts[7]`：**空白**（保留母版背景，完全自由排版）

模板自带 8~9 页示例页，脚本加载后先清空示例页再添加正式页面：

```python
from pptx import Presentation

prs = Presentation("v3顶边白底16-9.pptx")
for sld_id in list(prs.slides._sldIdLst):
    rId = sld_id.rId
    prs.part.drop_rel(rId)
    prs.slides._sldIdLst.remove(sld_id)
```

## 来源与许可

来自开源项目 [atomiechen/THU-PPT-Theme](https://github.com/atomiechen/THU-PPT-Theme)（© 2020 Atomie CHEN），遵循 **CC BY-NC-SA 4.0** 许可协议。
