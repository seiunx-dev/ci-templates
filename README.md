# ci-templates

Team-Haruki / MejiroRina / seiunx-dev 共用的 GitHub Actions 模板：14 个可复用工作流（`on: workflow_call`）加 7 个 composite action。各仓库只保留很薄的调用文件（`ci.yml`、`release.yml`，文档站是 `docs.yml`），构建逻辑都在这里维护，改一处，所有仓库一起生效。

Shared reusable GitHub Actions workflows. Call them with `uses: seiunx-dev/ci-templates/.github/workflows/<name>.yml@v1`.

> 本仓库必须保持 **public**：别的 owner 名下的仓库（包括私有仓库）只能调用 public 仓库里的可复用工作流和 action。public 仓库不需要另外设置 "Access"，任何仓库都能调用。

## 目录

| 路径 | 作用 |
|---|---|
| `.github/workflows/rust-ci.yml` | fmt、clippy `-D warnings`、test（可切到 cargo-llvm-cov 出覆盖率）、可选 MSRV / Postgres / Redis / 容器 / apt；`lint: false` 只跑测试（给其他 OS 的额外调用） |
| `.github/workflows/go-ci.yml` | gofmt、vet、staticcheck（带 `(compile)` 防护）、`go mod tidy -diff`、`test -race`（可同时出覆盖率并设阈值）、可选 bun 前端 |
| `.github/workflows/python-uv-ci.yml` | ruff check / format、`uv sync --locked`、测试（可做 Python 版本矩阵）、可选 `uv build` |
| `.github/workflows/node-ci.yml` | bun / npm / pnpm：lint、typecheck、test、build，外加带浏览器缓存的 Playwright e2e |
| `.github/workflows/sonar.yml` | 只做扫描：下载 `coverage-*` 构件后扫描，按下载到的文件自动传 `-Dsonar.*.reportPaths`；忽略 `.github/workflows/**` 里的 githubactions:S7637（`@v1` 引用），并和仓库已有的 multicriteria 合并；拿不到 `SONAR_TOKEN`（Dependabot、fork PR）时直接跳过，不报红；`cache: true` 时缓存 scanner 和 JRE / 插件 |
| `.github/workflows/docker.yml` | buildx 构建并推送到 GHCR。PR 只构建不推送；main 推 `:sha-<完整 sha>`、`:sha-<7 位>`，`:main` 默认一起推，设 `defer-moving-tags: true` 时留给 `docker-retag.yml` 在 "CI OK" 之后再移；tag 可以把 main 构建的镜像直接重打 tag（promote），不重建 |
| `.github/workflows/docker-retag.yml` | 把 `:main` 等移动 tag 指向已推送的 digest（`imagetools create`，不重建）；放在 `ci-ok` 之后，带新旧 commit 顺序保护 |
| `.github/workflows/release-gate.yml` | 发布的第一步：检查 tag 与 manifest 中的版本一致，并等待被打 tag 的 commit 上 "CI OK" 变绿 |
| `.github/workflows/rust-release.yml` | 按 target 矩阵构建（cargo / zigbuild / cross / ndk），打包成 tar.gz 或 zip 构件（保留 1 天） |
| `.github/workflows/go-release.yml` | 在单个 job 里交叉编译多平台并打包 |
| `.github/workflows/maturin-wheels.yml` | PyO3 wheel 和 sdist，附导入冒烟测试 |
| `.github/workflows/gh-release.yml` | 创建 GitHub Release：附加构件、生成 SHA256SUMS、处理 prerelease 和 latest |
| `.github/workflows/pages.yml` | 静态站：PR 只构建，push 到默认分支时部署到 Pages |
| `.github/workflows/actionlint.yml` | actionlint + shellcheck 检查工作流 |
| `.github/workflows/self-test.yml` | 本仓库自己的 CI（见“自测”） |
| `actions/setup-rust` | 装工具链（优先级：input > rust-toolchain.toml > stable）并配置 rust-cache（只在默认分支保存缓存） |
| `actions/apt-install` | apt 安装，带重试和联网阶段超时（镜像卡住时杀掉重试）；在 runner 上用 sudo，在容器里不用 |
| `actions/verify-version` | 从 tag 或 manifest 解析版本并校验两者一致 |
| `actions/wait-for-checks` | 等待某个 commit 上的指定 check 完成并确认成功 |
| `actions/ci-ok` | 调用方 `CI OK` 聚合 job 的检查：needs 里有 failure / cancelled，或本次 run 里已结束的 job 有 failure / cancelled / timed out 时失败 |
| `actions/package-archive` | 跨平台打包（Linux / macOS / Windows） |
| `actions/cargo-publish` | 按顺序发布 crate，已发布的跳过，并等 index 可见后再发下一个 |
| `tools/check_callers.py` | 静态检查：YAML 语法、调用方传的 inputs/secrets 与模板声明是否对得上、每个 job 是否有 timeout、第三方 action 是否 pin 到 SHA |
| `tests/fixtures/` | 自测用的最小 Rust / Python / Go / npm / bun / Docker 项目 |
| `tests/sonar_args_test.py` | `sonar.yml` 参数构建步骤的单元测试（直接取工作流里的脚本运行） |
| `tests/docker_retag_test.sh` | `docker-retag.yml` 顺序保护的测试（取工作流里的脚本，桩掉 docker / gh） |
| `tests/apt_install_test.sh` | `actions/apt-install` 重试和超时的测试（取 action 里的脚本，桩掉 apt-get；需要 GNU `timeout`） |
| `tests/verify_version_test.sh` | `actions/verify-version` 的事件 / ref 组合测试（只有 tag push 时 `is-tag=true`），`go` / `none` 版本来源，以及 `commit-suffix` |
| `tests/wait_for_checks_test.sh` | `actions/wait-for-checks` 的测试（取 action 里的脚本，桩掉 gh / sleep）：只有 `completed success` 放行；`timeout-minutes: 0` 只查一次 |
| `tests/ci_ok_test.sh` | `actions/ci-ok` 的测试（取 action 里的脚本，桩掉 gh / sleep）：needs 看起来全绿、但 run 里有 cancelled / timed out / failure 的 job 时也失败 |

## 怎么调用

```yaml
# .github/workflows/ci.yml
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.event_name == 'pull_request' && format('pr-{0}', github.event.pull_request.number) || format('{0}-{1}', github.event_name, github.sha) }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

jobs:
  rust:
    name: Rust
    uses: seiunx-dev/ci-templates/.github/workflows/rust-ci.yml@v1
    with:
      coverage: true
      postgres-image: postgres:17-alpine
      env: |
        MY_TEST_DSN=${CI_POSTGRES_URL}

  sonar:
    name: Sonar
    needs: [rust]
    uses: seiunx-dev/ci-templates/.github/workflows/sonar.yml@v1
    secrets:
      SONAR_TOKEN: ${{ secrets.SONAR_TOKEN }}   # 跨 owner 调用时 secrets: inherit 无效，必须显式传入

  docker:
    name: Docker           # 不 needs 测试：和测试并行，main 上只推 :sha-*
    permissions:
      contents: read
      packages: write
      pull-requests: read
    uses: seiunx-dev/ci-templates/.github/workflows/docker.yml@v1
    with:
      defer-moving-tags: true

  ci-ok:
    name: CI OK            # 分支保护里唯一的 required check
    if: always()
    needs: [rust, sonar, docker]
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      actions: read        # actions/ci-ok 读本次 run 的 job 列表（私有仓库必需）
    steps:
      # 不只看 needs.*.result：可复用工作流里因为没有 runner 被取消的 leg，needs 可能仍是 success
      - uses: seiunx-dev/ci-templates/actions/ci-ok@v1
        with:
          needs: ${{ toJSON(needs) }}

  docker-tags:
    name: Docker tags      # CI OK 通过后才把 :main 移到这次的镜像，不重建
    needs: [docker, ci-ok]
    # 显式判断 ci-ok：不写状态函数时隐含 success()，ci-ok 上游有任何 job 被 skip（比如只在 PR 跑的
    # job）也会让它被跳过，main 上 :main 就不再移动。
    if: ${{ !cancelled() && needs.ci-ok.result == 'success' && needs.docker.outputs.deferred-tags != '' }}
    permissions:
      contents: read
      packages: write
    uses: seiunx-dev/ci-templates/.github/workflows/docker-retag.yml@v1
    with:
      image: ${{ needs.docker.outputs.image }}
      digest: ${{ needs.docker.outputs.digest }}
      tags: ${{ needs.docker.outputs.deferred-tags }}
```

```yaml
# .github/workflows/release.yml
name: Release

on:
  push:
    tags: ['v*']
  workflow_dispatch: # dry run: builds everything, publishes nothing

permissions:
  contents: read

concurrency:
  group: release-${{ github.ref }}
  cancel-in-progress: false

jobs:
  gate:
    name: Gate
    permissions:
      contents: read
      checks: read        # 被调用方要 checks: read，调用方 job 必须先给
    uses: seiunx-dev/ci-templates/.github/workflows/release-gate.yml@v1

  binaries:
    name: Binaries
    needs: gate
    uses: seiunx-dev/ci-templates/.github/workflows/rust-release.yml@v1
    with:
      version: ${{ needs.gate.outputs.version }}
      tag: ${{ needs.gate.outputs.tag }}

  github-release:
    name: GitHub Release
    needs: [gate, binaries]
    if: needs.gate.outputs.is-tag == 'true'
    permissions:
      contents: write
    uses: seiunx-dev/ci-templates/.github/workflows/gh-release.yml@v1
    with:
      tag: ${{ needs.gate.outputs.tag }}
      prerelease: ${{ needs.gate.outputs.prerelease }}
```

