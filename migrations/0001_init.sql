-- ARBO initial schema (exact parity with Monita v1.3.0 migrations 0001..0053)
-- 40 tables, 26 indexes, 2 triggers. Ordered so parent tables precede children.

-- ---------------------------------------------------------------------------
-- System & Accounts
-- ---------------------------------------------------------------------------

CREATE TABLE settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT,
    role TEXT NOT NULL CHECK (role IN ('super_admin', 'tl', 'supervisor')),
    disabled_at INTEGER,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    updated_at INTEGER NOT NULL DEFAULT (unixepoch()),
    totp_secret TEXT,
    totp_pending TEXT,
    totp_step INTEGER,
    avatar_at INTEGER,
    totp_pending_expires_at INTEGER
);

CREATE TABLE invites (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    expires_at INTEGER NOT NULL,
    used_at INTEGER,
    created_at INTEGER NOT NULL DEFAULT (unixepoch())
);

CREATE TABLE sessions (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    expires_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL DEFAULT (unixepoch())
);

CREATE TABLE recovery_codes (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    code_hash TEXT NOT NULL UNIQUE,
    used_at INTEGER
);

CREATE TABLE sign_in_challenges (
    token_hash TEXT PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL,
    attempts INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE user_avatars (
    user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    mime TEXT NOT NULL CHECK (mime IN ('image/png', 'image/webp')),
    data BLOB NOT NULL
);

-- ---------------------------------------------------------------------------
-- Projects & Settings
-- ---------------------------------------------------------------------------

CREATE TABLE projects (
    id INTEGER PRIMARY KEY,
    owner_id INTEGER NOT NULL REFERENCES users(id),
    name TEXT NOT NULL,
    slug TEXT NOT NULL UNIQUE,
    ip_allowlist TEXT,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    updated_at INTEGER NOT NULL DEFAULT (unixepoch()),
    description TEXT,
    icon_at INTEGER,
    show_known_issues INTEGER NOT NULL DEFAULT 1 CHECK (show_known_issues IN (0, 1)),
    show_report INTEGER NOT NULL DEFAULT 1 CHECK (show_report IN (0, 1)),
    show_incidents INTEGER NOT NULL DEFAULT 1 CHECK (show_incidents IN (0, 1)),
    homepage_url TEXT,
    show_changelog INTEGER NOT NULL DEFAULT 0 CHECK (show_changelog IN (0, 1)),
    offer_indonesian INTEGER NOT NULL DEFAULT 0 CHECK (offer_indonesian IN (0, 1))
);

CREATE TABLE project_icons (
    project_id INTEGER PRIMARY KEY REFERENCES projects(id) ON DELETE CASCADE,
    mime TEXT NOT NULL CHECK (mime IN ('image/png', 'image/webp')),
    data BLOB NOT NULL
);

CREATE TABLE project_pins (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    pinned_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, project_id)
);

CREATE TABLE api_keys (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    key_hash TEXT NOT NULL UNIQUE,
    key_prefix TEXT NOT NULL,
    last_used_at INTEGER,
    revoked_at INTEGER,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    scope TEXT NOT NULL DEFAULT 'ref_ids' CHECK (scope IN ('ref_ids', 'read', 'write'))
);

CREATE TABLE project_secrets (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    value TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    UNIQUE (project_id, name)
);

CREATE TABLE changelog_entries (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    version TEXT NOT NULL,
    released_on TEXT NOT NULL,
    title TEXT NOT NULL,
    sections TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    UNIQUE (project_id, version)
);

-- ---------------------------------------------------------------------------
-- Checks, Locations & Slots
-- ---------------------------------------------------------------------------

CREATE TABLE locations (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    token_hash TEXT NOT NULL UNIQUE,
    token_prefix TEXT NOT NULL,
    last_seen_at INTEGER,
    created_at INTEGER NOT NULL
);

