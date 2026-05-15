// Write operation params (Things URL scheme)
export type AddTodoParams = {
  title?: string;
  titles?: string;
  notes?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  "checklist-items"?: string;
  "list-id"?: string;
  list?: string;
  "heading-id"?: string;
  heading?: string;
  completed?: boolean;
  canceled?: boolean;
  reveal?: boolean;
};

export type UpdateTodoParams = {
  title?: string;
  notes?: string;
  "prepend-notes"?: string;
  "append-notes"?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  "add-tags"?: string;
  "checklist-items"?: string;
  "prepend-checklist-items"?: string;
  "append-checklist-items"?: string;
  "list-id"?: string;
  list?: string;
  "heading-id"?: string;
  heading?: string;
  completed?: boolean;
  canceled?: boolean;
  reveal?: boolean;
};

export type AddProjectParams = {
  title?: string;
  notes?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  "area-id"?: string;
  area?: string;
  "to-dos"?: string;
  completed?: boolean;
  canceled?: boolean;
  reveal?: boolean;
};

export type UpdateProjectParams = {
  title?: string;
  notes?: string;
  "prepend-notes"?: string;
  "append-notes"?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  "add-tags"?: string;
  "area-id"?: string;
  area?: string;
  completed?: boolean;
  canceled?: boolean;
  reveal?: boolean;
};

// Things JSON URL scheme types (things:///json?data=...)

export type JsonChecklistItem = {
  type: "checklist-item";
  attributes: {
    title: string;
    completed?: boolean;
    canceled?: boolean;
  };
};

export type JsonTodoAttributes = {
  title?: string;
  notes?: string;
  when?: string;
  deadline?: string;
  tags?: string[];
  "checklist-items"?: JsonChecklistItem[];
  "list-id"?: string;
  list?: string;
  "heading-id"?: string;
  heading?: string;
  completed?: boolean;
  canceled?: boolean;
};

export type JsonTodo = {
  type: "to-do";
  operation?: "create" | "update";
  id?: string;
  attributes: JsonTodoAttributes;
};

export type JsonHeading = {
  type: "heading";
  attributes: {
    title: string;
    archived?: boolean;
  };
};

export type JsonProjectAttributes = {
  title?: string;
  notes?: string;
  when?: string;
  deadline?: string;
  tags?: string[];
  "area-id"?: string;
  area?: string;
  items?: (JsonTodo | JsonHeading)[];
  completed?: boolean;
  canceled?: boolean;
};

export type JsonProject = {
  type: "project";
  operation?: "create" | "update";
  id?: string;
  attributes: JsonProjectAttributes;
};

export type JsonItem = JsonTodo | JsonProject;
