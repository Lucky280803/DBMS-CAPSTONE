import "dotenv/config";
import mongoose from "mongoose";
import WorkspaceConfig from "../src/models/WorkspaceConfig.js";

const documents = [
  {
    resourceCode: "D-001",
    displayName: "Focus desk configuration",
    tags: ["quiet", "individual", "focus"],
    equipment: ["monitor", "ergonomic chair", "power socket"],
    settings: { noiseLevel: "low", preferredUse: "individual work", accessibilityNotes: "Standard desk setup" }
  },
  {
    resourceCode: "R-031",
    displayName: "Meeting room configuration",
    tags: ["collaboration", "meeting", "team"],
    equipment: ["projector", "whiteboard", "video conferencing"],
    settings: { noiseLevel: "normal", preferredUse: "team meetings", accessibilityNotes: "Check room layout before booking" }
  },
  {
    resourceCode: "R-040",
    displayName: "Large conference room configuration",
    tags: ["conference", "training", "large group"],
    equipment: ["projector", "video conferencing", "whiteboard"],
    settings: { noiseLevel: "normal", preferredUse: "presentations and training", accessibilityNotes: "Large room" }
  }
];

try {
  await mongoose.connect(process.env.MONGODB_URI);
  for (const doc of documents) {
    await WorkspaceConfig.findOneAndUpdate(
      { resourceCode: doc.resourceCode }, doc, { upsert: true, new: true }
    );
  }
  console.log(`Seeded ${documents.length} MongoDB workspace configuration documents.`);
} catch (error) {
  console.error(error);
  process.exitCode = 1;
} finally {
  await mongoose.disconnect();
}