CREATE TABLE monitors (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    url TEXT NOT NULL,
    interval_s INTEGER NOT NULL DEFAULT 60 CHECK (interval_s IN (30, 60, 180, 300)),
    timeout_ms INTEGER NOT NULL DEFAULT 10000 CHECK (timeout_ms BETWEEN 1000 AND 30000),
    expected_status TEXT NOT NULL DEFAULT '2xx',
    keyword TEXT,
    skip_tls_verify INTEGER NOT NULL DEFAULT 0 CHECK (skip_tls_verify IN (0, 1)),
    severity TEXT NOT NULL DEFAULT 'warning' CHECK (severity IN ('critical', 'warning')),
    is_public INTEGER NOT NULL DEFAULT 0 CHECK (is_public IN (0, 1)),
    next_check_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    updated_at INTEGER NOT NULL DEFAULT (unixepoch()),
    alert INTEGER NOT NULL DEFAULT 1 CHECK (alert IN (0, 1)),
    auto_incident INTEGER NOT NULL DEFAULT 1 CHECK (auto_incident IN (0, 1)),
    method TEXT NOT NULL DEFAULT 'GET' CHECK (method IN ('GET', 'HEAD', 'POST', 'PUT')),
    headers TEXT,
    body TEXT,
    fails_to_open INTEGER NOT NULL DEFAULT 2 CHECK (fails_to_open BETWEEN 1 AND 99),
    auth_kind TEXT NOT NULL DEFAULT 'none' CHECK (auth_kind IN ('none', 'bearer', 'basic', 'header')),
    auth_secret_id INTEGER REFERENCES project_secrets(id) ON DELETE SET NULL,
    auth_user TEXT,
    auth_header TEXT,
    kind TEXT NOT NULL DEFAULT 'http' CHECK (kind IN ('http', 'tcp', 'dns', 'ping')),
    expected_address TEXT,
    cert_warn_days INTEGER CHECK (cert_warn_days IN (7, 14, 30)),
    cert_expires_at INTEGER,
    cert_warned_for INTEGER,
    quorum INTEGER NOT NULL DEFAULT 1 CHECK (quorum BETWEEN 1 AND 11),
    paused_at INTEGER
);

CREATE TABLE monitor_locations (
    monitor_id INTEGER NOT NULL REFERENCES monitors(id) ON DELETE CASCADE,
    location_id INTEGER NOT NULL REFERENCES locations(id) ON DELETE CASCADE,
    next_check_at INTEGER NOT NULL,
    claimed_at INTEGER,
    open_claims INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (monitor_id, location_id)
);

CREATE TABLE monitor_pins (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    monitor_id INTEGER NOT NULL REFERENCES monitors(id) ON DELETE CASCADE,
    pinned_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, monitor_id)
);

CREATE TABLE check_results (
    id INTEGER PRIMARY KEY,
    monitor_id INTEGER NOT NULL REFERENCES monitors(id) ON DELETE CASCADE,
    checked_at INTEGER NOT NULL,
    ok INTEGER NOT NULL CHECK (ok IN (0, 1)),
    status_code INTEGER,
    latency_ms INTEGER,
    error TEXT,
    location_id INTEGER REFERENCES locations(id) ON DELETE CASCADE,
    in_window INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE check_slots (
    monitor_id INTEGER NOT NULL REFERENCES monitors(id) ON DELETE CASCADE,
    slot INTEGER NOT NULL,
    total INTEGER NOT NULL,
    good INTEGER NOT NULL,
    timed INTEGER NOT NULL,
    ms_sum INTEGER NOT NULL,
    PRIMARY KEY (monitor_id, slot)
);

CREATE TABLE heartbeats (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    token TEXT NOT NULL UNIQUE,
    period_s INTEGER NOT NULL CHECK (period_s BETWEEN 60 AND 2592000),
    grace_s INTEGER NOT NULL CHECK (grace_s BETWEEN 0 AND 86400),
    severity TEXT NOT NULL DEFAULT 'warning' CHECK (severity IN ('critical', 'warning')),
    is_public INTEGER NOT NULL DEFAULT 0 CHECK (is_public IN (0, 1)),
    last_ping_at INTEGER,
    deadline_at INTEGER,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    updated_at INTEGER NOT NULL DEFAULT (unixepoch()),
    alert INTEGER NOT NULL DEFAULT 1 CHECK (alert IN (0, 1)),
    auto_incident INTEGER NOT NULL DEFAULT 1 CHECK (auto_incident IN (0, 1)),
    held_cause TEXT,
    paused_at INTEGER
);

CREATE TABLE heartbeat_pins (
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    heartbeat_id INTEGER NOT NULL REFERENCES heartbeats(id) ON DELETE CASCADE,
    pinned_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, heartbeat_id)
);

