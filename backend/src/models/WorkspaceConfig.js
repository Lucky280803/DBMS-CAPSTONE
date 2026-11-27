import mongoose from "mongoose";

const workspaceConfigSchema = new mongoose.Schema({
  resourceCode: { type: String, required: true, unique: true, index: true },
  displayName: { type: String, required: true },
  tags: [{ type: String }],
  equipment: [{ type: String }],
  settings: {
    noiseLevel: String,
    preferredUse: String,
    accessibilityNotes: String
  }
}, { timestamps: true });

export default mongoose.model("WorkspaceConfig", workspaceConfigSchema);
