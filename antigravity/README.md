# Deep Research Skills · Antigravity 版

把本仓库的深度调研工作流（中文版）移植到 Google Antigravity：先生成调研 outline，再按分组派多个 web-search 子 agent 并行深挖，最后由主对话写成讲述式 HTML 报告。

**模型不写死**：skill 里不预设任何厂商的具体模型。子 agent 分"强模型 / 快模型"两档，具体用哪个模型，`/research` 开跑前会问你，`/research-deep` 派发前再确认一次；写报告前也会问你主对话用哪个模型。

## 目录结构

```
antigravity/
├── install.sh                        # macOS / Linux 一键安装
├── skills/                           # 5 个 skill（每个文件夹一个 SKILL.md）
│   ├── research/                     # /research：生成 outline
│   │   └── scripts/validate_json.py  # JSON 字段覆盖校验（需 pyyaml）
│   ├── research-add-items/           # /research-add-items：补充调研对象
│   ├── research-add-fields/          # /research-add-fields：补充字段
│   ├── research-deep/                # /research-deep：子 agent 并行深度调研
│   └── research-report/              # /research-report：讲述式 HTML 报告
└── agents/                           # 2 个自定义子 agent
    ├── web-search-agent/             # 信息检索类 item
    │   ├── agent.md
    │   └── modules/                  # 搜索策略模块（两个 agent 共用）
    └── web-search-agent-deep/        # 需要深度判断的 item
        └── agent.md
```

## 安装

先装 Python 依赖（校验脚本要用）：

```bash
python3 -m pip install pyyaml
```

### macOS / Linux

全局安装（所有项目可用，装到 `~/.gemini/config/skills` 与 `~/.gemini/config/agents`）：

```bash
bash install.sh
```

只装到某个项目（装到 `<项目>/.agents/skills` 与 `<项目>/.agents/agents`）：

```bash
bash install.sh --workspace /path/to/your/project
```

较老的 Antigravity IDE 只认 `~/.gemini/antigravity/skills` 时，加 `--legacy-ide`。

### Windows（PowerShell）

```powershell
New-Item -ItemType Directory -Force "$HOME\.gemini\config\skills","$HOME\.gemini\config\agents" | Out-Null
Copy-Item -Recurse -Force skills\* "$HOME\.gemini\config\skills\"
Copy-Item -Recurse -Force agents\* "$HOME\.gemini\config\agents\"
```

装好后新开一个对话（CLI 里也可以 `/skills reload`），输入 `/` 应能看到 `research` 等 5 个命令。

## 使用

```
/research AI Agent 产品格局 2026     # 生成 outline，开跑前一次问清：时间范围、执行模式、强/快模型、并行数、item 分配
/research-add-items                  # 可选：补充调研对象
/research-add-fields                 # 可选：补充字段
/research-deep                       # 分批派子 agent 深挖，每批结束问你是否补深 / 开下一批
/research-report                     # 写讲述式 HTML 报告，文件在 <主题>/ 目录下，浏览器直接打开
```

结果文件都在工作区的 `<主题>/` 目录：`outline.yaml`、`fields.yaml`、`results/*.json`、报告 `.html`。中断后重跑 `/research-deep` 会跳过已完成的 item。

## 模型怎么选、怎么生效

- **执行模式**：性能 = 子 agent 全用强模型；标准（默认）= 检索类用快模型、判断类用强模型；经济 = 全用快模型。
- **问你的时机**：`/research` Step 2 问强/快模型各用哪个，记在 `outline.yaml` 的 `execution.models`；`/research-deep` 开跑前再确认；`/research-report` 开写前确认主对话模型。选项由 agent 当场查当前环境可用的模型/档位来给（CLI 下会用 `agy models`），查不到时给 `inherit`（沿用当前对话模型）/ `pro` / `flash`，你也可以直接写模型名。
- **怎么落地**（`/research-deep` 按顺序用第一个可行的，并告诉你用的是哪种）：
  1. 派发子 agent 的工具支持指定模型 → 直接按组传入；
  2. 用 Dynamic Workflows（App / CLI 的 `/run-workflow`）派发，工作流的 `agent()` 可按组指定档位（`inherit` / `flash_lite` / `flash` / `pro`），脚本需你审批；
  3. 都不支持 → 子 agent 按定义文件的 `model: inherit` 沿用当前对话模型，派发前会问你是否继续、或先切换模型；
  4. 环境不支持子 agent → 主对话按组串行执行同一流程。
- 两个 agent 定义文件里写的是 `model: inherit`，不绑定任何模型。想固定某一档，可以把它改成 `flash` 或 `pro`。

## 和 Claude Code 版的区别

- Claude 的 opus / sonnet 写死档位 → 改为"强 / 快"两档，具体模型运行时问你。
- `AskUserQuestion` → 有提问工具就用，没有就在对话里给编号可选项，等你回复。
- `effort: medium/high` 在 Antigravity 的 agent 定义里没有对应字段 → deep 版 agent 改为在正文里多一段"深度判断要求"。
- 校验脚本从 `~/.claude/skills/research/` 改为随 skill 打包在 `research/scripts/`，运行时自动查找绝对路径。
- 报告直接写到本地 `<主题>/` 目录，不再走 Claude 的文件发送或 Artifact 发布；git 分支存档改为可选。

## 已知待验证点

以下行为依据 Antigravity 官方文档编写，尚未在真机上逐项跑通，首次使用时留意：

- `invoke_subagent` / `define_subagent` 是否接受模型参数（文档未写明）。不接受时会自动退到上面第 2、3 种落地方式。
- Antigravity IDE 是否支持自定义子 agent 和 `invoke_subagent`（文档只写明了 App 与 CLI）。不支持时退到第 4 种：主对话串行执行。
- skill 内脚本的相对路径从哪个目录解析（文档未说明）。因此 `/research-deep` 会先查出校验脚本的绝对路径再用。
