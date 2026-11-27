import "dotenv/config";
import mongoose from "mongoose";
import { mysqlPool } from "../src/config/mysql.js";
import BookingActivity from "../src/models/BookingActivity.js";

try {
  await mongoose.connect(process.env.MONGODB_URI);
  const [bookings] = await mysqlPool.query(`
    SELECT b.booking_id,b.employee_id,e.full_name AS employee_name,
           b.resource_id,wr.resource_code,wr.resource_type,
           b.start_time,b.end_time,b.booking_status,b.created_at
    FROM booking b
    JOIN employee e ON e.employee_id=b.employee_id
    JOIN workspace_resource wr ON wr.resource_id=b.resource_id
    ORDER BY b.booking_id
  `);
  const [cancellations] = await mysqlPool.query(`
    SELECT c.booking_id,c.reason,c.cancelled_at,e.employee_id AS actor_id,e.full_name AS actor_name
    FROM cancellation c JOIN employee e ON e.employee_id=c.cancelled_by
    ORDER BY c.cancelled_at
  `);
  const [accessEvents] = await mysqlPool.query(`
    SELECT a.booking_id,a.event_type,a.event_time,e.employee_id AS actor_id,e.full_name AS actor_name
    FROM access_log a JOIN employee e ON e.employee_id=a.recorded_by
    ORDER BY a.event_time
  `);
  const cancellationsByBooking = new Map();
  for (const event of cancellations) cancellationsByBooking.set(Number(event.booking_id), event);
  const accessByBooking = new Map();
  for (const event of accessEvents) {
    const key = Number(event.booking_id);
    if (!accessByBooking.has(key)) accessByBooking.set(key, []);
    accessByBooking.get(key).push(event);
  }

  const operations = bookings.map(booking => {
    const id = Number(booking.booking_id);
    const events = [{
      eventType: "BOOKING_IMPORTED",
      status: booking.booking_status,
      details: "Booking snapshot imported from the MySQL source of truth.",
      occurredAt: booking.created_at
    }];
    const cancellation = cancellationsByBooking.get(id);
    if (cancellation) events.push({
      eventType: "BOOKING_CANCELLED",
      status: "CANCELLED",
      actorEmployeeId: cancellation.actor_id,
      actorName: cancellation.actor_name,
      details: cancellation.reason,
      occurredAt: cancellation.cancelled_at
    });
    for (const event of accessByBooking.get(id) || []) events.push({
      eventType: event.event_type,
      status: booking.booking_status,
      actorEmployeeId: event.actor_id,
      actorName: event.actor_name,
      occurredAt: event.event_time
    });
    return {
      updateOne: {
        filter: { bookingId: id },
        update: {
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
          $setOnInsert: { events }
        },
        upsert: true
      }
    };
  });
  if (operations.length) await BookingActivity.bulkWrite(operations, { ordered: false });
  console.log(`Synced ${bookings.length} booking snapshots into MongoDB Atlas collection booking_lifecycle.`);
} catch (error) {
  console.error("Booking history sync failed:", error);
  process.exitCode = 1;
} finally {
  await mysqlPool.end().catch(() => {});
  await mongoose.disconnect().catch(() => {});
}
