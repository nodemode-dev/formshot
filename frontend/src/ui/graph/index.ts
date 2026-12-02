import './graph.css';
import type { Workspace } from '../context';
import { GraphEditor } from './editor';

let editor: GraphEditor | null = null;

export function openGraphEditor(ws: Workspace, material: string): void {
  if (!editor || editor.ws !== ws) editor = new GraphEditor(ws);
  void editor.open(String(material));
}
