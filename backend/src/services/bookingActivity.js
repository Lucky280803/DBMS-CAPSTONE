import BookingActivity from "../models/BookingActivity.js";
import { mysqlPool } from "../config/mysql.js";

export async function mirrorBookingEvent(bookingId, eventType, actor, details = "") {
  const [[booking]] = await mysqlPool.execute(`
    SELECT b.booking_id,b.employee_id,e.full_name AS employee_name,
           b.resource_id,wr.resource_code,wr.resource_type,
           b.start_time,b.end_time,b.booking_status
    FROM booking b
    JOIN employee e ON e.employee_id=b.employee_id
    JOIN workspace_resource wr ON wr.resource_id=b.resource_id
    WHERE b.booking_id=?
  `, [bookingId]);
  if (!booking) throw new Error(`Booking ${bookingId} was not found while syncing to MongoDB.`);

  await BookingActivity.findOneAndUpdate(
    { bookingId: Number(booking.booking_id) },
    {
      $set: {
        employeeId: booking.employee_id,
        employeeName: booking.employee_name,
        resourceId: booking.resource_id,
        resourceCode: booking.resource_code,
        resourceType: booking.resource_type,
        startTime: booking.start_time,
        endTime: booking.end_time,
        status: booking.booking_status,
        syncedAt: new Date()
      },
      $push: { events: {
        eventType,
        status: booking.booking_status,
        actorEmployeeId: actor?.id,
        actorName: actor?.name,
        details,
        occurredAt: new Date()
      } }
    },
    { upsert: true, new: true, setDefaultsOnInsert: true }
  );
}

export async function mirrorSafely(bookingId, eventType, actor, details = "") {
  try {
    await mirrorBookingEvent(bookingId, eventType, actor, details);
    return true;
  } catch (error) {
    console.error(`MongoDB booking mirror failed for booking ${bookingId}:`, error.message);
    return false;
  }
}
