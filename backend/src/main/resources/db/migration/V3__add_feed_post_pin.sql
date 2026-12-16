ALTER TABLE feed_post ADD COLUMN is_pinned TINYINT NOT NULL DEFAULT 0;
ALTER TABLE feed_post ADD COLUMN pin_time DATETIME NULL;
ALTER TABLE feed_post ADD COLUMN pinned_by VARCHAR(36) NULL;

CREATE INDEX idx_feed_post_pin ON feed_post(is_pinned, pin_time, create_time);

CREATE TABLE feed_pin_guard (
    id INT NOT NULL PRIMARY KEY
);

INSERT INTO feed_pin_guard (id) VALUES (1);