要点：

- **权限**：可复用工作流里 job 声明的权限不能超过调用方 job 给的权限。调用 `release-gate`（`checks: read`）、`docker`（`packages: write`）、`gh-release`（`contents: write`）、`pages`（`pages: write` + `id-token: write`）的 job 必须自己写 `permissions:`，否则运行时报 “nested job is requesting … but is only allowed …”。
- **secrets**：调用方与本仓库不在同一 owner 下，`secrets: inherit` 不会传任何东西，要逐个写。
- **PyPI / npm 发布** 不能在可复用工作流内部完成（trusted publishing 绑定的是调用方 workflow 文件），发布 job 写在调用方，用 `maturin-wheels` / `python-uv-ci` 上传的构件。
- **job 名**：调用方 job 的 `name` 会成为 check 名前缀（`Rust / Lint`、`Rust / Test`）。分支保护只要求 `CI OK`。

## 约定（已写进模板）

- **两个工作流**：`CI`（push main、pull_request main、workflow_dispatch）和 `Release`（push tags `v*`；workflow_dispatch 用作 dry run，构建全部产物但不发布任何东西，在 tag 上手动触发也一样：只有 tag 的 push 事件会发布）。
- **Docker 不等测试**（v1.1.0 起）：CI 里的 docker job 不 `needs` 测试，和测试并行，`defer-moving-tags: true`。main 上构建完立刻推不可变的 `:sha-<完整 sha>`、`:sha-<7 位>`（和 `:buildcache`）；`:main` 这类移动 tag 由 `ci-ok` 之后的 `docker-retag.yml` job 移过去（重打 tag，不重建），所以 `:main` 只会指向 "CI OK" 通过的 commit，但会比 `:sha-*` 晚到（晚多少取决于测试和 Sonar 比镜像构建慢多少）。部署要尽早拿到镜像就 pin `:sha-<7 位>`。测试失败的 commit 也会留下 `:sha-*` 镜像，但它没有 "CI OK"，release-gate 不会放行它的 tag。只有 docker 构建要用测试 job 产出的构件（`artifact-name`）时才保留 `needs`。
- **Release 不变**：release-gate 等被打 tag 的 commit 上 "CI OK" 变绿（docker 在 `ci-ok` 的 needs 里，所以 `:sha-<sha>` 一定已经在），`promote-on-tag` 再把它重打成 `:X.Y.Z` / `:X.Y` / `:latest`。
- **Release 不等 CI**（可选，私有仓库省分钟数）：release-gate 默认在 Gate job 里每 30 秒查一次、最多等 `wait-minutes`（30）分钟，等待期间 runner 一直在计费（SekaiColo 每次约 10 分钟）。设 `wait-minutes: 0` 后 Gate 只查一次：被打 tag 的 commit 上 "CI OK" 已经是 `success` 才放行，还在跑、还没出现、失败或取消都立刻失败，后面的构建 / 发布 job 全部不跑。保证不变：只有 "CI OK" 绿了的 commit 能发布，`:sha-<sha>` 镜像也一定已经推了。代价是打 tag 的顺序：先等 main 上这个 commit 的 "CI OK" 变绿，再推 tag；tag 推早了，Release run 会红，等 "CI OK" 绿了以后 `gh run rerun <run-id>` 重跑即可（不用删 tag）。在本地等 CI 不花 Actions 分钟数，例如在发版脚本里：

  ```sh
  sha=$(git rev-parse origin/main)   # 要打 tag 的 commit
  while :; do
    s=$(gh api "repos/{owner}/{repo}/commits/$sha/check-runs" -f check_name='CI OK' -f filter=latest -X GET \
          --jq '.check_runs | sort_by(.started_at) | last | "\(.status) \(.conclusion)"')
    case "$s" in "completed success") break ;; completed*) echo "CI OK: $s"; exit 1 ;; esac
    sleep 30
  done
  git tag -a v1.2.3 "$sha" -m v1.2.3 && git push origin v1.2.3
  ```
- **唯一的 required check 是 `CI OK`**：它是 `ci-ok` 聚合 job，`needs` 其余所有 job；有 job failure 或 cancelled 就失败，skipped 视为通过。用 `actions/ci-ok`（v1.1.13 起）而不是只写 `contains(needs.*.result, ...)`：可复用工作流里的 job 因为没有 runner 接（"The job was not acquired by Runner"）被取消时，调用方 job 的 `needs.<id>.result` 可能仍是 `success`，只判断 needs 的 `CI OK` 会在这个 leg 根本没跑的情况下变绿（本仓库自测的 macOS leg 出现过）。`actions/ci-ok` 另外从 jobs API 读本次 run 每个已结束 job 的结论，需要 `CI OK` job 有 `actions: read`。
- **concurrency**：PR 用 `${workflow}-pr-<PR号>` 并 cancel-in-progress；其他事件用 `${workflow}-<事件>-<sha>`，每个 commit 一组。不能用 `ref` 分组：同组里排队中的 run 会被更新的 run 顶掉（即使 cancel-in-progress 是 false），连续 push 三次时中间那个 commit 就没有 "CI OK" 和 `:sha-<sha>` 镜像，给它打 tag 会让 gate 失败。Release 用 `release-${ref}`，从不取消。可复用工作流内部不定义 concurrency：被调用的工作流里 `github.workflow` 取到的是调用方的名字，自己再定义会和调用方的 group 撞上导致死锁。
- **权限**：顶层 `contents: read`。只有需要写权限的 job 才提权：Docker job 给 `packages: write`（PR 上不推送；`cache-backend: registry` 时 PR 只登录读取 `:buildcache`），发布 job 给 `contents: write`，PyPI/npm 发布 job 给 `id-token: write`，gate job 给 `checks: read`。
- **每个 job 都有 timeout-minutes**：检查类 15–20 分钟，覆盖率 30，Docker 45，Release 构建 45–60，发布 10。
- **缓存只从默认分支写**：rust-cache 用 `save-if`；Go 用 restore/save 两段式（模块缓存按 go.sum 共用，构建缓存保存前裁剪，见 go-ci）；docker 的 `cache-to` 只在默认分支上设置，gha 缓存按镜像名分 scope，重型 Rust 镜像用 registry `:buildcache`。PR 和 tag 只读缓存。rust-release 默认 `cache: false`：tag 上写不了缓存；需要热缓存时设 `cache: true`，并在 main 上手动跑一次 Release（dry run）预热。
- **构件保留期很短**：覆盖率 3 天，release 中间产物 1 天，docker build record 3 天。私有仓库的构件占账号的存储配额（配额满了，账号下所有 upload-artifact 都失败，Release 也发不出去），所以 docker 的 `build-record` 默认只在 public 仓库上传 build record，私有仓库默认不传（显式写 `true` / `false` 时以显式值为准）。
- **版本号只写在 manifest 里**（Cargo.toml / pyproject / package.json），先提 bump PR，合并后再打 tag。gate 会拒绝 tag 与 manifest 不一致的发布。虚拟 workspace（根 Cargo.toml 没有版本）要设 `version-path` 或加 `[workspace.package] version`。
- **测试只跑一遍**：开启 coverage 时，测试本身就在 llvm-cov / `-coverprofile` / coverage.py 下运行，结果上传为 `coverage-<lang>` 构件，由 `sonar.yml` 下载后扫描。`extra-test-command` 跑 `--ignored` 测试时一定带测试名过滤。
- **服务**：`postgres-image` / `redis-image` 为空时服务不启动（GitHub 会跳过 `image: ''` 的服务容器）。测试通过 `CI_POSTGRES_URL` / `CI_REDIS_URL` 拿地址，用 `env:` 输入映射到项目自己的变量名（`MY_DSN=${CI_POSTGRES_URL}`）。容器模式（rust-ci `container:`）下主机名自动换成服务名。
- **Pin 策略**：第三方和官方 action 一律 pin 完整 SHA，并在后面注释 `# vX.Y.Z`，由 Dependabot（github-actions 生态，分组）统一升级。各仓库引用本模板时用 `@v1`。
- **Rust 工具链**：用 `rust-toolchain.toml` 固定版本，并和 Dockerfile 的 `rust:<ver>` 同步升级。

## 版本策略

- `v1.x.y`：**不可变** tag，每次发布打一个，永不移动、永不删除。
- `v1`：**移动的大版本 tag**，始终指向最新的 `v1.x.y`。调用方用 `@v1`，自动拿到修复。
- 兼容的改动（新增 input 且默认值保持原行为、修 bug、升级 pin）→ 发 `v1.x.y` 并移动 `v1`。
- 不兼容的改动（删除或改名 input、改默认行为、改构件名）→ 发 `v2.0.0` 和 `v2`；`v1` 不再前进（只回补安全修复）。
- 模板内部引用 composite action 用的是 `seiunx-dev/ci-templates/actions/<name>@v1`，所以调用方即使 pin 到 `@v1.2.3` 或 commit SHA，composite action 仍然跟随 `v1`。需要完全冻结的仓库只能 fork。
- 每次发布在 `CHANGELOG.md` 记一节，并创建同名 GitHub Release。
- GitHub Release 的说明按 [RELEASE_NOTES.md](RELEASE_NOTES.md) 写；这份规范适用于 seiunx-dev / Team-Haruki / MejiroRina 下所有发布 release 的仓库。

