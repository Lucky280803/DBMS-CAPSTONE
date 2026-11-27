import express from "express";
import cors from "cors";
import helmet from "helmet";
import dashboardRoutes from "./routes/dashboard.routes.js";
import employeeRoutes from "./routes/employees.routes.js";
import workspaceRoutes from "./routes/workspaces.routes.js";
import bookingRoutes from "./routes/bookings.routes.js";
import workspaceConfigRoutes from "./routes/workspaceConfigs.routes.js";
import authRoutes from "./routes/auth.routes.js";
import { authenticate } from "./auth.js";

const app = express();

app.use(helmet());
app.use(cors({ origin: process.env.FRONTEND_ORIGIN || "http://localhost:5173" }));
app.use(express.json({ limit: "100kb" }));

app.get("/api/health", (req, res) => res.json({
  success: true,
  message: "Smart Office API is running",
  databases: { mysql: "check server logs", mongodb: "check server logs" }
}));

app.use("/api/auth", authRoutes);
app.use("/api", authenticate);
app.use("/api/dashboard", dashboardRoutes);
app.use("/api/employees", employeeRoutes);
app.use("/api/workspaces", workspaceRoutes);
app.use("/api/bookings", bookingRoutes);
app.use("/api/workspace-configs", workspaceConfigRoutes);

app.use((req, res) => res.status(404).json({ success: false, message: "Route not found" }));

app.use((error, req, res, next) => {
  console.error(error);
  if (error.code === "ER_NO_SUCH_TABLE" && String(error.sqlMessage || error.message).includes("auth_user")) {
    return res.status(503).json({
      success: false,
      message: "The login table is missing. Run database/auth_migration.sql in MySQL Workbench, restart the backend, then create your account."
    });
  }
  res.status(500).json({ success: false, message: "Server error. Check backend terminal." });
});

export default app;
