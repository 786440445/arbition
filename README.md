# Arbition

`Arbition` 是一个面向 Sonic 链的套利监控项目，v1 目标是先完成单链套利机会监控、机会落库、告警与回放验证，不直接自动执行交易。

当前已初始化的内容：

- `docs/sonic_v1_requirements.md`：Sonic 单链套利监控 v1 需求文档
- `docs/database_schema.md`：数据库表结构说明
- `sql/init.sql`：SQLite 初始化 DDL

建议后续开发顺序：

1. 先完成 Sonic 链接入与池状态读取
2. 再实现报价与模拟引擎
3. 最后接入告警、回放和简单看板