CREATE TABLE pings (
    id INTEGER PRIMARY KEY,
    heartbeat_id INTEGER NOT NULL REFERENCES heartbeats(id) ON DELETE CASCADE,
    received_at INTEGER NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('ok', 'fail')),
    source_ip TEXT,
    cause TEXT,
    in_window INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE ping_slots (
    heartbeat_id INTEGER NOT NULL REFERENCES heartbeats(id) ON DELETE CASCADE,
    slot INTEGER NOT NULL,
    total INTEGER NOT NULL,
    good INTEGER NOT NULL,
    PRIMARY KEY (heartbeat_id, slot)
);

CREATE TABLE daily_summaries (
    source_kind TEXT NOT NULL CHECK (source_kind IN ('monitor', 'heartbeat')),
    source_id INTEGER NOT NULL,
    day TEXT NOT NULL,
    checks_total INTEGER NOT NULL DEFAULT 0,
    checks_ok INTEGER NOT NULL DEFAULT 0,
    downtime_s INTEGER NOT NULL DEFAULT 0,
    avg_latency_ms INTEGER,
    PRIMARY KEY (source_kind, source_id, day)
);

-- ---------------------------------------------------------------------------
-- Incidents & Maintenance
-- ---------------------------------------------------------------------------

CREATE TABLE incidents (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    origin TEXT NOT NULL CHECK (origin IN ('auto', 'manual')),
    title TEXT NOT NULL,
    severity TEXT NOT NULL CHECK (severity IN ('critical', 'warning')),
    cause TEXT,
    started_at INTEGER NOT NULL,
    resolved_at INTEGER,
    created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    excluded TEXT CHECK (excluded IN ('planned', 'false_alarm')),
    excluded_at INTEGER,
    excluded_by TEXT
);

CREATE TABLE incident_items (
    incident_id INTEGER NOT NULL REFERENCES incidents(id) ON DELETE CASCADE,
    source_kind TEXT NOT NULL CHECK (source_kind IN ('monitor', 'heartbeat')),
    source_id INTEGER NOT NULL,
    PRIMARY KEY (incident_id, source_kind, source_id)
);

CREATE TABLE incident_sources (
    source_kind TEXT NOT NULL CHECK (source_kind IN ('monitor', 'heartbeat')),
    source_id INTEGER NOT NULL,
    fail_streak INTEGER NOT NULL DEFAULT 0,
    open_incident_id INTEGER REFERENCES incidents(id) ON DELETE SET NULL,
    down_since INTEGER,
    PRIMARY KEY (source_kind, source_id)
);

CREATE TABLE status_updates (
    id INTEGER PRIMARY KEY,
    incident_id INTEGER NOT NULL REFERENCES incidents(id) ON DELETE CASCADE,
    label TEXT NOT NULL CHECK (label IN ('investigating', 'identified', 'monitoring', 'resolved')),
    message TEXT NOT NULL,
    author_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    author_key TEXT
);

CREATE TABLE maintenance_windows (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT NOT NULL DEFAULT '',
    starts_at INTEGER NOT NULL,
    ends_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL,
    CHECK (ends_at >= starts_at)
);

CREATE TABLE maintenance_items (
    window_id INTEGER NOT NULL REFERENCES maintenance_windows(id) ON DELETE CASCADE,
    source_kind TEXT NOT NULL CHECK (source_kind IN ('monitor', 'heartbeat')),
    source_id INTEGER NOT NULL,
    PRIMARY KEY (window_id, source_kind, source_id)
);

-- ---------------------------------------------------------------------------
-- Notifications & Outbox
-- ---------------------------------------------------------------------------

CREATE TABLE outbox (
    id INTEGER PRIMARY KEY,
    channel TEXT NOT NULL CHECK (channel IN ('email', 'webhook', 'telegram')),
    recipient TEXT NOT NULL,
    subject TEXT,
    body TEXT NOT NULL,
    attempts INTEGER NOT NULL DEFAULT 0,
    next_attempt_at INTEGER NOT NULL,
    sent_at INTEGER,
    failed_at INTEGER,
    last_error TEXT,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    attachment BLOB,
    attachment_name TEXT
);

