# Arbition 数据库表结构说明

## 1. 设计目标

Arbition v1 使用数据库承载以下任务：

- 保存 Sonic 链上的 token、DEX、pool 静态元数据
- 保存池状态快照，支撑机会检测与历史回放
- 保存套利机会结果及告警记录
- 保存任务运行状态与健康信息

v1 默认以 SQLite 为主，后续可平滑迁移到 Postgres。`sql/init.sql` 采用 SQLite 语法编写，并尽量保持与 Postgres 兼容的字段语义。

## 2. 设计原则

- 一切监控对象可配置、可审计
- 快照表与结果表分离，便于回放
- 重要业务实体使用逻辑唯一键防止重复
- 通过状态字段与时间字段支持幂等更新
- 尽量将结构化字段单独拆列，扩展字段放入 `metadata_json`

## 3. 实体关系概览

核心关系如下：

- 一个 `chain` 可包含多个 `token`
- 一个 `dex` 归属于一个 `chain`
- 一个 `pool` 归属于一个 `dex`，并关联两个 `token`
- 一个 `pool_snapshot` 归属于一个 `pool`
- 一个 `route` 由一个或多个 `pool` 组成
- 一个 `opportunity` 关联一个买入 route 和一个卖出 route
- 一个 `alert` 关联一个 `opportunity`
- 一个 `service_run` 表示一次任务运行记录

## 4. 表定义说明

### 4.1 `chains`

用途：

- 保存链基础信息与运行期开关

关键字段：

- `key`：链唯一标识，例如 `sonic`
- `name`：显示名称
- `native_symbol`：原生 gas token 符号
- `is_enabled`：是否启用

### 4.2 `tokens`

用途：

- 保存 token 元数据与风控标签

关键字段：

- `chain_id`：所属链
- `symbol`：token 符号
- `address`：合约地址
- `decimals`：精度
- `risk_level`：风险等级，如 `low` / `medium` / `high`
- `is_base_token`：是否为基础报价资产

唯一约束：

- 同一链上的 `address` 唯一

### 4.3 `dexes`

用途：

- 保存 DEX 基础信息

关键字段：

- `chain_id`：所属链
- `key`：内部唯一名称，如 `shadow`
- `name`：显示名称
- `dex_type`：`cpmm` / `clmm` / `aggregated`

唯一约束：

- 同一链上的 `key` 唯一

### 4.4 `pools`

用途：

- 保存池元数据与启停状态

关键字段：

- `dex_id`：所属 DEX
- `address`：池地址
- `pool_type`：`cpmm` / `clmm`
- `token0_id`、`token1_id`：池中 token
- `fee_bps`：手续费，单位 bps
- `tick_spacing`：CLMM 池可选字段
- `metadata_json`：其他扩展字段

唯一约束：

- `address` 全局唯一

### 4.5 `pool_snapshots`

用途：

- 保存按区块记录的池状态快照

关键字段：

- `pool_id`
- `block_number`
- `block_time`
- `state_json`：完整状态快照
- `mid_price`
- `liquidity_usd`
- `reserve0`
- `reserve1`
- `is_stale`

唯一约束：

- 同一 `pool_id + block_number` 唯一

说明：

- `reserve0` / `reserve1` 主要服务 CPMM 池
- `state_json` 用于保存 CLMM 所需的复杂状态

### 4.6 `routes`

用途：

- 保存监控使用的路径定义

关键字段：

- `chain_id`
- `route_key`
- `route_type`：`single_pool` / `two_hop`
- `base_token_id`、`quote_token_id`
- `path_json`：路径内 pool 和 token 的有序描述
- `is_enabled`

唯一约束：

- 同链下 `route_key` 唯一

### 4.7 `opportunities`

用途：

- 保存候选套利机会的主记录

关键字段：

- `chain_id`
- `block_number`
- `pair_key`
- `amount_in_usd`
- `buy_route_id`
- `sell_route_id`
- `gross_pnl_usd`
- `fee_cost_usd`
- `gas_cost_usd`
- `slippage_buffer_usd`
- `failure_buffer_usd`
- `net_pnl_usd`
- `net_pnl_bps`
- `confidence_score`
- `status`

建议状态：

- `candidate`
- `alerted`
- `replayed`
- `discarded`

索引重点：

- `chain_id + block_number`
- `pair_key`
- `confidence_score`

### 4.8 `opportunity_legs`

用途：

- 保存单个机会的每一条腿或每一跳的明细，便于排查和回放

关键字段：

- `opportunity_id`
- `leg_role`：`buy` / `sell`
- `hop_index`
- `route_id`
- `pool_id`
- `token_in_id`
- `token_out_id`
- `amount_in`
- `amount_out`
- `fee_amount`
- `price_impact_bps`

### 4.9 `alerts`

用途：

- 保存告警发送记录

关键字段：

- `opportunity_id`
- `channel`
- `channel_target`
- `alert_level`
- `message_text`
- `delivery_status`
- `sent_at`

建议状态：

- `pending`
- `sent`
- `failed`
- `skipped`

### 4.10 `service_runs`

用途：

- 保存系统任务运行记录

关键字段：

- `service_name`
- `run_key`
- `started_at`
- `ended_at`
- `health_status`
- `notes`

示例服务：

- `collector`
- `detector`
- `alerter`
- `replay`

### 4.11 `service_events`

用途：

- 保存运行期的重要事件和异常

关键字段：

- `service_run_id`
- `event_type`
- `severity`
- `message`
- `payload_json`
- `created_at`

## 5. 索引策略

建议保留以下索引：

- `tokens(chain_id, symbol)`
- `tokens(address)`
- `dexes(chain_id, key)`
- `pools(dex_id, token0_id, token1_id)`
- `pool_snapshots(pool_id, block_number DESC)`
- `routes(chain_id, route_key)`
- `opportunities(chain_id, block_number DESC)`
- `opportunities(pair_key, created_at DESC)`
- `alerts(opportunity_id, sent_at DESC)`

## 6. 数据保留建议

v1 可采用以下策略：

- `pool_snapshots`：默认保留最近 30 天，后续按存储体量滚动清理
- `opportunities`：长期保留
- `alerts`：长期保留
- `service_events`：至少保留最近 14-30 天

## 7. 迁移建议

当 SQLite 不再满足需求时，可迁移到 Postgres。迁移时建议：

- 将 `metadata_json` / `state_json` / `path_json` / `payload_json` 升级为 `JSONB`
- 为高频查询字段增加组合索引
- 将 `pool_snapshots` 按日期或链做分区

## 8. 交付文件

- 初始化 DDL：`sql/init.sql`
- 本文档：`docs/database_schema.md`