### 发布本仓库

1. PR 合并到 main，等 `CI` 变绿（自测会用本 commit 的工作流文件跑一遍 fixture）。
2. 改 `CHANGELOG.md`，然后：
   ```sh
   git tag -a v1.2.3 -m "v1.2.3"
   git tag -fa v1 -m "v1 -> v1.2.3" v1.2.3^{}
   git push origin v1.2.3
   git push -f origin v1
   gh release create v1.2.3 --title v1.2.3 --notes-file <notes>
   ```
3. 改了 `actions/` 下的 composite action 时：自测里模板引用的 action 是已发布的 `@v1`，看不到本次修改。先把 `v1` 移到新 commit，再在 main 上手动跑一次 `CI`（workflow_dispatch）确认，最后补打 `v1.x.y`。等合并触发的 push run 结束后再手动触发：同一 commit 的两个 run 同时跑时，各自重建并推 `:sha-<sha>`（digest 不同），自测的 docker 检查会失败。同一 commit 再跑一次是允许的：分支 tag 已经指向这个 commit 时 `docker-retag.yml` 不再移动，自测按"已持有"检查。只改 Markdown / LICENSE 的 push（例如第 2 步的 CHANGELOG commit）不触发 `CI`，所以 `v1` 移到这样的 commit 时，这次手动运行是它唯一的一次 CI，不能省。

## 自测

`self-test.yml`（工作流名 `CI`）在 push / PR / workflow_dispatch 时运行（push main 时只改了 `**.md` / `LICENSE` 的 commit 不跑；PR 和 workflow_dispatch 不过滤路径，所以 `CI OK` 在每个 PR 上都会出结果）：

- actionlint + shellcheck 检查所有工作流；`tools/check_callers.py` 解析所有 YAML 并检查本仓库内的调用；
- 以 `./.github/workflows/x.yml` 调用本 commit 的模板，跑 `tests/fixtures/` 下的最小项目：
  - rust-ci：Windows、macOS、Linux + Postgres + coverage + MSRV、带子包的 workspace（主包 0 %，加上子包才过阈值）、Debian 容器 + Redis（服务通过服务名访问）、`combined` + `actionlint` + `debuginfo`（测试检查 lint 已在同一 job 里跑过、debuginfo 变量已导出）；
  - python-uv-ci：3.12/3.13 矩阵 + Redis + `uv build`；`combined` + `actionlint`（lint 只在第一个 leg）；go-ci：Postgres + 覆盖率阈值（构建缓存的裁剪和 `-coverpkg` 覆盖率合并由 `tests/go_cache_test.sh` 用真实 Go 工具链覆盖，自测的 go job 只在 push main 时走保存 / 裁剪路径）；node-ci：npm、bun + 覆盖率、e2e（等 Check 的 `E2E` 和带 `e2e-events` / `e2e-paths` / npm fetch 参数的 `E2E (parallel)`，后者也走 `npm-audit: false` 的 `npm ci`）；
  - 服务测试会真的连一次端口，并断言 `image: ''` 的那个服务没有启动；
  - sonar：不传 token，验证跳过路径是绿的；release-gate：dry run；
  - rust-release：cargo（linux/macOS/Windows）+ zigbuild（glibc 2.17），随后检查产物文件名、tar.gz/zip、dir/flat 布局、额外文件和 glibc 符号版本；
  - docker：PR 上构建 amd64 + arm64（不推送；用 registry 缓存，覆盖只读登录和 pr-paths 过滤）；PR 的 docker job 设 `build-record: false`、push 的 docker job 用默认值（本仓库 public，即上传），随后检查 PR run 没有、push / dispatch run 有 `.dockerbuild` 构件；push main 和 workflow_dispatch 时走 `defer-moving-tags` 推送路径，镜像是一次性的 `ghcr.io/seiunx-dev/ci-templates-selftest`：先检查 `:sha-*` 已推、分支 tag 没动，过一个替身 "CI OK" job，再用 `docker-retag.yml` 移分支 tag，最后检查分支 tag 指向同一个 digest（没有重建）；pages：只构建（`deploy: false`）。
  - sonar：`tests/sonar_args_test.py` 单元测试参数构建（multicriteria 合并、properties 语法、`project-version: auto`、report paths）。
- 不在自测里跑：`gh-release.yml`（会建 release）、`maturin-wheels.yml`（慢，由首个试点仓库覆盖）、`go-release.yml`（需要 go.mod 在仓库根目录）、docker 的 promote 路径。`docker-retag.yml` 的顺序保护（tag 指向更旧 / 更新 / 同一 commit、并发覆盖后重写、关闭检查）由 `tests/docker_retag_test.sh` 用桩掉的 docker / gh 覆盖；`verify-version` 的事件 / ref 组合（只有 tag push 发布）由 `tests/verify_version_test.sh` 覆盖；`wait-for-checks` 的放行条件（只有 `completed success`）和 `timeout-minutes: 0` 只查一次（只重试 API 错误，最多 3 次）由 `tests/wait_for_checks_test.sh` 用桩掉的 gh 覆盖；`actions/ci-ok` 的判定（needs、run 里被取消 / 超时 / 失败的 job、`ignore-jobs`、API 重试）由 `tests/ci_ok_test.sh` 用桩掉的 gh 覆盖，自测自己的 `CI OK` 也用本 commit 的 `./actions/ci-ok`；`actions/apt-install` 的重试、网络阶段超时（卡住的 update / 下载被杀掉重试，解包不受限）由 `tests/apt_install_test.sh` 用桩掉的 apt-get 覆盖。rust-ci 覆盖率报告点名 workspace 的每个成员（以及 `cargo-args` 只选部分包时保持原样）由 `tests/rust_coverage_test.sh` 用桩掉的 cargo 覆盖。node-ci `e2e-paths` 的 diff（PR merge commit、多提交 push、各种照跑的情况）由 `tests/node_e2e_paths_test.sh` 在临时 git 仓库里覆盖，它也检查两个 E2E 变体的步骤相同。`maturin-wheels.yml` 冒烟测试的 `test` 条件由 `maturin-test-guard` job 在 GitHub 上对 `test` 缺省 / false / true 求值，`tests/maturin_test_guard_test.py` 检查两处用的是同一个表达式，并禁止表达式与裸 `true` / `false` 比较（缺省的 key 是 null，null == false）。

## 迁移前检查

```sh
# 检查一个仓库的 .github/workflows/*.yml 调用是否和模板声明对得上
python3 tools/check_callers.py path/to/repo
# 或单个文件
python3 tools/check_callers.py path/to/ci.yml
# 批量：DIR/<owner>__<repo>/*.yml 形式的调用文件集合；--clones 再检查它们引用的脚本 / Dockerfile 在仓库里真实存在
python3 tools/check_callers.py --callers DIR --clones CLONES_DIR
```

调用方仓库自己的 CI 里建议加上 `actionlint.yml`：

```yaml
  lint:
    name: Workflow lint
    uses: seiunx-dev/ci-templates/.github/workflows/actionlint.yml@v1
```

私有仓库已经调用 `rust-ci.yml` 或 `python-uv-ci.yml` 时，改用它们的 `actionlint: true`，省掉这个按整分钟计费的单独 job（记得从 `ci-ok` 的 `needs` 里去掉 `lint`）。

## 已知限制

- PyPI trusted publishing、npm provenance 不能在可复用工作流内部完成，发布 job 留在调用方。trusted publisher 绑定的是 **workflow 文件名**：发布从别的文件挪到 release.yml 的仓库，要在第一次打 tag 之前到 PyPI 为 release.yml（environment `pypi`）新增 trusted publisher。
- `sonar.yml` 用命令行 `-Dsonar.issue.ignore.multicriteria=...` 加 S7637 的忽略，命令行会覆盖 sonar-project.properties 里的同名键，所以模板先读出 properties（或 `-Dproject.settings=` 指定的文件）和 `args` 里已有的 id 再追加 `ciTemplatesPins`。只在 SonarQube Cloud 网页上配置的 multicriteria 读不到，会被这次扫描的参数盖掉；这类规则要写进 sonar-project.properties。
- `docker-retag.yml` 的顺序保护靠镜像的 `org.opencontainers.image.revision` label 和 compare API。两个 main run 几乎同时移同一个 tag 时，旧 commit 的 run 可能在新 run 写入前读到旧值、在它之后写入；所以每次写入后等 `recheck-delay` 秒（默认 10）再检查一次（最多写 3 次，第 3 次写入后不再等），新 run 发现被旧 commit 覆盖会再写回去。这个等待要长于旧 run 从读 tag 到写 tag 的时间（一次 compare API 加一次 `imagetools create`，通常几秒）；main 上很少有两个 run 同时结束的仓库可以调小。没有用 concurrency group：它会取消排队中的 job。镜像没有 revision label、或 compare API 判断不了先后时，只在第一轮移动。
- `docker.yml` 的 `latest: auto` 用 `git ls-remote` 找最高 semver tag；私有仓库匿名 ls-remote 会失败，此时回退为“稳定 tag 一律打 latest”。补打旧版本的 tag 时，私有仓库要显式传 `latest: false`。（自测在 public 仓库里，测不到这条路径。）
- 已在 GitHub 上实测：`image: ''` 的服务容器会被跳过（日志："will not be started because the container definition has an empty image"），`container: ''` 的 job 直接跑在 runner 上。
- 服务容器和 `container:` 只在 Linux runner 上可用。rust-ci 在没有服务和容器时走不带 `services:`/`container:` 的 job 变体，所以同一模板能跑 Windows/macOS；两个变体的步骤通过 YAML anchor 共用。

