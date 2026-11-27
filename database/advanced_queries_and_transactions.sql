USE smart_office_project3;

-- 1. INNER JOIN: employee booking details
SELECT * FROM vw_booking_details ORDER BY start_time;

-- 2. LEFT JOIN: all employees, including those without bookings
SELECT e.employee_id,e.full_name,COUNT(b.booking_id) AS booking_count
FROM employee e LEFT JOIN booking b ON b.employee_id=e.employee_id
GROUP BY e.employee_id,e.full_name ORDER BY booking_count DESC;

-- 3. SELF JOIN: employees in the same department
SELECT e1.full_name AS employee_one,e2.full_name AS employee_two,d.department_name
FROM employee e1
JOIN employee e2 ON e1.department_id=e2.department_id AND e1.employee_id<e2.employee_id
JOIN department d ON d.department_id=e1.department_id
LIMIT 30;

-- 4. CROSS JOIN: every zone-resource type combination
SELECT z.zone_name,t.resource_type
FROM zone z CROSS JOIN (SELECT 'DESK' resource_type UNION ALL SELECT 'ROOM') t;

-- 5. Subquery: resources with above-average booking counts
SELECT resource_id,COUNT(*) AS total_bookings
FROM booking GROUP BY resource_id
HAVING COUNT(*) > (SELECT AVG(resource_bookings) FROM
  (SELECT COUNT(*) resource_bookings FROM booking GROUP BY resource_id) x);

-- 6. Set operation equivalent using UNION
SELECT employee_id FROM booking WHERE booking_status='CONFIRMED'
UNION
SELECT employee_id FROM booking WHERE booking_status='COMPLETED';

-- 7. Window function: rank zones by bookings
SELECT zone_name,total_bookings,
       RANK() OVER(ORDER BY total_bookings DESC) AS utilization_rank
FROM (
  SELECT z.zone_name,COUNT(b.booking_id) total_bookings
  FROM zone z JOIN workspace_resource wr ON wr.zone_id=z.zone_id
  LEFT JOIN booking b ON b.resource_id=wr.resource_id
  GROUP BY z.zone_id,z.zone_name
) q;

-- 8. CTE: daily booking totals
WITH daily AS (
  SELECT DATE(start_time) booking_day,COUNT(*) total_bookings
  FROM booking GROUP BY DATE(start_time)
)
SELECT * FROM daily ORDER BY booking_day;

-- 9. Rooms with capacity >= 20 free in a requested interval
SET @requested_start='2027-02-01 10:00:00';
SET @requested_end='2027-02-01 12:00:00';
SELECT wr.resource_id,wr.resource_code,wr.capacity
FROM workspace_resource wr
WHERE wr.resource_type='ROOM' AND wr.capacity>=20
AND NOT EXISTS (
  SELECT 1 FROM booking b
  WHERE b.resource_id=wr.resource_id AND b.booking_status='CONFIRMED'
    AND b.start_time < @requested_end AND b.end_time > @requested_start
);

-- 10. Peak booking hours
SELECT HOUR(start_time) booking_hour,COUNT(*) booking_count
FROM booking GROUP BY HOUR(start_time) ORDER BY booking_count DESC;

-- 11. Employees with reservations but no check-in
SELECT DISTINCT e.employee_id,e.full_name
FROM employee e JOIN booking b ON b.employee_id=e.employee_id
LEFT JOIN access_log a ON a.booking_id=b.booking_id AND a.event_type='CHECK_IN'
WHERE b.booking_status IN('CONFIRMED','COMPLETED') AND a.access_log_id IS NULL;

-- 12. Utilization function demonstration
SELECT resource_id,resource_code,
       fn_resource_booked_hours(resource_id,'2027-02-01 00:00:00','2027-02-04 00:00:00') booked_hours
FROM workspace_resource;

-- TRANSACTION SCENARIO A: COMMIT
START TRANSACTION;
UPDATE employee SET is_active=TRUE WHERE employee_id=1;
COMMIT;

