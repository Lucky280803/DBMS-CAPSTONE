-- Run once on an existing smart_office_project3 database.
USE smart_office_project3;

CREATE TABLE IF NOT EXISTS auth_user (
  employee_id INT PRIMARY KEY,
  password_hash VARCHAR(255) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_auth_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Reconcile seeded access history with the booking lifecycle.
UPDATE booking b
SET booking_status='COMPLETED'
WHERE b.booking_status='CONFIRMED'
  AND EXISTS (SELECT 1 FROM access_log a WHERE a.booking_id=b.booking_id AND a.event_type='CHECK_OUT');