CREATE TABLE telegram_links (
    code_hash TEXT PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL,
    chat_id TEXT,
    chat_title TEXT
);

CREATE TABLE telegram_chats (
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    chat_id TEXT NOT NULL,
    title TEXT NOT NULL DEFAULT '',
    proved_at INTEGER NOT NULL DEFAULT (unixepoch()),
    PRIMARY KEY (project_id, chat_id)
);

CREATE TABLE alert_cards (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    kind TEXT NOT NULL CHECK (kind IN ('owner_email', 'email', 'json', 'discord', 'telegram', 'telegram_bot', 'ntfy', 'pagerduty')),
    name TEXT NOT NULL,
    critical INTEGER NOT NULL DEFAULT 0 CHECK (critical IN (0, 1)),
    warning INTEGER NOT NULL DEFAULT 0 CHECK (warning IN (0, 1)),
    new_tickets INTEGER NOT NULL DEFAULT 0 CHECK (new_tickets IN (0, 1)),
    ticket_moves INTEGER NOT NULL DEFAULT 0 CHECK (ticket_moves IN (0, 1)),
    digest INTEGER NOT NULL DEFAULT 0 CHECK (digest IN (0, 1)),
    enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
    emails TEXT NOT NULL DEFAULT '',
    url TEXT,
    key TEXT,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    CHECK (critical + warning + new_tickets + ticket_moves + digest >= 1),
    CHECK (critical + warning = 0 OR new_tickets + ticket_moves + digest = 0)
);

-- ---------------------------------------------------------------------------
-- Tickets & Images
-- ---------------------------------------------------------------------------

CREATE TABLE ref_ids (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    single_use INTEGER NOT NULL DEFAULT 0 CHECK (single_use IN (0, 1)),
    used_at INTEGER,
    revoked_at INTEGER,
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    tail TEXT
);

