import { Tool } from "@raycast/api";
import { getProjectDetails } from "swift:../../swift/things";
import { deleteProject } from "../write";

export type Input = {
  /** UUID of the project to delete */
  projectId: string;
};

/**
 * Confirmation dialog shown before deleting a project.
 * Fetches the project name from the database to show in the confirmation.
 */
export const confirmation: Tool.Confirmation<Input> = async ({ projectId }) => {
  const project = await getProjectDetails(projectId);
  return {
    message: "Are you sure you want to delete the project?",
    info: [{ name: "Project", value: project?.name ?? undefined }],
  };
};

export default async function tool(input: Input) {
  await deleteProject(input.projectId);
  return { success: true };
}
