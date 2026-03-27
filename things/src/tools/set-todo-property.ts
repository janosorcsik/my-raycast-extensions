import { setTodoProperty } from '../write';

type Input = {
  /** The to-do id to update */
  todoId: string;
  /** The property to set. Allowed: name, notes, status (open/completed/canceled), tagNames, dueDate, activationDate, completionDate, cancellationDate */
  key: string;
  /** The value to set */
  value: string;
};

export default async function ({ todoId, key, value }: Input) {
  return await setTodoProperty(todoId, key, value);
}
