import { Router } from "express";
import { mysqlPool } from "../config/mysql.js";
import { authenticate, hashPassword, issueSession, verifyPassword } from "../auth.js";

const router = Router();

router.post("/signup", async (req, res, next) => {
  try {
    const name = String(req.body.name || "").trim();
    const email = String(req.body.email || "").trim().toLowerCase();
    const password = String(req.body.password || "");
    if (name.length < 2 || !/^\S+@\S+\.\S+$/.test(email) || password.length < 8) {
      return res.status(400).json({ success: false, message: "Enter your full name, a valid email, and a password of at least 8 characters." });
    }
    const [employees] = await mysqlPool.execute("SELECT employee_id,full_name,email,role_name FROM employee WHERE LOWER(email)=? AND is_active=TRUE", [email]);
    if (!employees.length) return res.status(403).json({ success: false, message: "Use an active employee email registered by your office manager." });
    const employee = employees[0];
    if (employee.full_name.trim().toLowerCase() !== name.toLowerCase()) return res.status(403).json({ success: false, message: "The name does not match the employee record. Please contact your manager." });
    const passwordHash = await hashPassword(password);
    try {
      await mysqlPool.execute("INSERT INTO auth_user(employee_id,password_hash) VALUES(?,?)", [employee.employee_id, passwordHash]);
    } catch (err) {
      if (err.code === "ER_DUP_ENTRY") return res.status(409).json({ success: false, message: "An account already exists for this email. Please sign in." });
      throw err;
    }
    res.status(201).json({ success: true, ...(await issueSession(employee)) });
  } catch (error) { next(error); }
});

router.post("/login", async (req, res, next) => {
  try {
    const identifier = String(req.body.identifier || req.body.email || "").trim().toLowerCase();
    const password = String(req.body.password || "");
    const employeeId = /^\d+$/.test(identifier) ? Number(identifier) : null;
    const [rows] = await mysqlPool.execute(`SELECT e.employee_id,e.full_name,e.email,e.role_name,a.password_hash FROM auth_user a JOIN employee e ON e.employee_id=a.employee_id WHERE (LOWER(e.email)=? OR e.employee_id=?) AND e.is_active=TRUE`, [identifier, employeeId]);
    if (!rows.length || !(await verifyPassword(password, rows[0].password_hash))) return res.status(401).json({ success: false, message: "Email or password is incorrect." });
    res.json({ success: true, ...(await issueSession(rows[0])) });
  } catch (error) { next(error); }
});

router.get("/me", authenticate, async (req, res, next) => {
  try {
    const [rows] = await mysqlPool.execute("SELECT e.employee_id,e.full_name,e.email,e.role_name,d.department_name FROM employee e JOIN department d ON d.department_id=e.department_id WHERE e.employee_id=? AND e.is_active=TRUE", [req.user.id]);
    if (!rows.length) return res.status(401).json({ success: false, message: "Employee account is inactive." });
    const e = rows[0];
    res.json({ success: true, user: { id: e.employee_id, name: e.full_name, email: e.email, role: e.role_name, department: e.department_name } });
  } catch (error) { next(error); }
});

export default router;
