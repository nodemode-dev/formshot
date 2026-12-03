import '../camera/camera.css';
import { el, setClass, setText } from '../../shell/dom';
import { registerCommand } from '../../shell/registry';
import { CameraEdits } from '../camera/edits';
import { mountFocus } from '../camera/focus';
import { mountLens } from '../camera/lens';
import { mountCameraList } from '../camera/list';
import { ARM_COMMAND, FocusPicker } from '../camera/pick';
import { CameraStore } from '../camera/store';
import { engineNote, pageHead, section, type PageMount } from './page';

export const mountCameraPage: PageMount = (host, ws) => {
  const store = new CameraStore(ws);
  const edits = new CameraEdits(ws, store);
  const picker = new FocusPicker(ws, store);
  pageHead(host, 'Camera');
  const list = mountCameraList(section(host, 'Cameras'), ws, store, edits);
  const lens = mountLens(section(host, 'Lens'), ws, store, edits);
  const focus = mountFocus(section(host, 'Depth of field'), ws, store, edits, picker);
  const status = el('<p class="fsh-cam-status is-empty" role="status"></p>');
  host.appendChild(status);
  const offNote = engineNote(host, ws);

  const offCommand = registerCommand({
    id: ARM_COMMAND, label: 'Pick Focus in the Viewport', group: 'Camera', icon: 'camera',
    run: () => picker.toggle(), enabled: () => picker.available(), checked: () => picker.armed,
  });

  const paintStatus = (): void => {
    setText(status, store.error);
    setClass(status, 'is-empty', store.error === '');
  };
  const offStatus = store.onChange(paintStatus);
  paintStatus();

  const visible = (): void => store.setVisible(!host.hidden && ws.ctx.shell.isOpen('inspector'));
  const watch = new MutationObserver(visible);
  watch.observe(host, { attributes: true, attributeFilter: ['hidden'] });
  const offLayout = ws.ctx.shell.onLayout(visible);
  visible();

  return () => {
    watch.disconnect(); offLayout(); offStatus(); offCommand(); offNote();
    list.dispose(); lens.dispose(); focus.dispose(); picker.dispose(); store.dispose();
  };
};
