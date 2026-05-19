import { getAreaDetails } from "swift:../../swift/things";

export type Input = {
  /** UUID of the area to fetch */
  areaId: string;
};

export default async function tool(input: Input) {
  const area = await getAreaDetails(input.areaId);
  if (!area) {
    throw new Error(`Area not found: ${input.areaId}`);
  }
  return area;
}
