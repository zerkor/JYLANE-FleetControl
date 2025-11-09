-- FleetControl - Initial Schema (Phase 1)
-- Target: MySQL 8.0+
-- Create database and use it
CREATE DATABASE IF NOT EXISTS fleetcontrol CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE fleetcontrol;

-- Safety: enforce strict SQL mode for constraints
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ----------------
-- Reference tables
-- ----------------

CREATE TABLE site (
  site_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  address VARCHAR(255),
  city VARCHAR(120),
  country VARCHAR(120) DEFAULT 'France',
  UNIQUE KEY uq_site_name (name)
) ENGINE=InnoDB;

CREATE TABLE category (
  category_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  description VARCHAR(255),
  UNIQUE KEY uq_category_name (name)
) ENGINE=InnoDB;

-- -------------
-- Core entities
-- -------------

CREATE TABLE vehicle (
  vehicle_id INT AUTO_INCREMENT PRIMARY KEY,
  vin VARCHAR(32) UNIQUE,
  registration_no VARCHAR(32) NOT NULL UNIQUE,
  category_id INT NOT NULL,
  site_id INT,
  purchase_date DATE,
  purchase_price DECIMAL(12,2),
  mileage_km INT DEFAULT 0 CHECK (mileage_km >= 0),
  status ENUM('ACTIVE','MAINTENANCE','RETIRED','SOLD') NOT NULL DEFAULT 'ACTIVE',
  disposal_date DATE,
  disposal_price DECIMAL(12,2),
  notes TEXT,
  CONSTRAINT fk_vehicle_category FOREIGN KEY (category_id) REFERENCES category(category_id),
  CONSTRAINT fk_vehicle_site FOREIGN KEY (site_id) REFERENCES site(site_id)
) ENGINE=InnoDB;

CREATE TABLE driver (
  driver_id INT AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(120) NOT NULL,
  last_name VARCHAR(120) NOT NULL,
  license_no VARCHAR(64) NOT NULL UNIQUE,
  license_class VARCHAR(32),
  phone VARCHAR(64),
  email VARCHAR(120),
  active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB;

-- Historique d'affectation véhicule-conducteur (certaines permanentes, d'autres temporaires)
CREATE TABLE vehicle_assignment (
  assignment_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  driver_id INT NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE,
  CONSTRAINT fk_va_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  CONSTRAINT fk_va_driver FOREIGN KEY (driver_id) REFERENCES driver(driver_id),
  INDEX ix_va_vehicle_dates (vehicle_id, start_date, end_date),
  INDEX ix_va_driver_dates (driver_id, start_date, end_date),
  CHECK (end_date IS NULL OR end_date >= start_date)
) ENGINE=InnoDB;

