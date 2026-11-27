import { Router } from "express";
import { mysqlPool } from "../config/mysql.js";
import { isManager } from "../auth.js";
import { mirrorSafely } from "../services/bookingActivity.js";

const router = Router();

router.get("/", async (req, res, next) => {
  try {
    const [bookings] = await mysqlPool.query(`
      SELECT booking_id,full_name,resource_code,resource_type,start_time,end_time,booking_status,
        EXISTS(SELECT 1 FROM access_log a WHERE a.booking_id=vw_booking_details.booking_id AND a.event_type='CHECK_IN') AS checked_in,
        EXISTS(SELECT 1 FROM access_log a WHERE a.booking_id=vw_booking_details.booking_id AND a.event_type='CHECK_OUT') AS checked_out
      FROM vw_booking_details WHERE (?=1 OR employee_id=?) ORDER BY start_time DESC LIMIT 200
    `, [isManager(req.user) ? 1 : 0, req.user.id]);
    res.json({ success: true, count: bookings.length, bookings });
  } catch (error) {
    next(error);
  }
});

router.post("/", async (req, res, next) => {
  try {
    const { employeeId, resourceId, startTime, endTime } = req.body;
    const chosenEmployee = isManager(req.user) ? Number(employeeId) : req.user.id;
    const mysqlStart = String(startTime || "").replace("T", " ");
    const mysqlEnd = String(endTime || "").replace("T", " ");
    const datePattern = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}(?::\d{2})?$/;
    const normalizedStart = mysqlStart.length === 16 ? `${mysqlStart}:00` : mysqlStart;
    const normalizedEnd = mysqlEnd.length === 16 ? `${mysqlEnd}:00` : mysqlEnd;
    if (!Number.isInteger(chosenEmployee) || !Number.isInteger(Number(resourceId)) ||
        !datePattern.test(normalizedStart) || !datePattern.test(normalizedEnd) ||
        !Number.isFinite(new Date(startTime).getTime()) || !Number.isFinite(new Date(endTime).getTime()) ||
        new Date(endTime) <= new Date(startTime)) {
      return res.status(400).json({ success: false, message: "Valid employee, workspace and time interval are required." });
    }
    if (isManager(req.user)) {
      await mysqlPool.query("CALL sp_create_booking(?,?,?,?)", [chosenEmployee, Number(resourceId), normalizedStart, normalizedEnd]);
      const [[created]] = await mysqlPool.execute(`SELECT booking_id FROM booking
        WHERE employee_id=? AND resource_id=? AND start_time=? AND end_time=?
        ORDER BY booking_id DESC LIMIT 1`, [chosenEmployee, Number(resourceId), normalizedStart, normalizedEnd]);
      const atlasSynced = created ? await mirrorSafely(created.booking_id, "BOOKING_CONFIRMED", req.user, "Scheduled directly by an admin.") : false;
      return res.status(201).json({ success: true, message: "Booking confirmed and scheduled.", atlasSynced });
    }
    const [[conflict]] = await mysqlPool.execute(`SELECT COUNT(*) AS total FROM booking
      WHERE resource_id=? AND booking_status='CONFIRMED'
        AND start_time < ? AND end_time > ?`, [Number(resourceId), normalizedEnd, normalizedStart]);
    if (conflict.total) return res.status(409).json({ success: false, message: "That workspace is already scheduled for this time. Choose another time or workspace." });
    const [created] = await mysqlPool.execute(`INSERT INTO booking(employee_id,resource_id,start_time,end_time,booking_status)
      VALUES(?,?,?,?,'PENDING')`, [chosenEmployee, Number(resourceId), normalizedStart, normalizedEnd]);
    const atlasSynced = await mirrorSafely(created.insertId, "BOOKING_REQUESTED", req.user, "Waiting for admin approval.");
    res.status(201).json({ success: true, message: "Booking request sent to your admin for approval.", atlasSynced });
  } catch (error) {
    if (error.sqlState === "45000") {
      const detail = String(error.sqlMessage || error.message || "");
      const message = /overlap/i.test(detail)
        ? "That workspace is already scheduled for this time. Choose another time or workspace."
        : detail || "This booking could not be scheduled.";
      return res.status(409).json({ success: false, message });
    }
    next(error);
  }
});

router.post("/:id/approve", async (req, res, next) => {
  if (!isManager(req.user)) return res.status(403).json({ success: false, message: "Only an admin or manager can approve booking requests." });
  try {
    const bookingId = Number(req.params.id);
    if (!Number.isSafeInteger(bookingId)) return res.status(400).json({ success: false, message: "Valid booking ID is required." });
    const [result] = await mysqlPool.execute("UPDATE booking SET booking_status='CONFIRMED' WHERE booking_id=? AND booking_status='PENDING'", [bookingId]);
    if (!result.affectedRows) return res.status(409).json({ success: false, message: "This request is no longer pending." });
    const atlasSynced = await mirrorSafely(bookingId, "BOOKING_APPROVED", req.user, "Approved by an admin.");
    res.json({ success: true, message: "Booking request approved and confirmed.", atlasSynced });
  } catch (error) {
    if (error.sqlState === "45000") {
      const detail = String(error.sqlMessage || error.message || "");
      const message = /overlap/i.test(detail)
        ? "This request conflicts with an existing booking. It remains pending; choose another time or workspace before approving."
        : detail || "This request could not be approved.";
      return res.status(409).json({ success: false, message });
    }
    next(error);
  }
});

