-- Run once on an existing smart_office_project3 database to enable employee
-- booking requests and admin approval. Existing reservations remain intact.
USE smart_office_project3;

ALTER TABLE booking
  MODIFY booking_status ENUM('PENDING','CONFIRMED','CANCELLED','COMPLETED','NO_SHOW')
  NOT NULL DEFAULT 'CONFIRMED';

DROP PROCEDURE IF EXISTS sp_cancel_booking;
DELIMITER $$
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
