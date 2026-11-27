-- ============================================================
-- SMART OFFICE SEAT & CO-WORKING SPACE ALLOCATION SYSTEM
-- Fresh Project 3 database script | MySQL 8.0+
-- Creates >200 meaningful sample records across normalized tables.
-- WARNING: drops ONLY smart_office_project3 if it already exists.
-- ============================================================

DROP DATABASE IF EXISTS smart_office_project3;
CREATE DATABASE smart_office_project3 CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE smart_office_project3;

-- 1. DEPARTMENT
CREATE TABLE department (
  department_id INT AUTO_INCREMENT PRIMARY KEY,
  department_name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- 2. EMPLOYEE
CREATE TABLE employee (
  employee_id INT AUTO_INCREMENT PRIMARY KEY,
  department_id INT NOT NULL,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(180) NOT NULL UNIQUE,
  role_name ENUM('employee','facility_manager','office_admin','security','management') NOT NULL DEFAULT 'employee',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_employee_department FOREIGN KEY (department_id) REFERENCES department(department_id)
) ENGINE=InnoDB;

-- Login credentials are separate from employee profile data. Roles remain
-- controlled by the employee record and cannot be selected during signup.
CREATE TABLE auth_user (
  employee_id INT PRIMARY KEY,
  password_hash VARCHAR(255) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_auth_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 3. OFFICE
CREATE TABLE office (
  office_id INT AUTO_INCREMENT PRIMARY KEY,
  office_name VARCHAR(120) NOT NULL,
  address VARCHAR(255) NOT NULL,
  city VARCHAR(80) NOT NULL,
  UNIQUE KEY uq_office_name_city (office_name, city)
) ENGINE=InnoDB;

-- 4. FLOOR
CREATE TABLE floor (
  floor_id INT AUTO_INCREMENT PRIMARY KEY,
  office_id INT NOT NULL,
  floor_number INT NOT NULL,
  floor_name VARCHAR(80),
  UNIQUE KEY uq_office_floor (office_id, floor_number),
  CONSTRAINT fk_floor_office FOREIGN KEY (office_id) REFERENCES office(office_id)
) ENGINE=InnoDB;

-- 5. ZONE
CREATE TABLE zone (
  zone_id INT AUTO_INCREMENT PRIMARY KEY,
  floor_id INT NOT NULL,
  zone_name VARCHAR(100) NOT NULL,
  zone_type ENUM('quiet','collaborative','private','meeting') NOT NULL,
  UNIQUE KEY uq_floor_zone (floor_id, zone_name),
  CONSTRAINT fk_zone_floor FOREIGN KEY (floor_id) REFERENCES floor(floor_id)
) ENGINE=InnoDB;

-- 6. WORKSPACE_RESOURCE (supertype)
CREATE TABLE workspace_resource (
  resource_id INT AUTO_INCREMENT PRIMARY KEY,
  zone_id INT NOT NULL,
  resource_code VARCHAR(30) NOT NULL,
  resource_type ENUM('DESK','ROOM') NOT NULL,
  capacity INT NOT NULL DEFAULT 1,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  UNIQUE KEY uq_zone_resource_code (zone_id, resource_code),
  CONSTRAINT chk_resource_capacity CHECK (capacity > 0),
  CONSTRAINT fk_resource_zone FOREIGN KEY (zone_id) REFERENCES zone(zone_id)
) ENGINE=InnoDB;

-- 7. DESK (subtype)
CREATE TABLE desk (
  resource_id INT PRIMARY KEY,
  desk_style ENUM('standard','standing','accessible') NOT NULL DEFAULT 'standard',
  CONSTRAINT fk_desk_resource FOREIGN KEY (resource_id) REFERENCES workspace_resource(resource_id)
) ENGINE=InnoDB;

-- 8. ROOM (subtype)
CREATE TABLE room (
  resource_id INT PRIMARY KEY,
  room_type ENUM('meeting','conference','training','private') NOT NULL,
  CONSTRAINT fk_room_resource FOREIGN KEY (resource_id) REFERENCES workspace_resource(resource_id)
) ENGINE=InnoDB;

-- 9. AMENITY
CREATE TABLE amenity (
  amenity_id INT AUTO_INCREMENT PRIMARY KEY,
  amenity_name VARCHAR(80) NOT NULL UNIQUE,
  description VARCHAR(255)
) ENGINE=InnoDB;

-- 10. RESOURCE_AMENITY (M:N bridge)
CREATE TABLE resource_amenity (
  resource_id INT NOT NULL,
  amenity_id INT NOT NULL,
  PRIMARY KEY (resource_id, amenity_id),
  CONSTRAINT fk_ra_resource FOREIGN KEY (resource_id) REFERENCES workspace_resource(resource_id),
  CONSTRAINT fk_ra_amenity FOREIGN KEY (amenity_id) REFERENCES amenity(amenity_id)
) ENGINE=InnoDB;

-- 11. BOOKING
CREATE TABLE booking (
  booking_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  employee_id INT NOT NULL,
  resource_id INT NOT NULL,
  start_time DATETIME NOT NULL,
  end_time DATETIME NOT NULL,
  booking_status ENUM('PENDING','CONFIRMED','CANCELLED','COMPLETED','NO_SHOW') NOT NULL DEFAULT 'CONFIRMED',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_booking_time CHECK (end_time > start_time),
  INDEX idx_booking_resource_time (resource_id, start_time, end_time),
  INDEX idx_booking_employee_date (employee_id, start_time),
  CONSTRAINT fk_booking_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id),
  CONSTRAINT fk_booking_resource FOREIGN KEY (resource_id) REFERENCES workspace_resource(resource_id)
) ENGINE=InnoDB;

-- 12. CANCELLATION
CREATE TABLE cancellation (
  cancellation_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NOT NULL UNIQUE,
  cancelled_by INT NOT NULL,
  reason VARCHAR(255) NOT NULL,
  cancelled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_cancellation_booking FOREIGN KEY (booking_id) REFERENCES booking(booking_id),
  CONSTRAINT fk_cancellation_employee FOREIGN KEY (cancelled_by) REFERENCES employee(employee_id)
) ENGINE=InnoDB;

-- 13. ACCESS_LOG
CREATE TABLE access_log (
  access_log_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NOT NULL,
  recorded_by INT NOT NULL,
  event_type ENUM('CHECK_IN','CHECK_OUT') NOT NULL,
  event_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_access_booking FOREIGN KEY (booking_id) REFERENCES booking(booking_id),
  CONSTRAINT fk_access_employee FOREIGN KEY (recorded_by) REFERENCES employee(employee_id),
  INDEX idx_access_booking_event (booking_id, event_type, event_time)
) ENGINE=InnoDB;

INSERT INTO department(department_name) VALUES
('Engineering'),('Marketing'),('Human Resources'),('Administration'),
('Security'),('Finance'),('Design'),('Operations');

INSERT INTO office(office_name,address,city) VALUES
('Central Business Office','Connaught Place','New Delhi'),
('Innovation Workspace','Cyber City','Gurugram');

INSERT INTO floor(office_id,floor_number,floor_name) VALUES
(1,1,'Central - First Floor'),(1,2,'Central - Second Floor'),
(2,1,'Innovation - First Floor'),(2,2,'Innovation - Second Floor');

INSERT INTO zone(floor_id,zone_name,zone_type) VALUES
(1,'Quiet Zone','quiet'),(1,'Collaboration Zone','collaborative'),
(2,'Meeting Zone','meeting'),(2,'Private Cabin Zone','private'),
(3,'Focus Zone','quiet'),(3,'Team Zone','collaborative'),
(4,'Conference Zone','meeting'),(4,'Cabin Zone','private');

INSERT INTO amenity(amenity_name,description) VALUES
('Wi-Fi','High speed wireless internet'),
('Power Socket','Individual power access'),
('Monitor','External display monitor'),
('Ergonomic Chair','Adjustable ergonomic seating'),
('Projector','Presentation projector'),
('Whiteboard','Wall mounted writing board'),
('Video Conferencing','Camera and conferencing system'),
('Air Conditioning','Climate control'),
('Soundproofing','Noise reduction'),
('Accessible Access','Accessibility support');

-- 60 employees with realistic distinct names/emails and department assignment.
DELIMITER $$
CREATE PROCEDURE seed_project3_data()
BEGIN
  DECLARE i INT DEFAULT 1;
  DECLARE res_id INT;
  DECLARE emp_id INT;
  DECLARE day_offset INT;
  DECLARE booking_id_value BIGINT;
  DECLARE base_start DATETIME;
  WHILE i <= 60 DO
    INSERT INTO employee(department_id,full_name,email,role_name)
    VALUES (
      MOD(i-1,8)+1,
      CONCAT(
        ELT(MOD(i-1,20)+1,'Aarav','Diya','Kabir','Anaya','Rohan','Isha','Vivaan','Meera','Arjun','Saanvi','Aditya','Kiara','Reyansh','Aadhya','Krishna','Myra','Ishaan','Sara','Dev','Tara'),
        ' ',
        ELT(MOD(i-1,15)+1,'Sharma','Verma','Mehta','Singh','Gupta','Rao','Kapoor','Malhotra','Iyer','Nair','Khan','Das','Jain','Patel','Chopra'),
        ' ',
        LPAD(i,2,'0')
      ),
      CONCAT('employee',LPAD(i,3,'0'),'@smartoffice.demo'),
      CASE
        WHEN i IN (3,11,19,27,35,43,51,59) THEN 'facility_manager'
        WHEN i IN (4,12,20,28,36,44,52,60) THEN 'office_admin'
        WHEN i IN (5,13,21,29,37,45,53) THEN 'security'
        WHEN i IN (8,16,24,32,40,48,56) THEN 'management'
        ELSE 'employee'
      END
    );
    SET i = i + 1;
  END WHILE;

  -- 40 resources: first 30 desks and next 10 meeting rooms.
  SET i = 1;
  WHILE i <= 40 DO
    INSERT INTO workspace_resource(zone_id,resource_code,resource_type,capacity)
    VALUES (
      MOD(i-1,8)+1,
      CONCAT(IF(i<=30,'D-','R-'),LPAD(i,3,'0')),
      IF(i<=30,'DESK','ROOM'),
      IF(i<=30,1,IF(i<=35,8,IF(i<=38,16,24)))
    );
    SET res_id = LAST_INSERT_ID();
    IF i <= 30 THEN
      INSERT INTO desk(resource_id,desk_style)
      VALUES(res_id,ELT(MOD(i-1,3)+1,'standard','standing','accessible'));
    ELSE
      INSERT INTO room(resource_id,room_type)
      VALUES(res_id,ELT(MOD(i-31,4)+1,'meeting','conference','training','private'));
    END IF;
    SET i = i + 1;
  END WHILE;

  -- 3 amenity links per resource = 120 M:N rows.
  SET i = 1;
  WHILE i <= 40 DO
    INSERT IGNORE INTO resource_amenity(resource_id,amenity_id)
    VALUES (i,MOD(i-1,10)+1),(i,MOD(i+2,10)+1),(i,MOD(i+4,10)+1);
    SET i = i + 1;
  END WHILE;

  -- 120 non-overlapping sample bookings: each resource gets one slot
  -- on each of three consecutive demo dates.
  SET i = 1;
  WHILE i <= 120 DO
    SET res_id = MOD(i-1,40)+1;
    SET emp_id = MOD(i-1,60)+1;
    SET day_offset = FLOOR((i-1)/40);
    SET base_start = TIMESTAMP(DATE_ADD('2027-02-01',INTERVAL day_offset DAY),'09:00:00');
    INSERT INTO booking(employee_id,resource_id,start_time,end_time,booking_status)
    VALUES(emp_id,res_id,base_start,DATE_ADD(base_start,INTERVAL 1 HOUR),'CONFIRMED');
    SET i = i + 1;
  END WHILE;

  -- 80 bookings have check-in and check-out events (160 access rows).
  SET i = 1;
  WHILE i <= 80 DO
    SELECT booking_id,employee_id INTO booking_id_value,emp_id
      FROM booking WHERE booking_id = i;
    INSERT INTO access_log(booking_id,recorded_by,event_type,event_time)
      VALUES(booking_id_value,emp_id,'CHECK_IN',DATE_ADD((SELECT start_time FROM booking WHERE booking_id=i),INTERVAL 5 MINUTE));
    INSERT INTO access_log(booking_id,recorded_by,event_type,event_time)
      VALUES(booking_id_value,emp_id,'CHECK_OUT',DATE_ADD((SELECT end_time FROM booking WHERE booking_id=i),INTERVAL 2 MINUTE));
    SET i = i + 1;
  END WHILE;
  UPDATE booking SET booking_status='COMPLETED' WHERE booking_id BETWEEN 11 AND 80;

  -- 10 cancellations and corresponding history rows.
  SET i = 1;
  WHILE i <= 10 DO
    UPDATE booking SET booking_status='CANCELLED' WHERE booking_id=i;
    INSERT INTO cancellation(booking_id,cancelled_by,reason)
    VALUES(i,3,'Sample cancellation: schedule changed');
    SET i = i + 1;
  END WHILE;
END$$
DELIMITER ;

-- Booking validation triggers: overlapping interval rule.
DELIMITER $$
CREATE TRIGGER trg_booking_before_insert
BEFORE INSERT ON booking
FOR EACH ROW
BEGIN
  DECLARE conflict_count INT DEFAULT 0;
  IF NEW.end_time <= NEW.start_time THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='End time must be later than start time';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM employee WHERE employee_id=NEW.employee_id AND is_active=TRUE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Employee does not exist or is inactive';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM workspace_resource WHERE resource_id=NEW.resource_id AND is_active=TRUE) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Workspace resource does not exist or is inactive';
  END IF;
  SELECT COUNT(*) INTO conflict_count FROM booking
   WHERE resource_id=NEW.resource_id AND booking_status='CONFIRMED'
     AND start_time < NEW.end_time AND end_time > NEW.start_time;
  IF NEW.booking_status='CONFIRMED' AND conflict_count > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Booking rejected: overlapping reservation';
  END IF;
END$$

CREATE TRIGGER trg_booking_before_update
BEFORE UPDATE ON booking
FOR EACH ROW
BEGIN
  DECLARE conflict_count INT DEFAULT 0;
  IF NEW.end_time <= NEW.start_time THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='End time must be later than start time';
  END IF;
  IF NEW.booking_status='CONFIRMED' THEN
    SELECT COUNT(*) INTO conflict_count FROM booking
     WHERE resource_id=NEW.resource_id AND booking_id<>OLD.booking_id
       AND booking_status='CONFIRMED'
       AND start_time < NEW.end_time AND end_time > NEW.start_time;
    IF conflict_count > 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Update rejected: overlapping reservation';
    END IF;
  END IF;
END$$
DELIMITER ;

CALL seed_project3_data();
DROP PROCEDURE seed_project3_data;

-- Procedure 1: transactional booking with resource-row lock.
DELIMITER $$
CREATE PROCEDURE sp_create_booking(
  IN p_employee_id INT, IN p_resource_id INT,
  IN p_start DATETIME, IN p_end DATETIME
)
BEGIN
  DECLARE resource_lock INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  IF p_end <= p_start THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid time interval';
  END IF;
  START TRANSACTION;
  SELECT resource_id INTO resource_lock
    FROM workspace_resource
    WHERE resource_id=p_resource_id AND is_active=TRUE
    FOR UPDATE;
  INSERT INTO booking(employee_id,resource_id,start_time,end_time,booking_status)
    VALUES(p_employee_id,p_resource_id,p_start,p_end,'CONFIRMED');
  COMMIT;
END$$

-- Procedure 2: cancellation and audit row are atomic.
CREATE PROCEDURE sp_cancel_booking(
  IN p_booking_id BIGINT, IN p_cancelled_by INT, IN p_reason VARCHAR(255)
)
BEGIN
  DECLARE found_count INT DEFAULT 0;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  START TRANSACTION;
  SELECT COUNT(*) INTO found_count FROM booking
   WHERE booking_id=p_booking_id AND booking_status IN ('PENDING','CONFIRMED') FOR UPDATE;
  IF found_count=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Active booking not found';
  END IF;
  UPDATE booking SET booking_status='CANCELLED' WHERE booking_id=p_booking_id;
  INSERT INTO cancellation(booking_id,cancelled_by,reason)
    VALUES(p_booking_id,p_cancelled_by,p_reason);
  COMMIT;
END$$
DELIMITER ;

-- Function: booked hours for one resource over a date range.
DELIMITER $$
CREATE FUNCTION fn_resource_booked_hours(
  p_resource_id INT, p_from DATETIME, p_to DATETIME
) RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE total_hours DECIMAL(10,2);
  SELECT COALESCE(SUM(TIMESTAMPDIFF(MINUTE,
    GREATEST(start_time,p_from),LEAST(end_time,p_to))/60),0)
    INTO total_hours
  FROM booking
  WHERE resource_id=p_resource_id
    AND booking_status IN ('CONFIRMED','COMPLETED')
    AND start_time < p_to AND end_time > p_from;
  RETURN total_hours;
END$$
DELIMITER ;

-- Views for dashboard/reporting.
CREATE OR REPLACE VIEW vw_booking_details AS
SELECT b.booking_id,e.employee_id,e.full_name,e.email,d.department_name,
       wr.resource_id,wr.resource_code,wr.resource_type,wr.capacity,
       z.zone_name,f.floor_number,o.office_name,
       b.start_time,b.end_time,b.booking_status,b.created_at
FROM booking b
JOIN employee e ON e.employee_id=b.employee_id
JOIN department d ON d.department_id=e.department_id
JOIN workspace_resource wr ON wr.resource_id=b.resource_id
JOIN zone z ON z.zone_id=wr.zone_id
JOIN floor f ON f.floor_id=z.floor_id
JOIN office o ON o.office_id=f.office_id;

CREATE OR REPLACE VIEW vw_workspace_amenities AS
SELECT wr.resource_id,wr.resource_code,wr.resource_type,
       a.amenity_id,a.amenity_name
FROM workspace_resource wr
JOIN resource_amenity ra ON ra.resource_id=wr.resource_id
JOIN amenity a ON a.amenity_id=ra.amenity_id;

-- Verify record counts. The total is comfortably above 200.
SELECT 'department' table_name,COUNT(*) total_rows FROM department
UNION ALL SELECT 'employee',COUNT(*) FROM employee
UNION ALL SELECT 'office',COUNT(*) FROM office
UNION ALL SELECT 'floor',COUNT(*) FROM floor
UNION ALL SELECT 'zone',COUNT(*) FROM zone
UNION ALL SELECT 'workspace_resource',COUNT(*) FROM workspace_resource
UNION ALL SELECT 'desk',COUNT(*) FROM desk
UNION ALL SELECT 'room',COUNT(*) FROM room
UNION ALL SELECT 'amenity',COUNT(*) FROM amenity
UNION ALL SELECT 'resource_amenity',COUNT(*) FROM resource_amenity
UNION ALL SELECT 'booking',COUNT(*) FROM booking
UNION ALL SELECT 'cancellation',COUNT(*) FROM cancellation
UNION ALL SELECT 'access_log',COUNT(*) FROM access_log;
