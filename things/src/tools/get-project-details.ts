import { getProjectDetails } from "swift:../../swift/things";

type Input = {
  /** The project ID to get details for */
  projectId: string;
};

export default async function ({ projectId }: Input) {
  return await getProjectDetails(projectId);
}
