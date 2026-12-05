export type ActionId =
  | 'add' | 'links' | 'delete' | 'duplicate' | 'copy' | 'cut' | 'paste' | 'selectAll' | 'frame' | 'zoomIn' | 'zoomOut' | 'zoomReset'
  | 'next' | 'enter' | 'nudge' | 'pan' | 'help' | 'close' | 'tidy' | 'browser' | 'search';

export interface KeyAction { id: ActionId; keys: string[]; shown: string[]; label: string }

export const KEY_ACTIONS: readonly KeyAction[] = [
  { id: 'add', keys: ['Tab', 'Shift+A'], shown: ['Tab', 'Shift+A'], label: 'Add a node at the pointer' },
  { id: 'links', keys: ['L'], shown: ['L'], label: 'Connect or disconnect the focused node' },
  { id: 'delete', keys: ['Delete', 'Backspace', 'X'], shown: ['Delete', 'X'], label: 'Delete the selected nodes' },
  { id: 'duplicate', keys: ['Mod+D', 'Shift+D'], shown: ['Mod+D'], label: 'Duplicate the selected nodes' },
  { id: 'copy', keys: ['Mod+C'], shown: ['Mod+C'], label: 'Copy the selected nodes' },
  { id: 'cut', keys: ['Mod+X'], shown: ['Mod+X'], label: 'Cut the selected nodes' },
  { id: 'paste', keys: ['Mod+V'], shown: ['Mod+V'], label: 'Paste nodes, also into another material' },
  { id: 'selectAll', keys: ['Mod+A'], shown: ['Mod+A'], label: 'Select every node' },
  { id: 'search', keys: ['Mod+F', '/'], shown: ['Mod+F'], label: 'Search nodes, operations and setups' },
  { id: 'browser', keys: ['T'], shown: ['T'], label: 'Show or hide the node browser' },
  { id: 'tidy', keys: ['Shift+T'], shown: ['Shift+T'], label: 'Tidy the graph' },
  { id: 'frame', keys: ['F', 'Home'], shown: ['F'], label: 'Frame all nodes' },
  { id: 'zoomIn', keys: ['Mod+=', 'Shift+Mod+=', '='], shown: ['Mod++'], label: 'Zoom in' },
  { id: 'zoomOut', keys: ['Mod+-', '-'], shown: ['Mod+-'], label: 'Zoom out' },
  { id: 'zoomReset', keys: ['Mod+0'], shown: ['Mod+0'], label: 'Zoom to 100%' },
  { id: 'next', keys: ['Up', 'Down', 'Left', 'Right'], shown: ['Up', 'Down', 'Left', 'Right'], label: 'Move focus to the nearest node' },
  { id: 'nudge', keys: ['Shift+Up', 'Shift+Down', 'Shift+Left', 'Shift+Right'], shown: ['Shift+Up'], label: 'Move the selected nodes' },
  { id: 'enter', keys: ['Enter'], shown: ['Enter'], label: 'Edit the focused node; Escape returns' },
  { id: 'pan', keys: [], shown: ['Space'], label: 'Hold and drag to pan; middle drag and two-finger scroll pan too' },
  { id: 'help', keys: ['Shift+/', 'H', 'F1'], shown: ['?'], label: 'Show these keys' },
  { id: 'close', keys: ['Escape'], shown: ['Escape'], label: 'Close the node editor' },
];

const BY_COMBO = new Map<string, ActionId>();
for (const a of KEY_ACTIONS) for (const k of a.keys) BY_COMBO.set(k, a.id);

export const actionFor = (combo: string): ActionId | undefined => BY_COMBO.get(combo);
