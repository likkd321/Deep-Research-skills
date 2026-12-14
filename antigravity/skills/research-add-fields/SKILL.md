---
name: research-add-fields
description: 向 /research 生成的现有调研outline补充字段定义（fields.yaml），可由用户直接给出或派 web-search 子agent搜索该领域常用字段。用 /research-add-fields 触发。
---

# Research Add Fields - 补充调研字段（Antigravity 版）

## 触发方式
`/research-add-fields`

## 提问方式
需要用户确认或选择时，一律用**编号可选项**提问：有提问工具就用；没有就在对话里给每问 2–4 个互斥选项（推荐项放第一并标"（推荐）"，注明也可直接写其他答案），然后**停下等用户回复**。

## 执行流程

### Step 1: 自动定位Fields文件
在当前工作目录查找 `*/fields.yaml` 文件，自动读取现有fields定义。

### Step 2: 获取补充来源
用可选项让用户选择：
- **A. 用户直接输入**：用户提供字段名称和描述
- **B. Web Search搜索**：派 `web-search-agent` 子agent搜索该领域常用字段（模型用 outline 里 `execution.models.fast`；没有记录就先用可选项问用户用哪个模型，选项给法同 research Step 2）

### Step 3: 展示并确认
- 展示建议的新字段列表（编号）
- 让用户勾选需要添加的字段（可多选，回复编号即可）
- 用户指定字段分类和detail_level

### Step 4: 保存更新
将确认的字段追加到fields.yaml（保持 `fields: {<分类>: [{name, description, detail_level}]}` 结构，校验脚本只认这一种），保存文件。

## 输出
更新后的 `{topic}/fields.yaml` 文件（原地修改，需用户确认）
