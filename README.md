# dragz-plugin-member

dragz 会员中心插件（`member`，版本 0.1.0）。

- 插件 ID：`member`
- 名称：会员中心
- 说明：C 端会员：平台会员、租户会员、等级、积分 / 成长值流水与第三方身份
- 依赖：`system`
- 管理端页面：`/member/list`、`/member/level`、`/member/accounts`

## 目录

```
manifest.json               插件元数据
backend/                    后端插件源码（plugin.go / handlers.go / service.go / repo.go / mobile.go / migrations）
frontend/pages/member/      管理端页面（扁平单文件页面 + 测试）
frontend/locales/           中英文文案片段（pages.member_list / member_level / member_account）
frontend/page-map.json      管理端路由映射
```

## 安装

在 dragz 宿主的 `backend/` 目录执行：

```bash
go run ./cmd/assemble-plugin -repo dragzer/dragz-plugin-member
```

然后按宿主流程重新编译后端、重启服务，并在「平台 → 插件管理」中启用 `member`。
页面复用宿主管理端共享模块（如 `@/api/member`、`@/components/*`），这些模块属于 dragz 管理端核心。

## 许可证

MIT，见 [LICENSE](LICENSE)。