-- TRANSACTION SCENARIO B: ROLLBACK
START TRANSACTION;
UPDATE employee SET is_active=FALSE WHERE employee_id=2;
ROLLBACK;

-- TRANSACTION SCENARIO C: SAVEPOINT
START TRANSACTION;
UPDATE employee SET is_active=TRUE WHERE employee_id=3;
SAVEPOINT before_second_change;
UPDATE employee SET is_active=FALSE WHERE employee_id=4;
ROLLBACK TO SAVEPOINT before_second_change;
COMMIT;

-- CONCURRENCY TEST (use TWO MySQL Workbench query tabs/sessions):
-- Session A:
-- START TRANSACTION;
-- SELECT * FROM workspace_resource WHERE resource_id=1 FOR UPDATE;
-- CALL sp_create_booking(1,1,'2027-03-01 10:00:00','2027-03-01 12:00:00');
-- Session B, while A holds the lock, try:
-- CALL sp_create_booking(2,1,'2027-03-01 11:00:00','2027-03-01 13:00:00');
-- The second request must wait for the resource lock, then fail due to overlap.
-- For a clean concurrency demonstration, test in a disposable copy of the DB
-- because the sample data may already include bookings for that resource/date.

-- RBAC inspection
SHOW GRANTS FOR 'smartoffice_employee';
SHOW GRANTS FOR 'smartoffice_facility_manager';
SHOW GRANTS FOR 'smartoffice_admin';

-- SQL injection prevention demonstration:
-- Application code must use placeholders, e.g.
-- SELECT employee_id,full_name FROM employee WHERE email = ?
-- Never build SQL by concatenating a request value into the SQL string.


-- CURSOR demonstration: iterate through employees and return booking totals.
DELIMITER $$
CREATE PROCEDURE sp_employee_booking_summary_cursor()
BEGIN
  DECLARE finished INT DEFAULT 0;
  DECLARE v_employee_id INT;
  DECLARE v_full_name VARCHAR(120);
  DECLARE v_total_bookings INT;
  DECLARE employee_cursor CURSOR FOR
    SELECT e.employee_id,e.full_name,COUNT(b.booking_id)
    FROM employee e
    LEFT JOIN booking b ON b.employee_id=e.employee_id
    GROUP BY e.employee_id,e.full_name
    ORDER BY e.employee_id;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET finished=1;

  DROP TEMPORARY TABLE IF EXISTS tmp_employee_booking_summary;
  CREATE TEMPORARY TABLE tmp_employee_booking_summary(
    employee_id INT,
    full_name VARCHAR(120),
    total_bookings INT
  );

  OPEN employee_cursor;
  cursor_loop: LOOP
    FETCH employee_cursor INTO v_employee_id,v_full_name,v_total_bookings;
    IF finished=1 THEN LEAVE cursor_loop; END IF;
    INSERT INTO tmp_employee_booking_summary
      VALUES(v_employee_id,v_full_name,v_total_bookings);
  END LOOP;
  CLOSE employee_cursor;

  SELECT * FROM tmp_employee_booking_summary ORDER BY total_bookings DESC,employee_id;
END$$
DELIMITER ;

CALL sp_employee_booking_summary_cursor();

-- RBAC examples. Run this section using a MySQL account permitted to create roles/grants.
CREATE ROLE IF NOT EXISTS 'smartoffice_employee';
CREATE ROLE IF NOT EXISTS 'smartoffice_facility_manager';
CREATE ROLE IF NOT EXISTS 'smartoffice_admin';
GRANT SELECT ON smart_office_project3.vw_workspace_amenities TO 'smartoffice_employee';
GRANT SELECT ON smart_office_project3.vw_booking_details TO 'smartoffice_employee';
GRANT SELECT, INSERT, UPDATE ON smart_office_project3.booking TO 'smartoffice_facility_manager';
GRANT SELECT, INSERT, UPDATE, DELETE ON smart_office_project3.* TO 'smartoffice_admin';
