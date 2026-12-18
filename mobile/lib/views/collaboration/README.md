# 移动端协作模块｜开发边界

`CollaborationShell` 是协作模块的唯一入口。集成负责人维护底栏接入、公共标题、顶部 TabBar、页签顺序和选中状态。页签 ID 使用枚举 `todo`、`tasks`、`meetings`，默认打开 `todo`；切换和布局由外壳管理，不以展示文案作为 ID。

| 提案 | 页签 | 独立开发入口 |
| --- | --- | --- |
| 4.4 | 待办 | `todo/todo_view.dart` · `CollaborationTodoView` |
| 4.1 | 任务 | `tasks/tasks_view.dart` · `CollaborationTasksView` |
| 4.3 | 会议 | `meetings/meetings_view.dart` · `CollaborationMeetingsView` |

各子模块可在独立分支替换自己的占位内容，保留入口类和无参构造；ViewModel、仓储等按项目 MVVM 目录分层。子页负责自身滚动、页面状态和详情跳转，不另建公共 TabBar 或加入底栏。按需要独立挂载入口写 Widget 测试。新增页签、公共样式、跨页跳转等共享改动，先和集成负责人约定，再单独提交。

所有已登录角色均可打开这三个占位页；这不代表对真实任务或会议数据有访问权。业务开发时要单独落实服务端权限与数据范围。既有动态数据看板仍只显示给管理员/教师，不在此模块创建任务或会议统计。

在 `mobile/` 下执行 `flutter run --dart-define=USE_MOCK=true` 可离线预览。登录后点击底栏「协作」，验证默认待办和三页切换；占位页不请求协作接口、不写入演示数据。
