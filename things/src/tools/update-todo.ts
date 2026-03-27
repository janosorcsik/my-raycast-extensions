import { updateTodo } from '../write';

type Input = {
  /** The to-do ID to update */
  todoId: string;
  /** New title */
  title?: string;
  /** Replace notes */
  notes?: string;
  /** Prepend text to notes */
  'prepend-notes'?: string;
  /** Append text to notes */
  'append-notes'?: string;
  /** Reschedule: today, tomorrow, evening, anytime, someday, or YYYY-MM-DD date */
  when?: string;
  /** Deadline in YYYY-MM-DD format, or empty string to remove */
  deadline?: string;
  /** Replace tags (comma-separated) */
  tags?: string;
  /** Add tags (comma-separated) without removing existing */
  'add-tags'?: string;
  /** Replace checklist items (newline-separated) */
  'checklist-items'?: string;
  /** Append checklist items (newline-separated) */
  'append-checklist-items'?: string;
  /** Move to project or area by ID */
  'list-id'?: string;
  /** Move to heading by ID */
  'heading-id'?: string;
  /** Mark as completed */
  completed?: boolean;
  /** Mark as canceled */
  canceled?: boolean;
};

export default async function ({ todoId, ...params }: Input) {
  try {
    return await updateTodo(todoId, params);
  } catch (error) {
    if (error instanceof Error && error.message === 'unauthorized') {
      return {
        error: 'No token provided',
        message:
          'Add your Things token in the extension settings. go to Things → Settings → General → Enable Things URLs → Manage',
      };
    }
    throw error;
  }
}