router.post("/:id/cancel", async (req, res, next) => {
  try {
    const bookingId = Number(req.params.id);
    const reason = String(req.body.reason || "Cancelled by user").trim().slice(0, 255);
    if (!Number.isSafeInteger(bookingId)) return res.status(400).json({ success: false, message: "Valid booking ID is required." });
    const [rows] = await mysqlPool.execute("SELECT employee_id,booking_status FROM booking WHERE booking_id=?", [bookingId]);
    if (!rows.length) return res.status(404).json({ success: false, message: "Booking not found." });
    if (!isManager(req.user) && rows[0].employee_id !== req.user.id) return res.status(403).json({ success: false, message: "You can only cancel your own bookings." });
    if (!["PENDING", "CONFIRMED"].includes(rows[0].booking_status)) return res.status(409).json({ success: false, message: "Only pending or confirmed bookings can be cancelled." });
    const [[access]] = await mysqlPool.execute("SELECT COUNT(*) AS total FROM access_log WHERE booking_id=?", [bookingId]);
    if (access.total) return res.status(409).json({ success: false, message: "A booking with an access record cannot be cancelled." });
    await mysqlPool.query("CALL sp_cancel_booking(?,?,?)", [bookingId, req.user.id, reason || "Cancelled by user"]);
    const atlasSynced = await mirrorSafely(bookingId, "BOOKING_CANCELLED", req.user, reason || "Cancelled by user");
    res.json({ success: true, message: "Booking cancelled.", atlasSynced });
  } catch (error) {
    if (error.sqlState === "45000") return res.status(409).json({ success: false, message: error.sqlMessage });
    next(error);
  }
});

router.post("/:id/check-in", async (req, res, next) => {
  try {
    const bookingId = Number(req.params.id);
    if (!Number.isSafeInteger(bookingId)) return res.status(400).json({ success: false, message: "Valid booking ID is required." });
    const [rows] = await mysqlPool.execute("SELECT employee_id,booking_status FROM booking WHERE booking_id=?", [bookingId]);
    if (!rows.length) return res.status(404).json({ success: false, message: "Booking not found." });
    if (!isManager(req.user) && rows[0].employee_id !== req.user.id) return res.status(403).json({ success: false, message: "You can only check in to your own bookings." });
    if (rows[0].booking_status !== "CONFIRMED") return res.status(409).json({ success: false, message: "Only confirmed bookings can be checked in." });
    const [[state]] = await mysqlPool.execute("SELECT SUM(event_type='CHECK_IN') AS checkedIn,SUM(event_type='CHECK_OUT') AS checkedOut FROM access_log WHERE booking_id=?", [bookingId]);
    if (state.checkedIn || state.checkedOut) return res.status(409).json({ success: false, message: "This booking has already been checked in." });
    await mysqlPool.execute("INSERT INTO access_log (booking_id,recorded_by,event_type) VALUES (?,?, 'CHECK_IN')", [bookingId, req.user.id]);
    const atlasSynced = await mirrorSafely(bookingId, "CHECK_IN", req.user);
    res.status(201).json({ success: true, message: "Check-in recorded.", atlasSynced });
  } catch (error) { next(error); }
});

router.post("/:id/check-out", async (req, res, next) => {
  try {
    const bookingId = Number(req.params.id);
    if (!Number.isSafeInteger(bookingId)) return res.status(400).json({ success: false, message: "Valid booking ID is required." });
    const [rows] = await mysqlPool.execute("SELECT employee_id,booking_status FROM booking WHERE booking_id=?", [bookingId]);
    if (!rows.length) return res.status(404).json({ success: false, message: "Booking not found." });
    if (!isManager(req.user) && rows[0].employee_id !== req.user.id) return res.status(403).json({ success: false, message: "You can only check out of your own bookings." });
    if (rows[0].booking_status !== "CONFIRMED") return res.status(409).json({ success: false, message: "Only confirmed bookings can be checked out." });
    const [[state]] = await mysqlPool.execute("SELECT SUM(event_type='CHECK_IN') AS checkedIn,SUM(event_type='CHECK_OUT') AS checkedOut FROM access_log WHERE booking_id=?", [bookingId]);
    if (!state.checkedIn || state.checkedOut) return res.status(409).json({ success: false, message: "Check in before checking out; this booking may already be complete." });
    const connection = await mysqlPool.getConnection();
    try {
      await connection.beginTransaction();
      await connection.execute("INSERT INTO access_log (booking_id,recorded_by,event_type) VALUES (?,?, 'CHECK_OUT')", [bookingId, req.user.id]);
      await connection.execute("UPDATE booking SET booking_status='COMPLETED' WHERE booking_id=?", [bookingId]);
      await connection.commit();
    } catch (error) { await connection.rollback(); throw error; }
    finally { connection.release(); }
    const atlasSynced = await mirrorSafely(bookingId, "CHECK_OUT", req.user);
    res.status(201).json({ success: true, message: "Check-out recorded.", atlasSynced });
  } catch (error) { next(error); }
});

export default router;