## Inputs 参考

下面的表由各文件的 `workflow_call` / `action.yml` 声明整理；以文件为准。

### `rust-ci.yml` — Rust CI

Jobs：`Lint`（fmt + 每个 feature set 跑 clippy `-D warnings`；`lint: false` 时不跑）、`Test`（cargo test 或 cargo-llvm-cov，上传 `coverage-<cache-key-prefix>`）、可选 `MSRV`。设了 `postgres-image` / `redis-image` / `container` 时走带 `services:`/`container:` 的变体（仅 Linux）。

私有仓库省分钟（都是 opt-in，默认行为不变）：私有仓库每个 job 按整分钟向上取整计费，10 秒的 job 也算 1 分钟。

- `combined: true`：不单独跑 `Lint`，fmt / clippy / `extra-lint-command` 在 Test job 里、测试之前运行（job 名仍是 `Test`，`Lint` 显示为 skipped）。省一次 checkout、工具链安装、缓存恢复和一个取整分钟，代价是 lint 和测试不再并行（wall time 约多 lint 那段）。超时用 `test-timeout-minutes`；rust-cache key 是 `<cache-key-prefix>-combined-test`（coverage 时 `-combined-coverage`），第一次是冷缓存。`lint: false` 时 `combined` 不起作用。
- `actionlint: true`：在做 lint 的那个 job 里（`Lint`；`combined: true` 或 `lint: false` 时是 Test job）checkout 之后跑 actionlint（版本 `actionlint-version`，与 `actionlint.yml` 同样下载并校验 checksum），替代单独调用 `actionlint.yml`。只支持 Linux / macOS runner；shellcheck 不在 PATH 上时（如 `container` 模式）只给 warning、不检查 `run:` 脚本，要检查就把 `shellcheck` 加进 `apt-packages`。另一个 OS 的 `lint: false` 调用不要再开它，否则会跑两遍。
- `debuginfo: line-tables-only`：Test job 里导出 `CARGO_PROFILE_DEV_DEBUG` / `CARGO_PROFILE_TEST_DEBUG`，测试构建只带行号表（panic / backtrace 仍有文件和行号，丢变量信息），大 crate 的编译和链接更快。只影响 Test job，不影响 Lint、MSRV 和 release 构建；`env` 里同名变量优先。值变了 rust-cache key 也会变，第一次是冷缓存。

调用方 required check 只有 `CI OK` 时，这些选项改掉的 check 名（`Rust / Lint`、`Workflow lint / actionlint`）不影响合并。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | Main Cargo project directory. |
| `extra-directories` | string | `''` | Other standalone Cargo projects (not workspace members) that get fmt/clippy/test too, one per line. |
| `toolchain` | string | `''` | Toolchain override. Empty = rust-toolchain.toml channel, else stable. Prefer committing rust-toolchain.toml. |
| `targets` | string | `''` | Extra rustup targets (comma-separated), e.g. wasm32-unknown-unknown for extra-lint-command. |
| `cargo-args` | string | `--workspace` | Package selection passed to clippy and test (e.g. --workspace, -p foo). |
| `feature-sets` | string | `default` | Feature flag sets to lint, one per line. `default` = no extra flags. e.g. "default\n--no-default-features --features nuverse-auth\n--all-features". |
| `test-feature-sets` | string | `default` | Feature flag sets to test, one per line (same syntax as feature-sets). |
| `test-args` | string | `''` | Extra cargo test arguments before `--` (e.g. --lib --bins). |
| `test-harness-args` | string | `''` | Arguments after `--` for the test harness (e.g. --test-threads=1). |
| `extra-test-command` | string | `''` | Shell run after the main tests with the services up. $CARGO_TEST is `cargo test` or `cargo llvm-cov --no-report` (coverage mode), e.g. `$CARGO_TEST --locked --lib -- --ignored --test-threads=1 db::tests postgres`. Always pass a test-name filter: a bare `--ignored` also runs network, credential and memory-probe tests that are ignored for a reason. |
| `extra-lint-command` | string | `''` | Shell run at the end of the lint job (e.g. a wasm32 check, cargo doc, cargo audit). |
| `fmt` | boolean | `true` | Run cargo fmt --check. |
| `lint` | boolean | `true` | Run the lint job (fmt, clippy, extra-lint-command). false = test job only, for an extra call on another OS whose code is already linted by the main call. |
| `coverage` | boolean | `false` | Run tests under cargo-llvm-cov and upload coverage/lcov-rust.info. With --workspace in cargo-args (the default) the report has every workspace member. |
| `coverage-fail-under-lines` | string | `''` | Minimum line coverage percentage (empty = no gate). |
| `cargo-llvm-cov-version` | string | `0.9.0` | cargo-llvm-cov version installed by taiki-e/install-action. |
| `msrv` | string | `''` | If set (e.g. 1.85), an extra job runs `cargo check --locked` on that toolchain. |
| `postgres-image` | string | `''` | Postgres service image (e.g. postgres:17-alpine). Empty = no service. |
| `redis-image` | string | `''` | Redis service image (e.g. redis:7-alpine). Empty = no service. |
| `container` | string | `''` | Run both jobs in this container image (e.g. debian:trixie-slim for system libs). Empty = on the runner. |
| `apt-packages` | string | `''` | Debian/Ubuntu packages to install first (e.g. "clang pkg-config libavcodec-dev"). |
| `submodules` | string | `false` | actions/checkout submodules (false \| true \| recursive). |
| `setup-command` | string | `''` | Shell hook run after checkout and toolchain setup (e.g. fetch a pinned C++ engine). |
| `env` | string | `''` | KEY=VALUE lines exported to both jobs. ${CI_POSTGRES_URL} and ${CI_REDIS_URL} are substituted with the service URLs. |
| `cache-key-prefix` | string | `rust` | Prefix for rust-cache keys and the coverage artifact name. Change it when one repo calls rust-ci more than once. |
| `runs-on` | string | `ubuntu-latest` | Runner label. |
| `combined` | boolean | `false` | Run fmt, clippy and extra-lint-command in the Test job, before the tests, instead of a separate Lint job (the Test job keeps its name). Saves one job (checkout, toolchain, cache restore and the per-job minute rounding of private repos) at the cost of lint/test parallelism. The job uses test-timeout-minutes and the rust-cache key <cache-key-prefix>-combined-test (or -combined-coverage). |
| `actionlint` | boolean | `false` | Run actionlint (+ shellcheck when it is on PATH) on the repository's workflows as a step of the job that lints: Lint, or the Test job when combined is true or lint is false. Replaces a separate actionlint.yml job. Linux and macOS runners only. |
| `actionlint-version` | string | `1.7.12` | actionlint release used when actionlint is true (same default as actionlint.yml). |
| `debuginfo` | string | `''` | Debuginfo level for test builds, exported as CARGO_PROFILE_DEV_DEBUG and CARGO_PROFILE_TEST_DEBUG in the Test job (e.g. line-tables-only: panics and backtraces keep file:line, compile and link get faster). Empty = the project's profile settings. Variables in `env` override it. |
| `lint-timeout-minutes` | number | `20` | lint / MSRV job 的超时（分钟）。 |
| `test-timeout-minutes` | number | `30` | test job 的超时（分钟）。 |

### `go-ci.yml` — Go CI

Jobs：`Lint`（gofmt、`go mod tidy -diff`、build、vet、staticcheck、可选 govulncheck）、`Test`（`go test -race`，可同时出 `coverage/go.out` 并设阈值，上传 `coverage-go`）、可选 `Frontend`（bun）。Go 版本取自 go.mod：有 `toolchain` 行时用它，否则用 `go` 行；装好后 `GOTOOLCHAIN=local`（不会自动下载别的版本）。

缓存（只在默认分支保存，PR 和 tag 只读；exact hit（重跑）不保存）：

