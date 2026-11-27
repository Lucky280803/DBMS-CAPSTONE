import { Router } from "express";
import { mysqlPool } from "../config/mysql.js";

const router = Router();

router.get("/", async (req, res, next) => {
  try {
    const [[employeeCount]] = await mysqlPool.query(
      "SELECT COUNT(*) AS total FROM employee WHERE is_active = TRUE"
    );
    const [[resourceCount]] = await mysqlPool.query(
      "SELECT COUNT(*) AS total FROM workspace_resource WHERE is_active = TRUE"
    );
    const [[bookingCount]] = await mysqlPool.query(
      "SELECT COUNT(*) AS total FROM booking"
    );
    const [[confirmedCount]] = await mysqlPool.query(
      "SELECT COUNT(*) AS total FROM booking WHERE booking_status = 'CONFIRMED'"
    );
    const [recentBookings] = await mysqlPool.query(`
      SELECT booking_id, full_name, resource_code, resource_type,
             start_time, end_time, booking_status
      FROM vw_booking_details
      ORDER BY created_at DESC, booking_id DESC
      LIMIT 8
    `).catch(async () => mysqlPool.query(`
      SELECT b.booking_id,e.full_name,wr.resource_code,wr.resource_type,
             b.start_time,b.end_time,b.booking_status
      FROM booking b
      JOIN employee e ON e.employee_id=b.employee_id
      JOIN workspace_resource wr ON wr.resource_id=b.resource_id
      ORDER BY b.created_at DESC,b.booking_id DESC LIMIT 8
    `));

    res.json({
      success: true,
      stats: {
        employees: employeeCount.total,
        workspaces: resourceCount.total,
        bookings: bookingCount.total,
        confirmedBookings: confirmedCount.total
      },
      recentBookings
    });
  } catch (error) {
    next(error);
  }
});

export default router;