CREATE TABLE tickets (
    id INTEGER PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    number INTEGER NOT NULL,
    ref_id INTEGER REFERENCES ref_ids(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    public_title TEXT,
    description TEXT NOT NULL,
    page_url TEXT,
    stage TEXT NOT NULL DEFAULT 'triage' CHECK (stage IN ('triage', 'backlog', 'in_progress', 'done')),
    close_reason TEXT CHECK (close_reason IS NULL OR close_reason IN ('fixed', 'wont_fix', 'duplicate')),
    created_at INTEGER NOT NULL DEFAULT (unixepoch()),
    updated_at INTEGER NOT NULL DEFAULT (unixepoch()),
    created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    UNIQUE (project_id, number),
    CHECK ((stage = 'done') = (close_reason IS NOT NULL)),
    CHECK (ref_id IS NULL OR created_by IS NULL)
);

CREATE TABLE ticket_images (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    ticket_id INTEGER REFERENCES tickets(id) ON DELETE SET NULL,
    ref_id INTEGER REFERENCES ref_ids(id) ON DELETE SET NULL,
    key TEXT NOT NULL UNIQUE,
    place TEXT NOT NULL,
    mime TEXT NOT NULL CHECK (mime IN ('image/png', 'image/jpeg', 'image/webp')),
    width INTEGER NOT NULL,
    height INTEGER NOT NULL,
    created_at INTEGER NOT NULL
);

-- ---------------------------------------------------------------------------
-- Reports & Postmortems
-- ---------------------------------------------------------------------------

CREATE TABLE report_schedules (
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    cadence TEXT NOT NULL CHECK (cadence IN ('weekly', 'monthly')),
    enabled INTEGER NOT NULL DEFAULT 0 CHECK (enabled IN (0, 1)),
    emails TEXT NOT NULL DEFAULT '',
    last_sent TEXT,
    PRIMARY KEY (project_id, cadence)
);

CREATE TABLE postmortems (
    incident_id INTEGER PRIMARY KEY REFERENCES incidents(id) ON DELETE CASCADE,
    project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    state TEXT NOT NULL CHECK (state IN ('draft', 'published')),
    summary TEXT NOT NULL DEFAULT '',
    impact TEXT NOT NULL DEFAULT '',
    root_cause TEXT NOT NULL DEFAULT '',
    trigger_cause TEXT NOT NULL DEFAULT '',
    resolution TEXT NOT NULL DEFAULT '',
    detection TEXT NOT NULL DEFAULT '',
    action_items TEXT NOT NULL DEFAULT '',
    lessons TEXT NOT NULL DEFAULT '',
    updated_by TEXT NOT NULL,
    updated_at INTEGER NOT NULL,
    published_at INTEGER
);

CREATE TABLE postmortem_recipients (
    project_id INTEGER PRIMARY KEY REFERENCES projects(id) ON DELETE CASCADE,
    enabled INTEGER NOT NULL DEFAULT 0 CHECK (enabled IN (0, 1)),
    emails TEXT NOT NULL DEFAULT ''
);

-- ---------------------------------------------------------------------------
-- Indexes (26)
-- ---------------------------------------------------------------------------

CREATE INDEX check_results_monitor_at ON check_results (monitor_id, checked_at);
CREATE INDEX pings_heartbeat_at ON pings (heartbeat_id, received_at);
CREATE INDEX incidents_project_started ON incidents (project_id, started_at);
CREATE INDEX incident_items_source ON incident_items (source_kind, source_id);
CREATE INDEX status_updates_incident ON status_updates (incident_id, created_at);
CREATE INDEX heartbeats_deadline ON heartbeats (deadline_at);
CREATE INDEX check_results_checked_at ON check_results (checked_at);
CREATE INDEX pings_received_at ON pings (received_at);
CREATE INDEX tickets_project_stage ON tickets (project_id, stage);
CREATE INDEX tickets_ref_created ON tickets (ref_id, created_at);
CREATE INDEX changelog_entries_newest ON changelog_entries (project_id, released_on DESC, id DESC);
CREATE INDEX maintenance_windows_project ON maintenance_windows (project_id, ends_at);
CREATE INDEX maintenance_items_source ON maintenance_items (source_kind, source_id);
CREATE INDEX recovery_codes_user ON recovery_codes (user_id);
CREATE INDEX sign_in_challenges_expiry ON sign_in_challenges (expires_at);
CREATE INDEX monitors_next_check ON monitors (next_check_at);
CREATE INDEX monitor_locations_due ON monitor_locations (location_id, next_check_at);
CREATE INDEX check_results_place ON check_results (monitor_id, location_id, checked_at);
CREATE INDEX outbox_due ON outbox (sent_at, failed_at, next_attempt_at);
CREATE INDEX telegram_links_project ON telegram_links (project_id);
CREATE INDEX alert_cards_project ON alert_cards (project_id);
CREATE INDEX project_pins_project ON project_pins (project_id);
CREATE INDEX monitor_pins_monitor ON monitor_pins (monitor_id);
CREATE INDEX heartbeat_pins_heartbeat ON heartbeat_pins (heartbeat_id);
CREATE INDEX ticket_images_ticket ON ticket_images (ticket_id, created_at);
CREATE INDEX ticket_images_ref ON ticket_images (ref_id, created_at);

-- ---------------------------------------------------------------------------
-- Triggers (2)
-- ---------------------------------------------------------------------------

CREATE TRIGGER check_slots_add AFTER INSERT ON check_results WHEN NEW.location_id IS NULL
BEGIN
    INSERT OR IGNORE INTO check_slots (monitor_id, slot, total, good, timed, ms_sum)
    VALUES (NEW.monitor_id, NEW.checked_at / 900, 0, 0, 0, 0);
    UPDATE check_slots
    SET
        total = total + 1,
        good = good + (NEW.ok OR NEW.in_window),
        timed = timed + (NEW.latency_ms IS NOT NULL),
        ms_sum = ms_sum + coalesce(NEW.latency_ms, 0)
    WHERE monitor_id = NEW.monitor_id AND slot = NEW.checked_at / 900;
END;

CREATE TRIGGER ping_slots_add AFTER INSERT ON pings
BEGIN
    INSERT OR IGNORE INTO ping_slots (heartbeat_id, slot, total, good)
    VALUES (NEW.heartbeat_id, NEW.received_at / 900, 0, 0);
    UPDATE ping_slots
    SET
        total = total + 1,
        good = good + (NEW.kind = 'ok' OR NEW.in_window)
    WHERE heartbeat_id = NEW.heartbeat_id AND slot = NEW.received_at / 900;
END;
