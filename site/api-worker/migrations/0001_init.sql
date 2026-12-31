CREATE TABLE IF NOT EXISTS audit_logs (
  audit_id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  endpoint TEXT NOT NULL,
  mode TEXT,
  repo TEXT,
  issue_or_pr INTEGER,
  status TEXT NOT NULL,
  request_json TEXT,
  response_json TEXT
);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created ON audit_logs(created_at);
CREATE INDEX IF NOT EXISTS idx_audit_logs_repo ON audit_logs(repo, created_at);

CREATE TABLE IF NOT EXISTS review_queue (
  review_id TEXT PRIMARY KEY,
  repo TEXT NOT NULL,
  pr_number INTEGER NOT NULL,
  issue_number INTEGER,
  head_sha TEXT NOT NULL,
  branch TEXT NOT NULL,
  pr_html_url TEXT NOT NULL,
  diff_url TEXT NOT NULL,
  status TEXT NOT NULL,
  fix_rounds INTEGER NOT NULL DEFAULT 0,
  ci_fail_count INTEGER NOT NULL DEFAULT 0,
  hermes_verdict TEXT,
  hermes_reason TEXT,
  owner_decision TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_review_queue_status ON review_queue(status, updated_at);
CREATE UNIQUE INDEX IF NOT EXISTS idx_review_queue_repo_pr ON review_queue(repo, pr_number);

CREATE TABLE IF NOT EXISTS escalations (
  escalation_id TEXT PRIMARY KEY,
  repo TEXT NOT NULL,
  issue_or_pr INTEGER NOT NULL,
  kind TEXT NOT NULL,
  summary TEXT NOT NULL,
  url TEXT NOT NULL,
  status TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_escalations_status ON escalations(status, created_at);
