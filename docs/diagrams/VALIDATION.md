# DailyGram 架构图验证记录

## 当前结果

```text
validation: passed
visual_review: partial (dark passed; light screenshot blocked by local browser sandbox)
correction_rounds: 2
```

## 确定性验证

- JSON schema：通过；
- 单一 SVG：通过；
- 有限坐标：通过；
- 正交箭头：通过；
- 标签与路由间距：通过；
- 关系交叉：通过；
- 关系走廊：通过；
- 容器边界：通过；
- 路由节奏：通过；
- 图例间距：通过；
- Showcase composition：`0 errors / 0 warnings`。

交付收据：

```text
sha256: 15e4b6c8a220600931c42a6e2420484de22790fd3d10bff0d8283ed63656ac79
bytes: 615523
```

## 视觉检查

已使用本机 Chrome 无头模式渲染 1600×1000 深色主题截图并检查：

- 中文标题、节点和卡片文案没有裁切；
- 主路径保持从左到右；
- Android 小组件到 SQLite 的路径垂直且没有歧义；
- Flutter 边界与设备私有存储边界可区分；
- 三张说明卡和底部工具栏没有遮挡。

浅色主题自动截图因本地浏览器调试连接被沙箱拒绝，未声称通过。HTML 本身仍保留
`archify` 的浅色主题变量和切换控件；可在普通浏览器中手动切换复核。

## 修复历史

先前的失败来自 `android_widget → sqlite` 两个节点中心相差 10px：

1. 显式折线因 10px 内部线段低于 Showcase 的 16px 下限而失败；
2. 将 SQLite 水平移动 10px，使两个节点中心对齐；
3. 重新执行 `validate` 与 `deliver` 后全部通过。
