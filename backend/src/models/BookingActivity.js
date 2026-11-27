import mongoose from "mongoose";

const eventSchema = new mongoose.Schema({
  eventType: { type: String, required: true },
  status: { type: String, required: true },
  actorEmployeeId: Number,
  actorName: String,
  details: String,
  occurredAt: { type: Date, default: Date.now }
}, { _id: false });

const bookingActivitySchema = new mongoose.Schema({
  bookingId: { type: Number, required: true, unique: true, index: true },
  employeeId: { type: Number, required: true },
  employeeName: { type: String, required: true },
  resourceId: { type: Number, required: true },
  resourceCode: { type: String, required: true },
  resourceType: { type: String, required: true },
  startTime: { type: Date, required: true },
  endTime: { type: Date, required: true },
  status: { type: String, required: true },
  events: { type: [eventSchema], default: [] },
  syncedAt: { type: Date, default: Date.now }
}, { timestamps: true, collection: "booking_lifecycle" });

export default mongoose.model("BookingActivity", bookingActivitySchema);
