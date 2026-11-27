import { Router } from "express";
import { mysqlPool } from "../config/mysql.js";

const router = Router();

router.get("/", async (req, res, next) => {
  try {
    const [workspaces] = await mysqlPool.query(`
      SELECT wr.resource_id,wr.resource_code,wr.resource_type,wr.capacity,
             wr.is_active,z.zone_name,f.floor_number,o.office_name,
             CASE WHEN wr.resource_type='DESK' THEN d.desk_style ELSE r.room_type END AS subtype
      FROM workspace_resource wr
      JOIN zone z ON z.zone_id=wr.zone_id
      JOIN floor f ON f.floor_id=z.floor_id
      JOIN office o ON o.office_id=f.office_id
      LEFT JOIN desk d ON d.resource_id=wr.resource_id
      LEFT JOIN room r ON r.resource_id=wr.resource_id
      ORDER BY wr.resource_id
    `);
    res.json({ success: true, count: workspaces.length, workspaces });
  } catch (error) {
    next(error);
  }
});

export default router;
