---
name: research-deep
description: 读取 /research 生成的调研outline，按分组为每个item派发独立的 web-search 子agent 并行深度调研，结果写成结构化JSON并用脚本校验；支持分批、断点续传与定向补深。用 /research-deep 触发。
---

# Research Deep - 深度调研（Antigravity 版）

## 触发方式
`/research-deep`

## 提问方式
需要用户确认或选择时，一律用**编号可选项**提问：有提问工具就用；没有就在对话里给每问 2–4 个互斥选项（推荐项放第一并标"（推荐）"，注明也可直接写其他答案），然后**停下等用户回复**。

## 执行流程

### Step 1: 定位Outline、确认模型、准备校验脚本
1. 在当前工作目录查找 `*/outline.yaml`，读取items列表、execution配置（含mode、models、agent_groups）。若没有 agent_groups（旧outline），按 mode、core_items、items_per_agent 现场分组。旧outline里 agent_groups 的 `model: opus` 视为 `strong`、`model: sonnet` 视为 `fast`。
2. **确认模型（到时问用户）**：
   - 若 `execution.models` 缺失，或其中写的是旧的 Claude 档位（opus/sonnet），**必须**用可选项问用户强模型、快模型各用哪个（选项的给法同 research Step 2：先查当前环境可用的模型/档位，如 CLI 的 `agy models`；查不到就给 inherit / pro / flash，并允许直接写模型名），写回 outline.yaml；
   - 若已有，把分组（共几个子agent、每组哪些item、强/快哪一档、对应实际模型）展示给用户，用一问确认：A. 沿用（推荐） B. 改模型 C. 改分组。
3. **定位校验脚本** `{validator_path}`：依次查找下列位置中第一个存在的 `research/scripts/validate_json.py`，取其**绝对路径**：
   - `<工作区>/.agents/skills/research/scripts/validate_json.py`（以及各上级目录直到仓库根的 `.agents/skills/...`）
   - `~/.gemini/config/skills/research/scripts/validate_json.py`
   - `~/.agents/skills/research/scripts/validate_json.py`
   - `~/.gemini/antigravity/skills/research/scripts/validate_json.py`、`<工作区>/.agent/skills/research/scripts/validate_json.py`（旧路径）
   都找不到时在家目录下搜索 `validate_json.py`；仍找不到就告诉用户需要先安装本套 skill。
4. **确定 Python 命令** `{python}`：优先 `python3`，不可用再用 `python`（Windows 一般是 `python`）。运行 `{python} -c "import yaml"` 检查 pyyaml；缺失就用可选项问用户是否执行 `{python} -m pip install pyyaml`。

### Step 2: 断点续传检查
- 检查output_dir下已完成的JSON文件
- 跳过已完成的items；多item组里已完成的item从组内剔除，整组都完成则跳过该组

### Step 3: 分批执行
- 派发单位是 `execution.agent_groups` 里的一组：每组 = 一个子agent（核心item通常一组一个，其余一组多个）
- 按batch_size分批，每批最多 batch_size 个子agent同时运行（完成一批需要得到用户同意才可进行下一批，用可选项询问）
- 用 `invoke_subagent` 在后台并行派发子agent（类型见下），不要把子agent的完整过程输出回主对话（每个子agent完成时有明确的输出文件）

**模型档位（按 execution.mode 决定）**：读取 outline.yaml 的 `execution.mode`，取值 `性能` / `标准` / `经济`（英文写法 `performance` / `standard` / `economy` 等价；缺省视为 `标准`；旧数字值 `1` / `2` / `3` 依次视为性能 / 标准 / 经济，更早的 `efficiency` 视为 `标准`），据此决定每组用强模型还是快模型（实际模型查 `execution.models`）：

- **性能模式（全强模型）**：所有子 agent **一律强模型**。重点核心 item 可一个 agent 只看一个，其余 item 可一个子 agent 负责多个。
- **标准模式（甜点区，默认）**：**信息检索类 item 用快模型**（检索+抽取+填字段是广度型任务，快模型性价比高）；**需要大量深度判断的 item 用强模型**，即满足以下任一条件：
  1. 可靠一手来源稀疏（几乎搜不到权威来源，需从少量证据判断）；
  2. 需要从零散/间接证据做**推断或预测**，而非直接摘录；
  3. 该 item 的字段本身要求**判断/评估**（如前景研判、争议裁定）而非罗列事实。
  默认用快模型——多数检索型 item 用快模型即可，避免退化成"全快"或"全强"。item 分配同性能模式。
