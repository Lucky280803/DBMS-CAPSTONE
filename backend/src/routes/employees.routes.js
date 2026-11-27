import { Router } from "express";
import { mysqlPool } from "../config/mysql.js";
import { isManager } from "../auth.js";

const router = Router();

router.get("/", async (req, res, next) => {
  try {
    const search = String(req.query.search || "").trim();
    const like = `%${search}%`;
    const [employees] = await mysqlPool.execute(`
      SELECT e.employee_id,e.full_name,e.email,e.role_name,e.is_active,
             d.department_name
      FROM employee e
      JOIN department d ON d.department_id=e.department_id
      WHERE (? = '' OR e.full_name LIKE ? OR e.email LIKE ? OR d.department_name LIKE ?)
        AND (? = 1 OR e.employee_id = ?)
      ORDER BY e.employee_id
      LIMIT 200
    `, [search, like, like, like, isManager(req.user) ? 1 : 0, req.user.id]);
    res.json({ success: true, count: employees.length, employees });
  } catch (error) {
    next(error);
  }
});

export default router;
