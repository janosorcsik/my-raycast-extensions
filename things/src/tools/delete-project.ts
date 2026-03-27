import { Tool } from "@raycast/api";
import { deleteProject } from "../write";
import { getProjectDetails } from "swift:../../swift/things";

type Input = {
  /** The project id to delete */
  projectId: string;
};

export default async function ({ projectId }: Input) {
  return await deleteProject(projectId);
}

export const confirmation: Tool.Confirmation<Input> = async ({ projectId }: Input) => {
  const project = await getProjectDetails(projectId);

  return {
    message: `Are you sure you want to delete the project?`,
    info: [{ name: "Project", value: project?.name ?? undefined }],
  };
};
