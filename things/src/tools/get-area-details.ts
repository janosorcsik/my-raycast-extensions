import { getAreaDetails } from "swift:../../swift/things";

type Input = {
  /** The area ID to get details for */
  areaId: string;
};

export default async function ({ areaId }: Input) {
  return await getAreaDetails(areaId);
}
