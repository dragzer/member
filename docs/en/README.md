# dragzer/member

**English** | [中文](../zh/README.md)

dragz membership center plugin (`member`, version 0.1.0).

- Plugin ID: `member`
- Name: Membership Center
- Description: End-user membership: platform-wide accounts, tenant memberships, levels, points / growth-value ledgers, and third-party identities
- Depends on: `system` (built into the host engine)
- Host repository: [dragzer/system](https://github.com/dragzer/system)

## Preview

| Member List | Member Levels |
| --- | --- |
| ![Member List](../../images/en/01-member-list.png) | ![Member Levels](../../images/en/02-member-level.png) |

| Tenant Identities |
| --- |
| ![Tenant Identities](../../images/en/03-member-accounts.png) |

## Layout

```
manifest.json               plugin metadata
server/                    backend plugin sources and migrations (incl. Go tests)
admin/pages/             admin pages (incl. frontend tests)
admin/locales/           zh/en locale fragments
admin/page-map.json      admin route mapping
docs/                       bilingual docs under docs/zh/ and docs/en/
images/en/ images/cn/       zh/en documentation screenshots (admin shots flat, same convention as system)
deploy/                     standalone run/deploy scripts
.github/workflows/ci.yml    plugin CI (calls dragzer/build's plugin-ci.yml)
```

## Install into the host

Use the `dzb` CLI from `dragzer/build` to assemble into a host staging workspace:

```bash
dzb validate -dir . -system /path/to/system
dzb assemble -workspace /tmp/staging -system /path/to/system -dir . -force
# Then build /tmp/staging/server, restart the services, and enable
# "Platform Admin → Plugin Management → member → Enable"
```

## Standalone run

`build/deploy/dev-cli/plugin-run.sh` reuses the sibling `dragzer/system` and `dragzer/build` checkouts, builds a staging workspace with `dzb assemble`, and starts the full local stack:

```bash
bash ../build/deploy/dev-cli/plugin-run.sh member
```

See [docs/README.md](../zh/docs/README.md) and [deploy/README.md](../zh/deploy/README.md) (Chinese; English translations to follow).

## License

MIT, see [LICENSE](../../LICENSE).
