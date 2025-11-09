-- FleetControl - Final Schema (Phase 2 with Anomalies)
-- Assumes initial schema has been applied.
USE fleetcontrol;

-- New reference for anomaly causes
CREATE TABLE IF NOT EXISTS anomaly_cause (
  cause_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(160) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- Core anomaly table
CREATE TABLE IF NOT EXISTS anomaly (
  anomaly_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  detected_on DATETIME NOT NULL,
  reported_by ENUM('DRIVER','TELEMATICS','TECHNICIAN','OTHER') NOT NULL DEFAULT 'DRIVER',
  title VARCHAR(160) NOT NULL,
  description TEXT,
  severity ENUM('LOW','MEDIUM','HIGH','CRITICAL') NOT NULL DEFAULT 'MEDIUM',
  status ENUM('OPEN','IN_PROGRESS','RESOLVED','CLOSED') NOT NULL DEFAULT 'OPEN',
  cause_id INT,
  estimated_impact DECIMAL(12,2) CHECK (estimated_impact IS NULL OR estimated_impact >= 0),
  confirmed_impact DECIMAL(12,2) CHECK (confirmed_impact IS NULL OR confirmed_impact >= 0),
  related_trip_id INT,
  CONSTRAINT fk_anom_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  CONSTRAINT fk_anom_cause FOREIGN KEY (cause_id) REFERENCES anomaly_cause(cause_id),
  CONSTRAINT fk_anom_trip FOREIGN KEY (related_trip_id) REFERENCES trip(trip_id),
  INDEX ix_anom_vehicle_date (vehicle_id, detected_on),
  INDEX ix_anom_status (status)
) ENGINE=InnoDB;

-- Junction to link anomalies to one or more interventions (diagnosis/repair)
CREATE TABLE IF NOT EXISTS anomaly_intervention (
  anomaly_id INT NOT NULL,
  intervention_id INT NOT NULL,
  PRIMARY KEY (anomaly_id, intervention_id),
  CONSTRAINT fk_ai_anom FOREIGN KEY (anomaly_id) REFERENCES anomaly(anomaly_id),
  CONSTRAINT fk_ai_intervention FOREIGN KEY (intervention_id) REFERENCES intervention(intervention_id)
) ENGINE=InnoDB;

-- Optional: seed common causes
INSERT IGNORE INTO anomaly_cause (name) VALUES
 ('Flat tire'),
 ('Battery failure'),
 ('Engine overheating'),
 ('Brake system issue'),
 ('Electrical fault'),
 ('Fuel system issue');

-- Compatibility: no destructive changes required; existing data remain valid.
-- Tip: You can populate anomaly records for trips with status 'INTERRUPTED' to ensure traceability.
