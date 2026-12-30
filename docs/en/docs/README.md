# Membership center plugin docs

**English** | [中文](../../zh/docs/README.md)

The membership center is dragz's end-user membership plugin (`member`): platform-wide member accounts plus tenant-scoped memberships, level tiers, points / growth-value ledgers, and integration with mall orders through the event bus.

- Plugin ID: `member`
- Version: `0.1.0`
- Engine compatibility: `>=1.0.0 <2.0.0`
- Depends on: `system`
- Host repository: <https://github.com/dragzer/system>

## 1. Installation

```bash
# From the plugin repo root: validate and assemble into a host staging workspace
dzb validate -dir . -system /path/to/system
dzb assemble -workspace /tmp/staging -system /path/to/system -dir . -force
cd /tmp/staging/server && go build ./...
```

After rebuilding and restarting `admin-api` / `jobs-runner`, log in as the platform super admin:

1. Open **Platform Admin → Plugin Management** (`/platform/plugins`);
2. Find `member` and click Enable (the first enable runs plugin migrations and syncs menus/permissions);
3. Refresh the page for menus and pages to take effect.

## 2. Enable and disable

- Once disabled, plugin routes return 404 uniformly, menus are hidden, and data is retained;
- Uninstall behavior is declared by the plugin `Meta` (`DropTables` / `NoUninstall`).

## 3. Standalone run and deployment

The plugin is compiled into the host binary, so "running the plugin alone" means the minimal stack of host + this plugin:

```bash
bash ../build/deploy/dev-cli/plugin-run.sh member
```

The script reuses the sibling `../system` and `../build` checkouts, builds `dzb` when needed, assembles a staging workspace, and then calls `deploy/scripts/deploy.sh` in the build repo to start postgres / redis / admin-api / jobs-runner / admin-web. See [deploy/README.md](../../zh/deploy/README.md) for parameters (Chinese; English translation to follow).

## 4. Development and CI

- Backend tests: after assembling into staging, run `go test ./plugins/member/...` in its `server/`;
- Frontend tests: run `pnpm exec vitest run src/pages/member` in staging's `admin/`;
- CI (`.github/workflows/ci.yml`): calls `dragzer/build`'s `.github/workflows/plugin-ci.yml` (pinned tag) to run `validate`, zero-diff `sqlc generate`, assembly, `go build` / `go vet` / `go test -race`, import boundary checks, frontend typecheck and plugin tests, and `build/deploy/dev-cli/*.sh` syntax checks.

## 5. Feature reference

Full features, APIs, and configuration are described in [feature.md](../../zh/docs/feature.md) (Chinese; English translation to follow).
