---
name: research
description: 对目标话题进行初步调研，生成调研outline（items列表 + 字段定义）。用于学术调研、benchmark调研、技术选型、市场/公司调研等场景。用 /research <topic> 触发；之后接 /research-deep 深度调研、/research-report 出报告。
---

# Research Skill - 初步调研（Antigravity 版）

## 触发方式
`/research <topic>`

## 提问方式（全流程通用）
凡是需要用户确认或选择的地方，一律用**编号可选项**提问：
- 若当前环境提供向用户提问/让用户选择的工具，就用它；
- 否则直接在对话里提问：每问给 2–4 个互斥选项（A/B/C/D），推荐项放第一个并标"（推荐）"，末尾注明"也可以直接写其他答案"；多问一起问时给每问编号，方便用户一次回复（如 `1A 2B 3:pro`）；
- 问完**停下等用户回复**，不要替用户选。

## 模型约定（不写死任何具体模型）
本套 skill 不预设任何厂商的具体模型。子 agent 分两档：
- **强模型**（strong）：用于需要大量深度判断的 item；
- **快模型**（fast）：用于信息检索类 item。

两档各对应哪个模型，**到时问用户**（Step 2），写进 outline.yaml 的 `execution.models`；`/research-deep` 开跑前还会再确认一次。

## 执行流程

### Step 1: 模型内部知识生成初步框架
基于topic，利用模型已有知识生成：
- 该领域的主要研究对象/items列表
- 建议的调研字段框架

输出{step1_output}，用可选项确认：
- items列表是否需要增减？
- 字段框架是否满足需求？

### Step 2: 开跑前一次问清 + Web Search补充
**先用一次提问把以下六件事问清**（编号可选项，一条消息问完）：
1. **时间范围**（如：最近6个月、2024年至今、不限）；
2. **执行模式**（含义见 Step 4 的 execution.mode）：性能=全部子agent用强模型 / 标准=检索类用快模型、判断类用强模型（默认，推荐）/ 经济=全部用快模型；
3. **强模型用哪个**；
4. **快模型用哪个**（性能模式只用强模型、经济模式只用快模型，用不到的那一问可回复"跳过"）；
5. **最大子agent并行数**（即每批同时运行的子agent上限，写入 execution.batch_size，默认3；给 2/3/5 等常用档）；
6. **item分配**（每个item如何分配给子agent、每个子agent负责几个）：在问题里点名建议的重点核心item，给出如"核心item各自单独一个agent、其余每个agent 2–3个（性能/标准模式推荐）"/"每个agent只负责1个"/"每个agent 3–4个（经济模式推荐）"等选项；与第2问的模式冲突时以模式为准（经济模式下核心item也合并分组）。写入 execution.core_items 与 execution.items_per_agent。

**第3、4问的选项怎么给（重要）**：不要凭记忆写死模型名，先弄清当前环境能用什么：
- Antigravity CLI 可运行 `agy models` 列出可用模型；
- 子 agent 定义与 Dynamic Workflows 能指定的是**档位**：`inherit`（沿用当前对话模型）、`pro`、`flash`（工作流另有 `flash_lite`）；
- 把查到的可用项列成选项（强模型推荐"沿用当前对话模型（inherit）"或 `pro`，快模型推荐 `flash`）；查不到时就给：A. 沿用当前对话模型（inherit） B. pro 档 C. flash 档，并注明可直接写具体模型名。
- 用户的回答原样记录（档位名或具体模型名都行），模型如何落地见 research-deep Step 3。

**参数获取**：
- `{topic}`: 用户输入的调研话题
- `{YYYY-MM-DD}`: 当前日期
- `{step1_output}`: Step 1生成的完整输出内容
- `{time_range}`: 用户指定的时间范围

问清后启动1个 `web-search-agent` 子agent（后台；模型：性能模式用强模型，其余用快模型；派发与模型落地方式同 research-deep Step 3；环境不支持子agent时由主对话自己按同一模板执行）。

**硬约束**：以下prompt必须严格复述，仅替换{xxx}中的变量，禁止改写结构或措辞。

**Prompt模板**：
```python
prompt = f"""## 任务
调研话题: {topic}
当前日期: {YYYY-MM-DD}

基于以下初步框架，补充最新items和推荐调研字段。

## 已有框架
{step1_output}

## 目标
1. 验证已有items是否遗漏重要对象
2. 根据遗漏对象进行补充items
3. 继续搜索{topic}相关且{time_range}内的items并补充
4. 补充新fields

## 输出要求
直接返回结构化结果（不写文件）：

### 补充Items
- item_name: 简要说明（为什么应该加入）
...

### 推荐补充字段
- field_name: 字段描述（为什么需要这个维度）
...

### 信息来源
- [来源1](url1)
- [来源2](url2)
"""
```

