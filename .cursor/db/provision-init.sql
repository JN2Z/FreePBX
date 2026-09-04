-- Local development schema for the provisioning endpoint (index.php).
-- Derived from the columns referenced by index.php. This is a dev-only
-- schema so the unmodified provisioning endpoint can run end-to-end.

CREATE DATABASE IF NOT EXISTS provision
  CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;

-- App connects as sysop@172.16.0.218 (aliased to loopback in dev).
CREATE USER IF NOT EXISTS 'sysop'@'%' IDENTIFIED BY 'Px9-757!';
GRANT ALL PRIVILEGES ON provision.* TO 'sysop'@'%';
FLUSH PRIVILEGES;

USE provision;

CREATE TABLE IF NOT EXISTS provision (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  Prov_user     VARCHAR(64)  NOT NULL,
  Prov_Password VARCHAR(128) NOT NULL,
  Status        VARCHAR(16)  NOT NULL DEFAULT 'OK',
  Extension     VARCHAR(16)  NOT NULL,
  Password      VARCHAR(128) NOT NULL,
  MacAddress    VARCHAR(32)  DEFAULT '',
  DisplayName   VARCHAR(64)  DEFAULT '',
  ServerIP      VARCHAR(64)  DEFAULT '',
  LANIP         VARCHAR(64)  DEFAULT '',
  HostName      VARCHAR(64)  DEFAULT '',
  RequestIP     VARCHAR(64)  DEFAULT '',
  LastProv      DATETIME     NULL,
  UNIQUE KEY uq_prov_user (Prov_user)
);

-- Seed one active provisioning account for demos/tests.
-- ServerIP points at localhost so the concurrent-session check fails fast
-- (no external provisioning server in dev) and is skipped.
INSERT INTO provision
  (Prov_user, Prov_Password, Status, Extension, Password, DisplayName, ServerIP)
VALUES
  ('testphone', 'testsecret', 'OK', '1001', 'ext1001pass', 'Test Phone 1001', '127.0.0.1')
ON DUPLICATE KEY UPDATE
  Prov_Password = VALUES(Prov_Password),
  Status        = VALUES(Status),
  Extension     = VALUES(Extension),
  Password      = VALUES(Password),
  DisplayName   = VALUES(DisplayName),
  ServerIP      = VALUES(ServerIP);