- **经济模式（全快模型）**：所有子 agent **一律快模型**，各子 agent 分配多个 item。
- **多 item 组的模型**：取组内最高需求（组内有任一 item 需强模型则整组强模型），所以标准模式下需强模型的 item 尽量单独成组。
- **agent 类型（按任务性质选，与模式无关）**：信息检索类 item 派 `web-search-agent`；需要大量深度判断的 item（outline 里的 `judgment_items`；旧 outline 的 `opus_items` 视同）派 `web-search-agent-deep`。两者方法论一致，deep 版多一段"深度判断要求"。多 item 组的 agent 类型同样取组内最高需求。
- 快模型不要选最轻量的 lite 档跑 deep 阶段：它对多源交叉、来源可信度判断、长上下文抽取偏弱，易抽浅漏口径（用户坚持时照办）。

**模型落地方式（按顺序用第一个可行的，派发第一批前告诉用户用的是哪种）**：
1. **派发时直接指定**：若当前环境的 `invoke_subagent` / `define_subagent` 支持模型参数，就为每组显式传入该组的实际模型（`execution.models.strong` 或 `.fast`）。也可以用 `define_subagent` 定义一个临时子agent：模型设为该组模型，系统提示复用对应 agent 定义文件的正文。
2. **Dynamic Workflows**（Antigravity App / CLI，`/run-workflow`）：生成一个工作流脚本，每组一个 `agent(prompt, type_name=..., model=...)` 调用（`type_name` 用 `web-search-agent` / `web-search-agent-deep`，`model` 用该组模型），同一批用 `parallel` 并行；脚本需用户审批。注意工作流的 `model` 只接受档位（`inherit` / `flash_lite` / `flash` / `pro`）：用户选的是具体模型名时，先用可选项问用户对应哪一档；`parallel` 中一个失败会取消同批其他任务，但已写出的JSON不会丢，Step 2 断点续传可接着跑。
3. **都不支持**：子agent按其定义文件里的 `model`（默认 `inherit`，即当前对话模型）运行。派发前用可选项告诉用户并询问：A. 就这样继续（推荐） B. 我先在模型下拉框切换主对话模型再继续 C. 把两个 agent 定义文件的 `model` 改成所选档位（`inherit`/`flash`/`pro`）后重开对话再跑。
4. **环境不支持子agent**（如部分 IDE 版本）：由主对话按组**串行**执行同一 prompt 模板（逐个 item 写 JSON、跑校验），并告诉用户这一档无法分模型。

**参数获取**：
- `{topic}`: outline.yaml中的topic字段
- `{item_name}`: item的name字段
- `{item_related_info}`: item的完整yaml内容（name + category + description等）
- `{output_dir}`: outline.yaml中execution.output_dir（默认./results）
- `{fields_path}`: {topic}/fields.yaml的绝对路径
- `{output_path}`: {output_dir}/{item_name_slug}.json的绝对路径（slugify处理item_name：空格替换为_，移除特殊字符）
- `{python}`、`{validator_path}`: Step 1 确定的 Python 命令与校验脚本绝对路径
- 多item组另需：`{n}` 组内item数；`{item_related_info_i}` / `{output_path_i}` 第 i 个item的完整yaml与输出路径

**硬约束**：以下prompt必须严格复述，仅替换{xxx}中的变量，禁止改写结构或措辞。

**Prompt模板**：
```python
prompt = f"""## 任务
调研 {item_related_info}，输出结构化JSON到 {output_path}

## 字段定义
读取 {fields_path} 获取所有字段定义

## 输出要求
1. 按fields.yaml定义的字段输出JSON
2. 不确定的字段值标注[不确定]
3. JSON末尾添加uncertain数组，列出所有不确定的字段名
4. 所有字段值必须使用中文输出（调研过程可用英文，但最终JSON值为中文）

## 输出路径
{output_path}

## 验证
完成JSON输出后，运行验证脚本确保字段完整覆盖：
{python} {validator_path} -f {fields_path} -j {output_path}
验证通过后才算完成任务。
"""
```