- **模块缓存**（`GOMODCACHE`）：key 只取 go.sum 的 hash（`go-mod-<os>-<hash>`），Lint 和 Test 共用，由 Lint 在 exact key 未命中时保存。默认分支上未命中时不用旧 go.sum 的条目兜底，从空目录开始下载，所以条目里只有当前 go.sum 的模块版本；PR 上仍按前缀回退到最近的条目。
- **构建缓存**（`GOCACHE`，Lint 另含 staticcheck 自己的缓存 `~/.cache/staticcheck`）：按 job、调用方工作流文件和 `working-directory` 分开，每个 commit 一个 key，go.sum 前缀作 restore key。保存前删掉本次没用到的条目：恢复后先把所有条目的 mtime 设为两小时前并打标记（Go 和 staticcheck 只在条目超过一小时没更新时才在使用时刷新 mtime），保存前删除不比标记新的条目，但保留本次保留下来的 action 条目指向的输出。每个条目只是一次构建的工作集，不再随 commit 累积。
- `coverpkg-exclude` 非空（即使用 `-coverpkg`）时，`coverage/go.out` 里同一个块会按被测包的个数重复出现；Test 会把重复的块合成一行（atomic / count 模式下计数相加，set 模式取或），`go tool cover` 读取时本来就这样合并，Sonar 只看行上是否有计数 > 0 的块，所以两边的覆盖率不变，构件只是变小。遇到无法识别的行时保持原文件并给出 warning。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | 项目目录（相对仓库根）。 |
| `go-version-file` | string | `go.mod` | File that pins the Go version (go.mod or .go-version). |
| `build-flags` | string | `-mod=readonly` | Flags for go build/vet/test (e.g. -mod=readonly). |
| `staticcheck` | string | `auto` | auto (go tool staticcheck if go.mod declares it, else go run @staticcheck-version) \| off |
| `staticcheck-version` | string | `2026.2` | `go run honnef.co/go/tools/cmd/staticcheck@<version>` 用的版本（go.mod 未声明 staticcheck tool 时）。 |
| `staticcheck-command` | string | `''` | Full override, e.g. "go run -modfile=.github/tools/go.mod honnef.co/go/tools/cmd/staticcheck". |
| `govulncheck` | boolean | `false` | Run govulncheck (golang.org/x/vuln/cmd/govulncheck@latest). |
| `tidy-check` | boolean | `true` | Fail when go mod tidy would change go.mod/go.sum. |
| `race` | boolean | `true` | go test 加 -race。 |
| `test-packages` | string | `./...` | go test 的包模式。 |
| `test-args` | string | `-count=1` | go test 额外参数。 |
| `coverage` | boolean | `false` | Write coverage/go.out (atomic) from the same race test run and upload coverage-go. |
| `coverpkg-exclude` | string | `''` | Regex of packages to leave out of -coverpkg (e.g. /database/ent). Empty = default coverpkg. |
| `coverage-threshold` | string | `''` | Minimum total statement coverage percent (empty = no gate). |
| `postgres-image` | string | `''` | Postgres 服务镜像（如 postgres:17-alpine），空 = 不启动。测试拿到 CI_POSTGRES_URL。 |
| `redis-image` | string | `''` | Redis 服务镜像（如 redis:7-alpine），空 = 不启动。测试拿到 CI_REDIS_URL。 |
| `env` | string | `''` | KEY=VALUE lines for the test job. ${CI_POSTGRES_URL} / ${CI_REDIS_URL} are substituted. |
| `frontend-directory` | string | `''` | Directory of a bun frontend to check (empty = no frontend job). |
| `bun-version` | string | `''` | Bun version for the frontend (e.g. 1.3.14). Empty = bun-version-file or package.json packageManager. |
| `frontend-commands` | string | `bun run build` | Commands run in the frontend directory after `bun install --frozen-lockfile`, one per line. |
| `runs-on` | string | `ubuntu-latest` | Runner 标签。 |
| `timeout-minutes` | number | `20` | job 超时（分钟）。 |

### `python-uv-ci.yml` — Python CI

Jobs：`Lint`（ruff check/format；项目锁了 ruff 就用项目的，否则 `uvx ruff`；可选额外 lint；可选 `uv build` 上传 `dist`）、`Test <python>`（`uv sync`，跑 `test-command`，可选上传 `coverage-python`）。

