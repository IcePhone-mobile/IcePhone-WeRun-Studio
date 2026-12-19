CREATE TABLE collab_project (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    title VARCHAR(100) NOT NULL,
    goal TEXT NOT NULL,
    deliverable TEXT NOT NULL,
    due_at DATETIME NOT NULL,
    scope VARCHAR(20) NOT NULL,
    created_by VARCHAR(36) NOT NULL,
    closed BOOLEAN NOT NULL DEFAULT FALSE,
    closed_at DATETIME NULL,
    closed_by VARCHAR(36) NULL,
    client_request_id VARCHAR(64) NULL,
    version INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL,
    updated_at DATETIME NOT NULL,
    CONSTRAINT uk_collab_project_request UNIQUE (created_by, client_request_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_project_scope ON collab_project(scope);
CREATE INDEX idx_collab_project_due ON collab_project(due_at);

CREATE TABLE collab_project_member (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    project_id VARCHAR(36) NOT NULL,
    user_id VARCHAR(36) NOT NULL,
    added_by VARCHAR(36) NOT NULL,
    created_at DATETIME NOT NULL,
    CONSTRAINT uk_collab_project_member UNIQUE (project_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_project_member_user ON collab_project_member(user_id);

CREATE TABLE collab_task (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    project_id VARCHAR(36) NULL,
    scope VARCHAR(20) NOT NULL,
    title VARCHAR(100) NOT NULL,
    goal TEXT NOT NULL,
    deliverable TEXT NOT NULL,
    due_at DATETIME NOT NULL,
    assignment_mode VARCHAR(20) NOT NULL,
    assignee_id VARCHAR(36) NULL,
    required_for_close BOOLEAN NOT NULL DEFAULT TRUE,
    status VARCHAR(20) NOT NULL,
    created_by VARCHAR(36) NOT NULL,
    completed_at DATETIME NULL,
    canceled_at DATETIME NULL,
    canceled_by VARCHAR(36) NULL,
    cancel_reason TEXT NULL,
    client_request_id VARCHAR(64) NULL,
    version INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL,
    updated_at DATETIME NOT NULL,
    CONSTRAINT uk_collab_task_request UNIQUE (created_by, client_request_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_task_project ON collab_task(project_id);
CREATE INDEX idx_collab_task_assignee ON collab_task(assignee_id);
CREATE INDEX idx_collab_task_scope_due ON collab_task(scope, due_at);

CREATE TABLE collab_task_submission (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    task_id VARCHAR(36) NOT NULL,
    round_no INT NOT NULL,
    submitter_id VARCHAR(36) NOT NULL,
    result_summary TEXT NULL,
    result_link TEXT NULL,
    status VARCHAR(20) NOT NULL,
    submitted_at DATETIME NOT NULL,
    reviewer_id VARCHAR(36) NULL,
    review_comment TEXT NULL,
    reviewed_at DATETIME NULL,
    completed_at DATETIME NULL,
    CONSTRAINT uk_collab_submission_round UNIQUE (task_id, round_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_submission_task ON collab_task_submission(task_id);

CREATE TABLE collab_task_claim (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    task_id VARCHAR(36) NOT NULL,
    applicant_id VARCHAR(36) NOT NULL,
    status VARCHAR(20) NOT NULL,
    statement TEXT NULL,
    applied_at DATETIME NOT NULL,
    decided_by VARCHAR(36) NULL,
    decided_at DATETIME NULL,
    decision_reason TEXT NULL,
    CONSTRAINT uk_collab_claim_applicant UNIQUE (task_id, applicant_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_claim_task_status ON collab_task_claim(task_id, status);

CREATE TABLE collab_task_event (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    task_id VARCHAR(36) NULL,
    project_id VARCHAR(36) NULL,
    event_type VARCHAR(50) NOT NULL,
    actor_id VARCHAR(36) NOT NULL,
    from_status VARCHAR(20) NULL,
    to_status VARCHAR(20) NULL,
    from_value VARCHAR(1000) NULL,
    to_value VARCHAR(1000) NULL,
    reason TEXT NULL,
    created_at DATETIME NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_collab_event_task ON collab_task_event(task_id, created_at);
CREATE INDEX idx_collab_event_project ON collab_task_event(project_id, created_at);
