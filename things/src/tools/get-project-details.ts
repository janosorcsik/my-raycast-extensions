import { getProjectDetails } from "swift:../../swift/things";

export type Input = {
  /** UUID of the project to fetch */
  projectId: string;
};

export default async function tool(input: Input) {
  const project = await getProjectDetails(input.projectId);
  if (!project) {
    throw new Error(`Project not found: ${input.projectId}`);
  }
  return project;
}