私有仓库省分钟（opt-in）：`combined: true` 不单独跑 `Lint`，ruff / `lint-command` 在第一个测试 leg（`python-versions` 的第一项）`uv sync` 之后运行，`build-dist` 在该 leg 的 setup-uv 之后、下载构件 / `uv sync` / 测试之前运行（和 `Lint` job 一样从干净的 checkout 打包）；`lint-command` 因此能看到测试 job 的 `env`、服务和下载的构件。`test-command` 为空时没有测试 job，`Lint` 照常跑。`actionlint: true` 在做 lint 的 job 里跑 actionlint（同 rust-ci，仅 Linux / macOS），替代单独的 `actionlint.yml` job。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | 项目目录（相对仓库根）。 |
| `python-versions` | string | `[""]` | JSON list of Python versions for the test job, e.g. '["3.12"]' or '["3.14t"]'. '[""]' = .python-version / requires-python. |
| `uv-version` | string | `''` | uv version (empty = setup-uv default / required-version in pyproject). |
| `sync-args` | string | `--locked --all-extras --dev` | Arguments for uv sync. |
| `ruff` | boolean | `true` | Run ruff check and ruff format --check (uses the project's ruff if it is a dependency, else uvx ruff). |
| `lint-command` | string | `''` | Extra lint command (e.g. "uv run mypy src"). |
| `test-command` | string | `uv run pytest` | Test command; empty = no test job. e.g. "uv run pytest -n auto". |
| `coverage-path` | string | `''` | Coverage file the test command writes (e.g. coverage/python.xml); uploaded as coverage-python. |
| `download-artifact` | string | `''` | Workflow artifact (same run) downloaded into ./ci-artifacts before sync, e.g. a native wheel. |
| `setup-command` | string | `''` | Shell hook after uv sync (e.g. install a downloaded wheel, repair a native lib). |
| `apt-packages` | string | `''` | 先安装的 apt 包（空格或换行分隔）。 |
| `postgres-image` | string | `''` | Postgres 服务镜像（如 postgres:17-alpine），空 = 不启动。测试拿到 CI_POSTGRES_URL。 |
| `redis-image` | string | `''` | Redis 服务镜像（如 redis:7-alpine），空 = 不启动。测试拿到 CI_REDIS_URL。 |
| `env` | string | `''` | KEY=VALUE lines. ${CI_POSTGRES_URL} / ${CI_REDIS_URL} are substituted. |
| `build-dist` | boolean | `false` | Run `uv build` and upload dist/ as artifact `dist` (retention 3 days). |
| `combined` | boolean | `false` | Run ruff, lint-command and build-dist in the first test leg (the first python-versions entry; build-dist right after setup-uv on the clean checkout, ruff and lint-command after uv sync) instead of a separate Lint job. Saves one job; lint-command then sees the test job's env, services and downloaded artifact. Ignored when test-command is empty (the Lint job runs as usual). |
| `actionlint` | boolean | `false` | Run actionlint (+ shellcheck) on the repository's workflows as a step of the job that lints (Lint, or the first test leg when combined is true) instead of a separate actionlint.yml job. Linux and macOS runners only. |
| `actionlint-version` | string | `1.7.12` | actionlint release used when actionlint is true (same default as actionlint.yml). |
| `runs-on` | string | `ubuntu-latest` | Runner 标签。 |
| `timeout-minutes` | number | `20` | job 超时（分钟）。 |

### `node-ci.yml` — Node CI

Jobs：`Check`（按 lockfile 判断 bun/npm/pnpm，frozen 安装后跑 lint → typecheck → test → build；`auto` = package.json 里有该 script 才跑）、可选 `E2E`（Playwright，浏览器按版本缓存）。覆盖率上传为 `coverage-js`（lcov-js.info）。

E2E 和安装的开关（默认都保持原行为）：

- `e2e-needs-check: false`：E2E 不等 `Check`，和它并行（job 名 `E2E (parallel)`，步骤与 `E2E` 通过 YAML anchor 共用）。wall time 少一个 Check，代价是 Check 失败时 E2E 也照跑；私有仓库的计费分钟数不变。
- `e2e-events`：空格分隔的事件名（如 `pull_request`），其他事件直接跳过 E2E job（0 分钟）。写了逗号 / 换行时 `Check` 报错，免得 E2E 悄悄永远不跑。只在 PR 上跑 E2E 时，main 上的 "CI OK" 不再包含 E2E（合并顺序偏差要靠 PR 上的结果兜住）。
- `e2e-paths`：每行一个 glob（相对仓库根，匹配规则同 `docker.yml` 的 `pr-paths`：bash 模式，`*` 也匹配 `/`）。在 E2E job 里用 git diff 判断，不额外开 job：pull_request 比较 merge commit 和它的第一个父提交（base 分支头），push 比较 `before`..`sha`（包含整次 push 的所有提交，`before` 用 `github.token` 单独 fetch 一次，不写进 `.git/config`）；没有改到匹配的文件时其余步骤全部跳过，job 仍是成功。拿不到比较基准时（新分支、`before` 取不到、其他事件、pull_request_target）一律照跑。重命名两端的路径都算改动。job 本身还是会启动（私有仓库按 1 分钟计费），省的是安装、浏览器和测试的时间。
- `npm-fetch-timeout` / `npm-fetch-retries`：给安装步骤导出 `NPM_CONFIG_FETCH_TIMEOUT` / `NPM_CONFIG_FETCH_RETRIES`（`install-command` 里的命令也生效；空 = 不设置，沿用 `.npmrc` 和 npm 默认的 300000 ms / 2 次）。registry 偶尔卡住一个请求时，npm 默认要等满 5 分钟才重试。
- `npm-audit`（默认 `true`，即原行为：不干预，由 `.npmrc` / npm 默认决定）：设为 `false` 时模板自己的 `npm ci` 不做安装时 audit（导出 `NPM_CONFIG_AUDIT=false`，等同 `--no-audit`，会覆盖 `.npmrc` 里的 `audit=true`）。安装时的 audit 只打印一行汇总、不影响退出码，只多一次 registry 请求；`npm audit` 命令本身不受影响。设了 `install-command` 时不起作用（需要的话在命令里自己写 `--no-audit`）。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | 项目目录（相对仓库根）。 |
| `package-manager` | string | `auto` | auto (from lockfile) \| bun \| npm \| pnpm |
| `node-version` | string | `''` | Node version (also used with bun for tools that need node). Empty = .nvmrc / .node-version when present, else 24. |
| `bun-version` | string | `''` | Bun version (e.g. 1.3.14). Empty = .bun-version or package.json packageManager. |
| `install-command` | string | `''` | Override the install command (default = frozen-lockfile install for the package manager). |
| `lint-command` | string | `auto` | auto（有 lint 脚本就跑）/ 显式命令 / '' 跳过。 |
| `typecheck-command` | string | `auto` | auto（有 typecheck 脚本就跑）/ 显式命令 / '' 跳过。 |
| `test-command` | string | `auto` | auto runs the `test` script. For coverage, pass e.g. `bun test --coverage --coverage-reporter=lcov --coverage-dir=coverage`. |
| `build-command` | string | `auto` | 构建命令（node-ci: auto / 显式 / ''）。 |
| `coverage-path` | string | `''` | Coverage file to upload as coverage-js (e.g. coverage/lcov.info). It is renamed to lcov-js.info. |
| `e2e-command` | string | `''` | Playwright command (empty = no e2e job), e.g. "bunx playwright test". |
| `e2e-prepare-command` | string | `''` | Shell run before the e2e command (e.g. a build the tests serve). |
| `e2e-browsers` | string | `chromium` | Playwright browsers to install (space-separated). |
| `e2e-xvfb` | boolean | `false` | Wrap the e2e command in xvfb-run (headed WebGL tests). |
| `e2e-system-deps` | string | `always` | When to apt-install the browsers' system packages (fonts included): always (every run, as `playwright install --with-deps` / `install-deps`) or when-missing (only when a browser fails to launch; hosted runners already carry Chromium's libraries). |
| `upload-build` | string | `''` | Path of build output to upload as artifact `build` (retention 3 days). Empty = no upload. |
| `runs-on` | string | `ubuntu-latest` | Runner 标签。 |
| `timeout-minutes` | number | `15` | job 超时（分钟）。 |
| `e2e-timeout-minutes` | number | `20` | e2e job 的超时（分钟）。 |
| `e2e-needs-check` | boolean | `true` | true: E2E starts after Check passes. false: E2E runs in parallel with Check (it then also runs when Check fails). |
| `e2e-events` | string | `''` | Space-separated event names E2E runs on (e.g. `pull_request`); empty = every event. Other events skip the E2E job. |
| `e2e-paths` | string | `''` | Glob patterns (one per line, ** allowed, repository-root relative). When set, E2E on pull_request / push runs its steps only if a matching file changed; other events always run. |
| `npm-fetch-timeout` | string | `''` | npm fetch-timeout in ms for the install step (NPM_CONFIG_FETCH_TIMEOUT; npm's default is 300000). Empty = unset. |
| `npm-fetch-retries` | string | `''` | npm fetch-retries for the install step (NPM_CONFIG_FETCH_RETRIES; npm's default is 2). Empty = unset. |
| `npm-audit` | boolean | `true` | Run npm's install-time audit in the default `npm ci`; `false` = `npm ci --no-audit` (NPM_CONFIG_AUDIT=false). No effect with install-command. |

### `sonar.yml` — Sonar

Job：`Scan`。只下载 `coverage-*` 构件并扫描；无 token 时绿色跳过。调用方必须显式传 `SONAR_TOKEN`。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `coverage-pattern` | string | `coverage-*` | Artifact name pattern to download into coverage/ (empty = none). |
| `project-version` | string | `''` | sonar.projectVersion。空 = 不传；`auto` = 读根目录 Cargo.toml（`[package]` 或 `[workspace.package]`）/ package.json / pyproject.toml 的版本。不要写死在 sonar-project.properties 里。 |
| `args` | string | `''` | Extra scanner arguments (e.g. -Dsonar.qualitygate.wait=true). |
| `report-paths` | boolean | `true` | Pass the report path of every downloaded coverage file (see header). |
| `ignore-template-pins` | boolean | `true` | 忽略 `.github/workflows/**` 里的 githubactions:S7637（要求 full SHA pin），`@v1` 模板引用不再拉低 Security Rating；和仓库已有的 multicriteria 合并（见“已知限制”）。 |
| `cache` | boolean | `false` | 用 actions/cache 缓存 scanner CLI（runner tool cache 下的 `sonar-scanner-cli`）和 `~/.sonar/cache`（SonarQube Cloud 下发的 JRE 和插件），每次扫描省去下载和校验（约 7–13 秒）。按 OS / 架构 / ISO 周一个条目，每周从新下载重建；只在默认分支写入，PR 只读。占仓库 10 GB Actions 缓存里几百 MB，语言缓存已经接近配额的仓库别开。 |
| `timeout-minutes` | number | `15` | job 超时（分钟）。 |

secrets: `SONAR_TOKEN`

### `docker.yml` — Docker

Job：`Build and push`。调用方 job 权限：`contents: read`、`packages: write`、`pull-requests: read`。tag 规则：分支、PR、`sha-<long>`、`sha-<short>`、tag 上的 `X.Y.Z` / `X.Y` / `latest`。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `image` | string | `''` | Full image name. Empty = ghcr.io/<owner>/<repo> lowercased. |
| `context` | string | `.` | docker build context。 |
| `file` | string | `''` | Dockerfile path. Empty = <context>/Dockerfile. |
| `target` | string | `''` | Dockerfile 多阶段构建的 target。 |
| `platforms` | string | `linux/amd64` | e.g. linux/amd64 or linux/amd64,linux/arm64 (QEMU is set up for non-amd64). |
| `build-args` | string | `''` | Extra build args, one KEY=VALUE per line. |
| `version-build-arg` | string | `''` | Name of a build arg that receives the version (tag without prefix, or <branch>-<sha7>). Empty = none. Avoid declaring it early in the Dockerfile: it busts every later layer. |
| `tag-prefix` | string | `v` | Git tag prefix for release tags (v, engine-v, ...). |
| `latest` | string | `auto` | auto (stable tag that is the highest semver tag with this prefix) \| true \| false |
| `extra-tags` | string | `''` | Extra docker/metadata-action tag rules, one per line. |
| `defer-moving-tags` | boolean | `false` | 分支 push 只推 `:sha-*`，移动 tag（`:<branch>`、非 sha 的 extra tag）放进 `deferred-tags` 输出，由 `docker-retag.yml` 在 CI OK 之后移。PR 和 tag push 不受影响。 |
| `promote-on-tag` | boolean | `false` | On tag pushes, re-tag the :sha-<sha> image instead of rebuilding. |
| `promote-wait-minutes` | number | `0` | How long to wait for the :sha-<sha> image to appear before building instead. |
| `pr-paths` | string | `''` | Glob patterns (one per line, ** allowed). When set, PR builds run only if a matching file changed. |
| `cache-backend` | string | `gha` | gha \| registry \| none |
| `cache-mode` | string | `min` | min \| max (max also caches intermediate stages, e.g. cargo-chef cook) |
| `provenance` | string | `false` | build-push-action provenance (false keeps GHCR free of unknown/unknown manifests). |
| `sbom` | string | `false` | build-push-action 的 sbom。 |
| `build-record` | boolean | public 仓库 `true`，私有仓库 `false`（`${{ !github.event.repository.private }}`） | 上传 build record 构件（`<owner>~<repo>~<id>.dockerbuild`，保留 3 天，只有 Docker Desktop 的构建历史会读）。私有仓库默认不传：构件存储按账号计配额，配额满了之后整个账号所有工作流的 upload-artifact 都会失败。显式传值时以显式值为准。 |
| `artifact-name` | string | `''` | Same-run workflow artifact to download before the build (e.g. prebuilt binaries). Supports a glob pattern. |
| `artifact-path` | string | `dist` | Where to put the downloaded artifact (relative to the repo root). |
| `artifact-merge` | boolean | `true` | Merge multiple matching artifacts into artifact-path (false = one sub-directory per artifact). |
| `prepare-command` | string | `''` | Shell run after checkout and the artifact download, before the build (e.g. lay out a binary context). |
| `submodules` | string | `false` | actions/checkout 的 submodules（false / true / recursive）。 |
| `runs-on` | string | `ubuntu-latest` | Runner 标签。 |
| `timeout-minutes` | number | `45` | job 超时（分钟）。 |

outputs: `image`, `digest`, `version`, `deferred-tags`（没推的移动 tag，每行一个完整引用；没有则为空）

### `docker-retag.yml` — Docker retag

Job：`Move tags`。调用方 job 权限：`contents: read`、`packages: write`。用 `docker buildx imagetools create` 把 tag 指向已在 registry 里的 digest，不重建。放在 `ci-ok` 之后（`needs: [docker, ci-ok]`，`if: ${{ !cancelled() && needs.ci-ok.result == 'success' && needs.docker.outputs.deferred-tags != '' }}`；只写 `deferred-tags != ''` 时，ci-ok 上游有 job 被 skip 就会连带跳过）。移动前读出 tag 当前镜像的 `org.opencontainers.image.revision`，用 compare API 判断：已经指向更新的 commit 就跳过（并发的 main run 乱序结束时不会把 `:main` 往回拨）。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `image` | string | `''` | 镜像名。空 = ghcr.io/<owner>/<repo>（小写）。 |
| `digest` | string | `''` | 要打 tag 的 digest（sha256:...）。空 = 本 commit 的 `:sha-<sha>`。 |
| `tags` | string | 必填 | 每行一个 tag，完整引用（image:tag）或只写 tag 名。 |
| `registry` | string | `''` | 登录的 registry。空 = `image` 的 host 部分。 |
| `check-ancestry` | boolean | `true` | tag 已指向更新的 commit 构建的镜像时跳过。 |
| `recheck-delay` | number | `10` | 写入后等多少秒再检查一次 tag（只在 `check-ancestry` 时；整数秒）。要长于并发的旧 commit run 从读 tag 到写 tag 的时间（见“已知限制”）。 |
| `timeout-minutes` | number | `10` | job 超时（分钟）。 |

outputs: `moved`（实际移动的 tag，每行一个）

### `release-gate.yml` — Release gate

Job：`Gate`。调用方 job 权限：`contents: read`、`checks: read`。outputs 供后续 job 使用：`version`、`tag`、`is-tag`（只有 tag 的 push 事件为 `true`；dry run 为 `false`，包括在 tag 上手动 workflow_dispatch）、`prerelease`。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `version-source` | string | `cargo` | cargo \| pyproject \| package-json \| file \| go \| none（`go` 读 Go 源码里的 `Version = "..."`，见 `actions/verify-version`；`none` 只取 tag） |
| `version-path` | string | `''` | Manifest path (default per source). |
| `version-extra-paths` | string | `''` | Other manifests that must carry the same version, one per line. |
| `tag-prefix` | string | `v` | tag 前缀（v、engine-v ...）。 |
| `commit-suffix` | boolean | `false` | `true` 时另外接受 `<tag-prefix><manifest 版本>-<被打 tag 的 commit 前 7–40 位 hex>`，作为该版本的预发布（`version` 带后缀，`prerelease=true`）：未发布版本的测试构建，之后正式 tag 打在同一 commit 上。见 `actions/verify-version`。 |
| `require-check` | string | `CI OK` | Check run that must be green on the tagged commit. Empty = do not wait. |
| `wait-minutes` | number | `30` | Maximum wait for the check (the job itself times out at 60). `0` = check once and fail at once unless it has already succeeded (no billed wait; tag only after "CI OK" is green, see 约定 "Release 不等 CI"). |

outputs: `version`, `tag`, `is-tag`, `prerelease`

### `rust-release.yml` — Rust release

Job：`Build <label>`（每个 target 一个）。产物：构件 `release-<label>`（`<asset>.tar.gz` 或 `.zip`），可选 `bin-<label>`、`private-<label>`（`private-files` 列出的路径：不进压缩包、不进 `bin-<label>`，`gh-release.yml` 的默认 `artifact-pattern` 也取不到它；能读仓库的人都能下载构件，秘密要先加密）。`targets` 每项字段：`label`、`os`、`target`（必填），`builder`（cargo / zigbuild / cross / ndk）、`bins`、`features`、`files`、`extra-files`、`format`、`layout`、`apt`。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `version` | string | **必填** | Release version (from release-gate). |
| `tag` | string | `''` | Release tag (from release-gate; empty on dry runs). |
| `name` | string | `''` | Asset base name. Empty = repository name lowercased. |
| `bins` | string | `''` | Binary names to package, one per line or space-separated. Empty = `name`. |
| `targets` | string | 见文件头 | JSON list of targets (see header). |
| `cargo-args` | string | `''` | Extra cargo build args (e.g. -p my-crate). |
| `features` | string | `''` | Feature flags for every target (e.g. --features media-ffi). |
| `profile` | string | `release` | cargo profile（release / dev / 自定义）。 |
| `toolchain` | string | `''` | Toolchain override (empty = rust-toolchain.toml, else stable). |
| `cache` | boolean | `false` | Restore the per-target rust-cache (see header). Default off. |
| `extra-cache-path` | string | `''` | Extra path cached with actions/cache (e.g. a prebuilt compiler plugin). Restored always, saved only on the default branch. |
| `extra-cache-key` | string | `''` | Key for extra-cache-path; the runner OS and arch are appended. |
| `zig-version` | string | `0.15.2` | Zig used by the zigbuild builder (pinned; build.rs scripts may call zig directly). |
| `cargo-zigbuild-version` | string | `0.23.4` | zigbuild builder 用的 cargo-zigbuild 版本（固定）。 |
| `build-env` | string | `''` | KEY=VALUE lines exported to the build step; {version} and {tag} are substituted. |
| `build-secret-names` | string | `''` | Comma-separated env var names that receive secrets build-secret-1..3, in order (compile-time secrets). |
| `require-build-secrets` | boolean | `false` | Fail the build step before compiling if any env var named in `build-secret-names` is empty (its `build-secret-N` was not passed). For compile-time secrets that must be baked in. |
| `build-command` | string | `''` | Replace cargo build entirely (custom toolchains). Env: TARGET, LABEL, VERSION, PROFILE, BIN_DIR. The command must put the binaries into $BIN_DIR. |
| `setup-command` | string | `''` | Shell hook before the build (e.g. fetch a pinned C++ engine). |
| `apt-packages` | string | `''` | apt packages for Linux runners. |
| `submodules` | string | `false` | actions/checkout 的 submodules（false / true / recursive）。 |
| `extra-files` | string | `''` | Files added to every archive, one per line (`src=>dest` renames). |
| `asset-name` | string | `{name}-{version}-{label}` | Archive name template: {name} {version} {tag} {label} {target}. |
| `layout` | string | `dir` | dir (files under a top-level folder) \| flat (files at archive root) |
| `upload-binaries` | boolean | `false` | Also upload raw binaries as artifact bin-<label> (e.g. for a thin Docker image built from them). |
| `private-files` | string | `''` | Paths uploaded as artifact private-<label>, one per line (files or directories), for build outputs that must not ship: never added to the archive, to bin-<label> or to a release. Every listed path must exist. Whoever can read the repository can download an artifact, so encrypt anything secret before listing it. |
| `private-retention-days` | number | `1` | Days the private-<label> artifact is kept. |
| `fail-fast` | boolean | `false` | Cancel the other targets as soon as one fails (default false = every target finishes). 一个 target 失败时 gh-release 本来就发不出去（它要全部构件），私有仓库设 `true` 可以省掉其余 target（尤其是按 10 倍计费的 macOS）的分钟数；代价是 dry run 里看不到其余 target 的结果。 |
| `timeout-minutes` | number | `60` | job 超时（分钟）。 |

secrets: `build-secret-1`, `build-secret-2`, `build-secret-3`

### `go-release.yml` — Go release

Job：`Build`。产物：构件 `release-go`，可选 `bin-go`。`binaries` 每行 `name=./cmd/name`。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `version` | string | **必填** | 发布版本（来自 release-gate）。 |
| `tag` | string | `''` | 发布 tag（来自 release-gate；dry run 时为空）。 |
| `binaries` | string | `''` | name=package lines. Empty = <repo name>=. . |
| `platforms` | string | `linux/amd64 linux/arm64` | GOOS/GOARCH list, space-separated. |
| `ldflags` | string | `-s -w -X {module}/version.Version={tag}` | go build -ldflags，可用 {version} {tag} {commit} {date} {module}。 |
| `cgo` | string | `0` | CGO_ENABLED。 |
| `go-version-file` | string | `go.mod` | 固定 Go 版本的文件（go.mod 或 .go-version）。 |
| `extra-files` | string | `''` | Files added to every archive, one per line (`src=>dest` renames). |
| `asset-name` | string | `{name}-{label}` | Archive name template: {name} {version} {tag} {os} {arch} {label} (label = os-arch). |
| `layout` | string | `flat` | flat (files at archive root) \| dir |
| `build-command` | string | `''` | Replace the built-in build (must write archives to ./dist). Env: VERSION, TAG. |
| `upload-binaries` | boolean | `false` | Also upload raw binaries as artifact bin-go (dist-bin/<os>-<arch>/...). |
| `timeout-minutes` | number | `20` | job 超时（分钟）。 |

### `maturin-wheels.yml` — Maturin wheels

Jobs：每个 target × variant 一个 wheel job（构件 `wheels-<variant>-<label>`），可选 `sdist`（`wheels-sdist-<variant>`）。abi3 crate 用默认 `interpreters`；非 abi3 用 `find` + `setup-python-versions`。`targets` 每项字段：`label`、`os`、`target`，可选 `manylinux`、`interpreters`、`test`（只有 `"test": false` 跳过冒烟测试和 `test-command`；不写即测试）。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | Directory with pyproject.toml (maturin project). |
| `targets` | string | 见文件头 | JSON target 列表（字段见文件头）。 |
| `variants` | string | `[""]` | JSON list of package variants; each job gets WHEEL_VARIANT for configure-command. '[""]' = single package. |
| `configure-command` | string | `''` | Shell run before building (e.g. rewrite the package name per variant). Env WHEEL_VARIANT, VERSION. |
| `version` | string | `''` | Version passed to configure-command as VERSION. |
| `interpreters` | string | `''` | "" (maturin default, abi3) \| "find" (--find-interpreter) \| space-separated list for -i. See header. |
| `setup-python-versions` | string | `''` | Extra Pythons installed on macOS/Windows runners before the build (space- or newline-separated), e.g. "3.9 3.10 3.11 3.12 3.13 3.14 3.14t" together with interpreters "find". Linux builds use the manylinux container's interpreters and ignore this. |
| `args` | string | `''` | Extra maturin build args (e.g. --features python). |
| `manylinux` | string | `auto` | manylinux 策略（auto / 2_28 / musllinux_1_2 ...）。 |
| `before-script-linux` | string | `''` | Script run inside the manylinux container before building (system deps). {target} and {variant} are substituted, e.g. `if [ "{variant}" = skia ]; then bash deps.sh {target}; fi`. |
| `sdist` | boolean | `true` | 同时构建 sdist。 |
| `smoke-import` | string | `''` | Module to import after installing the built wheel (empty = no smoke test). |
| `test-command` | string | `''` | Shell run after the smoke install (working-directory), e.g. "pip install pytest && pytest tests". Needs smoke-import. |
| `python-version` | string | `3.13` | Python used for the smoke test. |
| `timeout-minutes` | number | `45` | job 超时（分钟）。 |

### `gh-release.yml` — GitHub Release

Job：`Publish`。调用方 job 权限：`contents: write`。下载 `artifact-pattern` 匹配的构件，生成 SHA256SUMS，创建/更新 release；带 `-` 的版本是 prerelease 且不设 latest。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `tag` | string | **必填** | Tag to publish (usually needs.gate.outputs.tag). |
| `prerelease` | string | `false` | 'true' / 'false' (usually needs.gate.outputs.prerelease). |
| `artifact-pattern` | string | `release-*` | Artifact name pattern to attach (empty = release without assets). |
| `files` | string | `*` | Globs (relative to the download dir) of files to attach, one per line. |
| `checksums` | boolean | `true` | 生成 SHA256SUMS-<tag>.txt。 |
| `body-path` | string | `''` | Curated notes file ({tag} is substituted, e.g. docs/releases/{tag}.md); used when it exists, else notes are generated. |
| `draft` | boolean | `false` | 创建为草稿。 |

### `pages.yml` — Pages

Jobs：`Build`（每个事件都构建）、`Deploy`（只在 push 默认分支时）。调用方 job 权限：`contents: read`、`pages: write`、`id-token: write`；仓库 Pages 来源设为 GitHub Actions。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `working-directory` | string | `.` | 项目目录（相对仓库根）。 |
| `bun-version` | string | `''` | Bun version (empty = package.json packageManager / .bun-version). |
| `install-command` | string | `bun install --frozen-lockfile` | 安装命令。 |
| `build-command` | string | `bun run docs:build` | 构建命令（node-ci: auto / 显式 / ''）。 |
| `output-dir` | string | `docs/.vitepress/dist` | Build output directory, relative to working-directory. |
| `deploy` | boolean | `true` | Deploy when the run is a push to the default branch. |

### `actionlint.yml` — Workflow lint

Job：`actionlint`（actionlint 内置调用 shellcheck）。

| input | 类型 | 默认 | 说明 |
|---|---|---|---|
| `actionlint-version` | string | `1.7.12` | actionlint release (without the v), downloaded from rhysd/actionlint and checked against its checksums file. |

### `actions/apt-install` — Apt install

Install Debian/Ubuntu packages with retries. Works on hosted runners (sudo) and in root containers (no sudo). No-op when `packages` is empty.

| input | 默认 | 说明 |
|---|---|---|
| `packages` | `''` | Space- or newline-separated package list. |
| `attempt-timeout` | `180` | 每次尝试里两个联网阶段（`apt-get update`、下载软件包）各自的秒数上限，超时就杀掉并重试（共 3 次）；`0` = 不限。解包从已下载的文件进行，不受限（中断 dpkg 会留下半配置的系统）。每次 apt 调用还带 `Acquire::Retries 5` 和 HTTP(S) 超时 20 秒。 |

### `actions/cargo-publish` — Cargo publish

Publish crates to crates.io in the given order, idempotently: a version that is already on the index is skipped, and each crate waits for the index before the next one is published (core -> cli style workspaces). The token only reaches the publish commands.

| input | 默认 | 说明 |
|---|---|---|
| `packages` | **必填** | Crate names in publish order, one per line. |
| `token` | **必填** | crates.io token (secret CARGO_REGISTRY_TOKEN, or the output of rust-lang/crates-io-auth-action). |
| `dry-run` | `false` | 'true' runs cargo publish --dry-run only. |
| `index-wait-attempts` | `40` | How many 15 s polls to wait for each crate to appear on the index. |

### `actions/ci-ok` — CI OK

Body of a caller's aggregate "CI OK" job. Fails when a needed job failed or was cancelled, and also when any other job of this run has already finished as failure, cancelled, timed out, startup failure or action required (the jobs API, latest attempt of each job). Skipped and neutral jobs pass; jobs that have not finished (CI OK itself, jobs that need it) are not looked at. The run-wide check closes a gap in `contains(needs.*.result, 'cancelled')`: a job inside a reusable workflow that GitHub cancels because no runner picked it up can leave the calling job's `needs.<id>.result` green. Needs `actions: read` on the CI OK job (private repos; public repos can read the jobs API without it). A failed jobs API call is retried twice, 5 s apart, then CI OK fails.

| input | 默认 | 说明 |
|---|---|---|
| `needs` | **必填** | `${{ toJSON(needs) }}` of the CI OK job. |
| `ignore-jobs` | `''` | Job names as shown in the checks list (e.g. `Rust / MSRV`), one per line, bash patterns (`*` also matches across ` / `), whose failure or cancellation in the run-wide check does not fail CI OK. A needed job that failed or was cancelled always fails. |
| `token` | `${{ github.token }}` | Token with actions:read. |

### `actions/package-archive` — Package archive

Stage files and create <asset>.tar.gz (or .zip on Windows / when requested) in `out-dir`. Works on Linux, macOS and Windows (Git Bash). Prints the archive path as an output.

| input | 默认 | 说明 |
|---|---|---|
| `asset` | **必填** | Archive base name without extension (e.g. haruki-hmes-v1.2.0-x86_64-unknown-linux-musl). |
| `files` | **必填** | Files or directories to include, one per line. `src=>dest` renames inside the archive. |
| `format` | `auto` | auto (zip on Windows targets, else tar.gz) \| tar.gz \| zip |
| `layout` | `dir` | dir = files under a top-level <asset>/ directory; flat = files at archive root. |
| `windows` | `false` | 'true' when packaging a Windows target (selects zip in auto mode). |
| `out-dir` | `dist` | Output directory. |

outputs: `path`

### `actions/setup-rust` — Setup Rust

Install a Rust toolchain and restore Swatinem/rust-cache. The toolchain comes from the `toolchain` input, else the channel in rust-toolchain(.toml), else stable. The cache is saved only from the default branch (PRs and tags restore, never write).

| input | 默认 | 说明 |
|---|---|---|
| `toolchain` | `''` | Toolchain override (e.g. 1.98.0). Empty = rust-toolchain(.toml) channel, else stable. |
| `components` | `''` | Comma-separated rustup components (e.g. rustfmt,clippy). |
| `targets` | `''` | Comma-separated extra targets (e.g. wasm32-unknown-unknown). |
| `working-directory` | `.` | Directory that holds rust-toolchain(.toml) and the main Cargo project. |
| `cache` | `true` | Restore/save Swatinem/rust-cache. |
| `cache-key` | `''` | rust-cache shared-key. Use one key per job purpose (lint, test, coverage, release-<label>). |
| `cache-workspaces` | `''` | rust-cache workspaces ("dir -> target" per line). Empty = "<working-directory> -> target". |
| `cache-save` | `auto` | 'auto' saves only on the default branch; 'true'/'false' force it. |
| `cache-all-crates` | `false` | Pass-through to rust-cache (keep installed crates such as cargo-llvm-cov). |

outputs: `toolchain`

### `actions/verify-version` — Verify version

Resolve the release version and, on a tag push, fail unless the tag equals <tag-prefix><version declared in the manifest>. The version lives in the manifest (bumped by a PR before tagging); CI never rewrites Cargo.toml/pyproject from the tag.

| input | 默认 | 说明 |
|---|---|---|
| `source` | `cargo` | cargo \| pyproject \| package-json \| file \| go \| none. 'none' takes the version from the tag only. 'go' reads the string assigned to `Version` in a Go file (`var Version = "v1.2.3"`, `const Version = ...` or a `Version = ...` line in a var block) and strips a leading tag-prefix, for repos that keep the version in Go source and inject the tag with `-ldflags -X`. |
| `path` | `''` | Manifest path. Defaults per source (Cargo.toml, pyproject.toml, package.json, VERSION, version/version.go). |
| `extra-paths` | `''` | Additional manifests (same source syntax is auto-detected by file name) that must carry the same version, one per line. |
| `tag-prefix` | `v` | Tag prefix in front of the version (v, engine-v, ...). |
| `commit-suffix` | `false` | 'true' also accepts a tag <tag-prefix><manifest version>-<commit>, where <commit> is the first 7 to 40 hex characters of the tagged commit (a test build of an unreleased version from the commit the final tag will later point at). The version output is then <manifest version>-<commit> and prerelease is 'true'. Needs a manifest version without a pre-release part. Default 'false': only <tag-prefix><manifest version> matches. |

outputs: `version`, `tag`, `is-tag`, `prerelease`

### `actions/wait-for-checks` — Wait for checks

Block until the named check run on a commit has completed, and fail unless it succeeded. Used by release workflows so a tag on a red (or still running) main commit never ships, and so the main-built image already exists when the tag re-tags it. Needs `checks: read` (and `contents: read`).

| input | 默认 | 说明 |
|---|---|---|
| `check-name` | `CI OK` | Check run name to wait for (the aggregate job name in ci.yml). |
| `sha` | `${{ github.sha }}` | Commit to inspect. |
| `timeout-minutes` | `30` | Give up after this many minutes. `0` = check once, without waiting: fail unless the check has already succeeded (a transient API error is retried up to 3 times, 5 s apart). |
| `token` | `${{ github.token }}` | Token with checks:read. |

## License

MIT，见 [LICENSE](LICENSE)。
