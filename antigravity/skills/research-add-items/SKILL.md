---
name: research-add-items
description: 向 /research 生成的现有调研outline补充items（调研对象），可由用户直接给出或派 web-search 子agent搜索补充。用 /research-add-items 触发。
---

# Research Add Items - 补充调研对象（Antigravity 版）

## 触发方式
`/research-add-items`

## 提问方式
需要用户确认或选择时，一律用**编号可选项**提问：有提问工具就用；没有就在对话里给每问 2–4 个互斥选项（推荐项放第一并标"（推荐）"，注明也可直接写其他答案），然后**停下等用户回复**。

## 执行流程

### Step 1: 自动定位Outline
在当前工作目录查找 `*/outline.yaml` 文件，自动读取。

### Step 2: 获取补充来源
用一条消息同时问清：
- **A. 用户直接给**：需要补充哪些items？有具体名称吗？
- **B. 是否需要Web Search**：是否派 `web-search-agent` 子agent搜索更多items？（模型用 outline 里 `execution.models.fast`；没有记录就先用可选项问用户用哪个模型，选项给法同 research Step 2）

### Step 3: 合并更新
- 将新items追加到outline.yaml
- 新item按 outline 的 execution 规则（mode、core_items、items_per_agent、judgment_items）归入 `agent_groups`（新开组或并入同主题的未完成组）
- 展示给用户，并用可选项确认
- 避免重复
- 保存更新后的outline

## 输出
更新后的 `{topic}/outline.yaml` 文件（原地修改）
