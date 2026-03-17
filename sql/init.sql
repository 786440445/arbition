PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS chains (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    key TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    chain_id INTEGER,
    native_symbol TEXT NOT NULL,
    is_enabled INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS tokens (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    chain_id INTEGER NOT NULL,
    symbol TEXT NOT NULL,
    name TEXT,
    address TEXT NOT NULL,
    decimals INTEGER NOT NULL,
    risk_level TEXT NOT NULL DEFAULT 'medium',
    is_base_token INTEGER NOT NULL DEFAULT 0,
    is_enabled INTEGER NOT NULL DEFAULT 1,
    metadata_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (chain_id) REFERENCES chains(id),
    UNIQUE (chain_id, address)
);

CREATE INDEX IF NOT EXISTS idx_tokens_chain_symbol
    ON tokens(chain_id, symbol);

CREATE TABLE IF NOT EXISTS dexes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    chain_id INTEGER NOT NULL,
    key TEXT NOT NULL,
    name TEXT NOT NULL,
    dex_type TEXT NOT NULL,
    router_address TEXT,
    factory_address TEXT,
    is_enabled INTEGER NOT NULL DEFAULT 1,
    metadata_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (chain_id) REFERENCES chains(id),
    UNIQUE (chain_id, key)
);

CREATE INDEX IF NOT EXISTS idx_dexes_chain_key
    ON dexes(chain_id, key);

CREATE TABLE IF NOT EXISTS pools (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    dex_id INTEGER NOT NULL,
    address TEXT NOT NULL UNIQUE,
    pool_type TEXT NOT NULL,
    token0_id INTEGER NOT NULL,
    token1_id INTEGER NOT NULL,
    fee_bps INTEGER NOT NULL,
    tick_spacing INTEGER,
    is_enabled INTEGER NOT NULL DEFAULT 1,
    metadata_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (dex_id) REFERENCES dexes(id),
    FOREIGN KEY (token0_id) REFERENCES tokens(id),
    FOREIGN KEY (token1_id) REFERENCES tokens(id)
);

CREATE INDEX IF NOT EXISTS idx_pools_dex_tokens
    ON pools(dex_id, token0_id, token1_id);

CREATE TABLE IF NOT EXISTS pool_snapshots (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    pool_id INTEGER NOT NULL,
    block_number INTEGER NOT NULL,
    block_time TEXT NOT NULL,
    state_json TEXT,
    mid_price REAL,
    liquidity_usd REAL,
    reserve0 TEXT,
    reserve1 TEXT,
    is_stale INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (pool_id) REFERENCES pools(id),
    UNIQUE (pool_id, block_number)
);

CREATE INDEX IF NOT EXISTS idx_pool_snapshots_pool_block
    ON pool_snapshots(pool_id, block_number DESC);

CREATE TABLE IF NOT EXISTS routes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    chain_id INTEGER NOT NULL,
    route_key TEXT NOT NULL,
    route_type TEXT NOT NULL,
    base_token_id INTEGER NOT NULL,
    quote_token_id INTEGER NOT NULL,
    path_json TEXT NOT NULL,
    is_enabled INTEGER NOT NULL DEFAULT 1,
    metadata_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (chain_id) REFERENCES chains(id),
    FOREIGN KEY (base_token_id) REFERENCES tokens(id),
    FOREIGN KEY (quote_token_id) REFERENCES tokens(id),
    UNIQUE (chain_id, route_key)
);

CREATE INDEX IF NOT EXISTS idx_routes_chain_key
    ON routes(chain_id, route_key);

CREATE TABLE IF NOT EXISTS opportunities (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    chain_id INTEGER NOT NULL,
    block_number INTEGER NOT NULL,
    block_time TEXT NOT NULL,
    pair_key TEXT NOT NULL,
    amount_in_usd REAL NOT NULL,
    buy_route_id INTEGER NOT NULL,
    sell_route_id INTEGER NOT NULL,
    gross_pnl_usd REAL NOT NULL,
    fee_cost_usd REAL NOT NULL,
    gas_cost_usd REAL NOT NULL,
    slippage_buffer_usd REAL NOT NULL,
    failure_buffer_usd REAL NOT NULL,
    net_pnl_usd REAL NOT NULL,
    net_pnl_bps REAL NOT NULL,
    confidence_score INTEGER NOT NULL,
    duration_blocks INTEGER,
    ttl_blocks INTEGER,
    status TEXT NOT NULL DEFAULT 'candidate',
    detail_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (chain_id) REFERENCES chains(id),
    FOREIGN KEY (buy_route_id) REFERENCES routes(id),
    FOREIGN KEY (sell_route_id) REFERENCES routes(id)
);

CREATE INDEX IF NOT EXISTS idx_opportunities_chain_block
    ON opportunities(chain_id, block_number DESC);

CREATE INDEX IF NOT EXISTS idx_opportunities_pair_created
    ON opportunities(pair_key, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_opportunities_confidence
    ON opportunities(confidence_score DESC);

CREATE TABLE IF NOT EXISTS opportunity_legs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    opportunity_id INTEGER NOT NULL,
    leg_role TEXT NOT NULL,
    hop_index INTEGER NOT NULL,
    route_id INTEGER NOT NULL,
    pool_id INTEGER NOT NULL,
    token_in_id INTEGER NOT NULL,
    token_out_id INTEGER NOT NULL,
    amount_in TEXT NOT NULL,
    amount_out TEXT NOT NULL,
    fee_amount TEXT,
    price_impact_bps REAL,
    metadata_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (opportunity_id) REFERENCES opportunities(id) ON DELETE CASCADE,
    FOREIGN KEY (route_id) REFERENCES routes(id),
    FOREIGN KEY (pool_id) REFERENCES pools(id),
    FOREIGN KEY (token_in_id) REFERENCES tokens(id),
    FOREIGN KEY (token_out_id) REFERENCES tokens(id)
);

CREATE INDEX IF NOT EXISTS idx_opportunity_legs_opp
    ON opportunity_legs(opportunity_id, leg_role, hop_index);

CREATE TABLE IF NOT EXISTS alerts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    opportunity_id INTEGER NOT NULL,
    channel TEXT NOT NULL,
    channel_target TEXT,
    alert_level TEXT NOT NULL,
    message_text TEXT NOT NULL,
    delivery_status TEXT NOT NULL DEFAULT 'pending',
    error_message TEXT,
    sent_at TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (opportunity_id) REFERENCES opportunities(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alerts_opportunity_sent
    ON alerts(opportunity_id, sent_at DESC);

CREATE TABLE IF NOT EXISTS service_runs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    service_name TEXT NOT NULL,
    run_key TEXT NOT NULL,
    health_status TEXT NOT NULL DEFAULT 'running',
    started_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ended_at TEXT,
    notes TEXT,
    metadata_json TEXT,
    UNIQUE (service_name, run_key)
);

CREATE TABLE IF NOT EXISTS service_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    service_run_id INTEGER NOT NULL,
    event_type TEXT NOT NULL,
    severity TEXT NOT NULL,
    message TEXT NOT NULL,
    payload_json TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (service_run_id) REFERENCES service_runs(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_service_events_run_created
    ON service_events(service_run_id, created_at DESC);