**One-shot示例**（假设调研AI Coding发展史）：
```
## 任务
调研话题: AI Coding 发展史
当前日期: 2025-12-30

基于以下初步框架，补充最新items和推荐调研字段。

## 已有框架
### Items列表
1. GitHub Copilot: Microsoft/GitHub开发，首个主流AI编程助手
2. Cursor: AI-first IDE，基于VSCode
...

### 字段框架
- 基本信息: name, release_date, company
- 技术特性: underlying_model, context_window
...

## 目标
1. 验证已有items是否遗漏重要对象
2. 根据遗漏对象进行补充items
3. 继续搜索AI Coding 发展史相关且2024年至今内的items并补充
4. 补充新fields

## 输出要求
直接返回结构化结果（不写文件）：

### 补充Items
- item_name: 简要说明（为什么应该加入）
...

### 推荐补充字段
- field_name: 字段描述（为什么需要这个维度）
...

### 信息来源
- [来源1](url1)
- [来源2](url2)
```

### Step 3: 询问用户已有字段
用可选项询问用户是否有已定义的字段文件，如有则读取并合并。

### Step 4: 生成Outline（分离文件）
合并{step1_output}、{step2_output}和用户已有字段，生成两个文件：

**outline.yaml**（items + 配置）：
- topic: 调研主题
- request: 起始问题——把用户最初的提示词压缩提炼成一两句话（写进最终报告的"制作信息"）
- started_at: 开始调研的时间（带时区，如 `2026-09-24T12:06+08:00`；写进"制作信息"的制作时间）
- items: 调研对象列表
- execution:
  - batch_size: 最大并行子agent数，即每批同时运行的子agent上限
  - mode: 执行模式，取值 性能/标准/经济（默认 标准；旧数字值 1/2/3 依次等同性能/标准/经济）
    - `性能`（全强模型）：deep阶段子agent一律用强模型；重点核心item可一个agent只看一个，其他item可一个子agent负责多个；适合高价值、数据有争议、要对外发布的研究
    - `标准`（甜点区，默认）：信息检索类item用快模型，需要大量深度判断的item用强模型（判定条件见research-deep Step 3）；item分配同性能模式；适合大多数研究
    - `经济`（全快模型）：deep阶段子agent一律用快模型，各子agent分配多个item；最省，适合探索性、以信息汇总为主的研究
    - 三种模式下最终report的综合都在主对话完成（见research-report）
  - models: Step 2 用户选的模型，原样记录：
    - strong: 强模型（档位名如 `inherit`/`pro`，或具体模型名）
    - fast: 快模型（同上）
  - core_items: 重点核心item列表，每个单独一个子agent（性能/标准模式；经济模式可留空）
  - items_per_agent: 非核心item每个子agent负责几个（经济模式下适用于全部item）
  - judgment_items: 需要大量深度判断的item（按research-deep Step 3的判定条件生成，三种模式都要标）：派 `web-search-agent-deep`，标准模式下同时用强模型；其余item派 `web-search-agent`
  - agent_groups: 由以上各项生成的实际派发分组，每组 = 一个子agent，格式 `{agent: web-search-agent|web-search-agent-deep, model: strong|fast, items: [item名, ...]}`（`model` 写档位键，实际模型查 `execution.models`）；同组的agent类型与模型档都取组内最高需求；同主题/同来源的item尽量分到一组；按优先级排序（核心组在前）
  - output_dir: 结果输出目录（默认./results）

**fields.yaml**（字段定义）：
- 字段分类和定义
- 每个字段的name、description、detail_level
- detail_level分层：极简 → 简要 → 详细
- uncertain: 不确定字段列表（保留字段，deep阶段自动填充）

fields.yaml 必须用以下结构（校验脚本只接受这一种）：
```yaml
fields:
  基本信息:
    - {name: release_date, description: 发布时间, detail_level: 极简}
  技术特性:
    - {name: context_window, description: 上下文窗口, detail_level: 简要}
uncertain: []
```

### Step 5: 输出并确认
- 创建目录: `./{topic_slug}/`
- 保存: `outline.yaml` 和 `fields.yaml`
- 展示给用户（含 agent_groups：共几个子agent、每个负责哪些item、各用强/快哪一档及对应的实际模型），并用可选项确认

## 输出路径
```
{当前工作目录}/{topic_slug}/
  ├── outline.yaml    # items列表 + execution配置
  └── fields.yaml     # 字段定义
```

## 后续命令
- `/research-add-items` - 补充items
- `/research-add-fields` - 补充字段
- `/research-deep` - 开始深度调研