-- Missions planifiées (raison d'un déplacement)
CREATE TABLE mission (
  mission_id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(64) NOT NULL UNIQUE,
  name VARCHAR(160) NOT NULL,
  description TEXT,
  customer VARCHAR(160),
  planned_date DATE,
  expected_distance_km DECIMAL(10,2) CHECK (expected_distance_km IS NULL OR expected_distance_km >= 0),
  expected_cost DECIMAL(12,2) CHECK (expected_cost IS NULL OR expected_cost >= 0)
) ENGINE=InnoDB;

-- Trajets (exécution réelle d'un déplacement)
CREATE TABLE trip (
  trip_id INT AUTO_INCREMENT PRIMARY KEY,
  mission_id INT,
  vehicle_id INT NOT NULL,
  driver_id INT NOT NULL,
  start_ts DATETIME NOT NULL,
  end_ts DATETIME,
  start_odometer INT,
  end_odometer INT,
  distance_km DECIMAL(10,2) CHECK (distance_km IS NULL OR distance_km >= 0),
  fuel_used_l DECIMAL(10,2) CHECK (fuel_used_l IS NULL OR fuel_used_l >= 0),
  tolls_cost DECIMAL(12,2) DEFAULT 0 CHECK (tolls_cost >= 0),
  other_cost DECIMAL(12,2) DEFAULT 0 CHECK (other_cost >= 0),
  total_cost DECIMAL(12,2) GENERATED ALWAYS AS (COALESCE(tolls_cost,0)+COALESCE(other_cost,0)) STORED,
  status ENUM('PLANNED','IN_PROGRESS','COMPLETED','CANCELLED','INTERRUPTED') NOT NULL DEFAULT 'PLANNED',
  interruption_reason VARCHAR(255),
  CONSTRAINT fk_trip_mission FOREIGN KEY (mission_id) REFERENCES mission(mission_id),
  CONSTRAINT fk_trip_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  CONSTRAINT fk_trip_driver FOREIGN KEY (driver_id) REFERENCES driver(driver_id),
  INDEX ix_trip_vehicle_time (vehicle_id, start_ts),
  INDEX ix_trip_driver_time (driver_id, start_ts),
  CHECK (end_ts IS NULL OR end_ts >= start_ts),
  CHECK (end_odometer IS NULL OR start_odometer IS NULL OR end_odometer >= start_odometer)
) ENGINE=InnoDB;

-- Fournisseurs / ateliers de maintenance
CREATE TABLE maintenance_provider (
  provider_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(160) NOT NULL,
  type ENUM('INTERNAL','EXTERNAL') NOT NULL DEFAULT 'EXTERNAL',
  siret VARCHAR(32),
  contact_phone VARCHAR(64),
  contact_email VARCHAR(160),
  UNIQUE KEY uq_provider_name (name)
) ENGINE=InnoDB;

-- Techniciens (internes/externe rattachés à un provider)
CREATE TABLE technician (
  technician_id INT AUTO_INCREMENT PRIMARY KEY,
  provider_id INT NOT NULL,
  first_name VARCHAR(120) NOT NULL,
  last_name VARCHAR(120) NOT NULL,
  internal_flag BOOLEAN NOT NULL DEFAULT FALSE,
  phone VARCHAR(64),
  email VARCHAR(160),
  skills TEXT,
  CONSTRAINT fk_technician_provider FOREIGN KEY (provider_id) REFERENCES maintenance_provider(provider_id),
  INDEX ix_tech_provider (provider_id)
) ENGINE=InnoDB;

-- Typologie d'intervention
CREATE TABLE intervention_type (
  type_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- Interventions/entretiens
CREATE TABLE intervention (
  intervention_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  type_id INT NOT NULL,
  provider_id INT NOT NULL,
  technician_id INT,
  intervention_date DATE NOT NULL,
  description TEXT,
  odo_km INT,
  cost_parts DECIMAL(12,2) DEFAULT 0 CHECK (cost_parts >= 0),
  cost_labor DECIMAL(12,2) DEFAULT 0 CHECK (cost_labor >= 0),
  total_cost DECIMAL(12,2) GENERATED ALWAYS AS (COALESCE(cost_parts,0)+COALESCE(cost_labor,0)) STORED,
  related_trip_id INT,
  CONSTRAINT fk_int_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  CONSTRAINT fk_int_type FOREIGN KEY (type_id) REFERENCES intervention_type(type_id),
  CONSTRAINT fk_int_provider FOREIGN KEY (provider_id) REFERENCES maintenance_provider(provider_id),
  CONSTRAINT fk_int_technician FOREIGN KEY (technician_id) REFERENCES technician(technician_id),
  CONSTRAINT fk_int_trip FOREIGN KEY (related_trip_id) REFERENCES trip(trip_id),
  INDEX ix_int_vehicle_date (vehicle_id, intervention_date)
) ENGINE=InnoDB;

-- Pièces détachées (catalogue)
CREATE TABLE part (
  part_id INT AUTO_INCREMENT PRIMARY KEY,
  sku VARCHAR(64) NOT NULL UNIQUE,
  name VARCHAR(160) NOT NULL,
  unit VARCHAR(32) NOT NULL DEFAULT 'unit',
  min_stock INT DEFAULT 0 CHECK (min_stock >= 0)
) ENGINE=InnoDB;

-- Stock de pièces par site
CREATE TABLE part_stock (
  part_stock_id INT AUTO_INCREMENT PRIMARY KEY,
  site_id INT NOT NULL,
  part_id INT NOT NULL,
  quantity INT NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  CONSTRAINT fk_ps_site FOREIGN KEY (site_id) REFERENCES site(site_id),
  CONSTRAINT fk_ps_part FOREIGN KEY (part_id) REFERENCES part(part_id),
  UNIQUE KEY uq_site_part (site_id, part_id)
) ENGINE=InnoDB;

-- Mouvements de stock (entrées/sorties/ajustements)
CREATE TABLE part_movement (
  movement_id INT AUTO_INCREMENT PRIMARY KEY,
  site_id INT NOT NULL,
  part_id INT NOT NULL,
  movement_type ENUM('IN','OUT','ADJUST') NOT NULL,
  quantity INT NOT NULL CHECK (quantity > 0),
  movement_date DATETIME NOT NULL,
  reference VARCHAR(160),
  intervention_id INT,
  CONSTRAINT fk_pm_site FOREIGN KEY (site_id) REFERENCES site(site_id),
  CONSTRAINT fk_pm_part FOREIGN KEY (part_id) REFERENCES part(part_id),
  CONSTRAINT fk_pm_intervention FOREIGN KEY (intervention_id) REFERENCES intervention(intervention_id),
  INDEX ix_pm_date (movement_date)
) ENGINE=InnoDB;

-- Pièces utilisées lors d'une intervention
CREATE TABLE intervention_part (
  intervention_id INT NOT NULL,
  part_id INT NOT NULL,
  quantity INT NOT NULL CHECK (quantity > 0),
  unit_cost DECIMAL(12,2) NOT NULL CHECK (unit_cost >= 0),
  PRIMARY KEY (intervention_id, part_id),
  CONSTRAINT fk_ip_intervention FOREIGN KEY (intervention_id) REFERENCES intervention(intervention_id),
  CONSTRAINT fk_ip_part FOREIGN KEY (part_id) REFERENCES part(part_id)
) ENGINE=InnoDB;

-- Assurances véhicules
CREATE TABLE insurance_policy (
  policy_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  insurer VARCHAR(160) NOT NULL,
  policy_no VARCHAR(64) NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  coverage TEXT,
  premium_amount DECIMAL(12,2) NOT NULL CHECK (premium_amount >= 0),
  CONSTRAINT fk_policy_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  UNIQUE KEY uq_vehicle_policy (vehicle_id, policy_no, start_date)
) ENGINE=InnoDB;

-- Contrôles techniques
CREATE TABLE technical_inspection (
  inspection_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  inspection_date DATE NOT NULL,
  result ENUM('OK','MINOR','MAJOR','FAIL') NOT NULL,
  next_due_date DATE,
  center VARCHAR(160),
  cost DECIMAL(12,2) CHECK (cost IS NULL OR cost >= 0),
  remarks TEXT,
  CONSTRAINT fk_ti_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicle(vehicle_id),
  INDEX ix_ti_vehicle_date (vehicle_id, inspection_date)
) ENGINE=InnoDB;

-- Initial seeds for reference tables
INSERT INTO intervention_type (name) VALUES ('Preventive'), ('Corrective'), ('Inspection');
