import { Router } from "express";
import WorkspaceConfig from "../models/WorkspaceConfig.js";

const router = Router();

router.get("/", async (req, res, next) => {
  try {
    const configs = await WorkspaceConfig.find().sort({ resourceCode: 1 }).lean();
    res.json({ success: true, count: configs.length, configs });
  } catch (error) { next(error); }
});

export default router;