**One-shot示例**（假设调研GitHub Copilot）：
```
## 任务
调研 name: GitHub Copilot
category: 国际产品
description: Microsoft/GitHub开发，首个主流AI编程助手，市场份额约40%，输出结构化JSON到 {project_dir}/results/GitHub_Copilot.json

## 字段定义
读取 {project_dir}/fields.yaml 获取所有字段定义

## 输出要求
1. 按fields.yaml定义的字段输出JSON
2. 不确定的字段值标注[不确定]
3. JSON末尾添加uncertain数组，列出所有不确定的字段名
4. 所有字段值必须使用中文输出（调研过程可用英文，但最终JSON值为中文）

## 输出路径
{project_dir}/results/GitHub_Copilot.json

## 验证
完成JSON输出后，运行验证脚本确保字段完整覆盖：
python3 /Users/me/.gemini/config/skills/research/scripts/validate_json.py -f {project_dir}/fields.yaml -j {project_dir}/results/GitHub_Copilot.json
验证通过后才算完成任务。
```

**多item组的Prompt模板**（组内item数 > 1 时使用；同样严格复述、仅替换变量，按组内item数重复"### Item i"段与输出路径行）：
```python
prompt = f"""## 任务
依次调研以下{n}个item，每个item输出一个结构化JSON。每完成一个item就立即写出它的JSON并运行验证，再开始下一个（中途中断时已完成的item不会丢失）。

### Item 1
调研 {item_related_info_1}，输出结构化JSON到 {output_path_1}

### Item 2
调研 {item_related_info_2}，输出结构化JSON到 {output_path_2}

## 字段定义
读取 {fields_path} 获取所有字段定义

## 输出要求
1. 按fields.yaml定义的字段输出JSON
2. 不确定的字段值标注[不确定]
3. JSON末尾添加uncertain数组，列出所有不确定的字段名
4. 所有字段值必须使用中文输出（调研过程可用英文，但最终JSON值为中文）

## 输出路径
{output_path_1}
{output_path_2}

## 验证
每个JSON写出后，运行验证脚本确保字段完整覆盖：
{python} {validator_path} -f {fields_path} -j {output_path_i}
全部item验证通过后才算完成任务。
"""
```

### Step 4: 等待与监控
- 等待当前批次完成（可在 Agent Manager / `/agents` 里看各子agent进度）
- 每批完成后依次：校验该批JSON（`{python} {validator_path} -f {fields_path} -d {output_dir}`）→ 检查补深点，有则趁热补深（见 Step 6，不要等全部批次跑完）→ 用可选项询问是否开下一批（补深计划可与这一问合并成一次询问）
- 存档（可选）：结果文件就在本地磁盘上，断点续传只靠 `results/*.json`。若工作区是 git 仓库且用户希望存档，把 `outline.yaml`、`fields.yaml`、`results/*.json` 提交到单独的 `research/<主题-slug>` 分支，不要提交到主分支，也不要提交可再生的报告文件
- 启动下一批
- 显示进度

### Step 5: 汇总报告
全部完成后输出：
- 完成数量
- 失败/不确定标记的items
- 输出目录

### Step 6: 定向补深（每批结束趁热做；复用已有agent，勿冷启动重跑）
每批完成后（不要攒到全部批次跑完）若某item字段偏薄、关键数字仅靠单一来源、或多源数字冲突：
- **趁热**：子agent刚跑完时，它的上下文还在（且多半还在模型的上下文缓存里），这时接着让它补，又快又省；拖久了缓存过期，续聊要重新处理整段上下文，更贵更慢。所以补深放在每批结束后、开下一批之前，补深的子agent计入 batch_size 并行上限；Step 5 汇总后只做最后一轮查漏。
- **优先唤醒该item对应的、仍在会话中的子agent**（多item组即负责该组的子agent；若环境支持向已有子agent发消息、或在 Agent Manager 里继续该子agent的对话，就带完整上下文继续），给出具体补深指令，例如"CTR区间只有一个来源，去读各家方法学把冲突数字调和掉并注明口径差异"。
- **补查分工**：item内部的补深（调和它见过的数字、澄清口径、补几次搜索）交给原子agent；**跨item的口径冲突**（两个item对同一数字给出不同值）或与原调研关系不大的新问题，由主对话统一，或新开一个"复核agent"集中处理——读相关JSON、按统一口径核对后写回并重新验证，多个小问题合并给同一个复核agent。
- 只对存疑字段**定向补充**，不要全部item重跑；补完重新运行校验脚本。
- 仅当对应agent已不可唤醒时，才用断点续传方式对该**单个**item冷启动新agent。

## Agent配置
- 后台执行: 是
- 子agent过程输出: 不回传主对话（以输出文件为准）
- 断点续传: 是
