import { createHmac, randomBytes, scrypt as scryptCallback, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";
import { mysqlPool } from "./config/mysql.js";

const scrypt = promisify(scryptCallback);
const secret = process.env.AUTH_SECRET || randomBytes(32).toString("hex");
const managers = new Set(["facility_manager", "office_admin", "management"]);

export const isManager = (user) => managers.has(user.role);

export async function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  const key = await scrypt(password, salt, 64);
  return `${salt}:${key.toString("hex")}`;
}

export async function verifyPassword(password, stored) {
  const [salt, value] = String(stored || "").split(":");
  if (!salt || !value) return false;
  const actual = await scrypt(password, salt, 64);
  const expected = Buffer.from(value, "hex");
  return actual.length === expected.length && timingSafeEqual(actual, expected);
}

function sign(payload) {
  const body = Buffer.from(JSON.stringify(payload)).toString("base64url");
  const signature = createHmac("sha256", secret).update(body).digest("base64url");
  return `${body}.${signature}`;
}

export async function authenticate(req, res, next) {
  const token = req.headers.authorization?.replace(/^Bearer\s+/i, "");
  if (!token) return res.status(401).json({ success: false, message: "Please sign in to continue." });
  const [body, signature] = token.split(".");
  const expected = createHmac("sha256", secret).update(body || "").digest();
  let actual;
  try { actual = Buffer.from(signature || "", "base64url"); } catch { actual = Buffer.alloc(0); }
  if (actual.length !== expected.length || !timingSafeEqual(actual, expected)) {
    return res.status(401).json({ success: false, message: "Your session is invalid. Please sign in again." });
  }
  try {
    const user = JSON.parse(Buffer.from(body, "base64url").toString());
    if (user.exp < Date.now()) return res.status(401).json({ success: false, message: "Your session expired. Please sign in again." });
    const [rows] = await mysqlPool.execute("SELECT employee_id,full_name,email,role_name FROM employee WHERE employee_id=? AND is_active=TRUE", [user.id]);
    if (!rows.length) return res.status(401).json({ success: false, message: "Employee account is inactive." });
    req.user = { ...user, id: rows[0].employee_id, name: rows[0].full_name, email: rows[0].email, role: rows[0].role_name };
    next();
  } catch (error) {
    if (error instanceof SyntaxError) return res.status(401).json({ success: false, message: "Your session is invalid. Please sign in again." });
    next(error);
  }
}

export const requireManager = (req, res, next) => isManager(req.user)
  ? next()
  : res.status(403).json({ success: false, message: "Manager access is required for this action." });

export async function issueSession(employee) {
  const user = { id: employee.employee_id, name: employee.full_name, email: employee.email, role: employee.role_name, exp: Date.now() + 8 * 60 * 60 * 1000 };
  const token = sign(user);
  const [[row]] = await mysqlPool.execute("SELECT department_name FROM employee e JOIN department d ON d.department_id=e.department_id WHERE e.employee_id=?", [user.id]);
  return { token, user: { id: user.id, name: user.name, email: user.email, role: user.role, department: row?.department_name } };
}
