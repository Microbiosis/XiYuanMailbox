# Triage Labels

> 最后核对：2026-12-12（依据：`gh api repos/Microbiosis/XiYuanMailbox/labels` 实测结果；映射表本身未改动）

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Label in mattpocock/skills | Label in our tracker | Meaning                                  |
| -------------------------- | -------------------- | ---------------------------------------- |
| `needs-triage`             | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`               | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent`          | `ready-for-XiYuan`   | Fully specified, ready for an AFK agent  |
| `ready-for-human`          | `ready-for-mingwei`  | Requires human implementation            |
| `wontfix`                  | `wontfix`            | Will not be actioned                     |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

> **需复核**（核对 2026-12-12）：上表中除 `wontfix` 外，其余 4 个标签（`needs-triage` / `needs-info` / `ready-for-XiYuan` / `ready-for-mingwei`）**尚未在本仓库的 Issues 标签集中创建**。实测 `gh api repos/Microbiosis/XiYuanMailbox/labels` 返回的 9 个标签全是 GitHub 默认标签集：`bug`、`documentation`、`duplicate`、`enhancement`、`good first issue`、`help wanted`、`invalid`、`question`、`wontfix`。在补建之前，`gh issue edit --add-label` 对这 4 个标签会失败——需先创建标签，或临时改用现有标签。上表保留为**目标映射**（非当前可用标签）。
