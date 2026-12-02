import './shell/window-key';
import { startLanguage, startPageTranslator } from './i18n';
import { startShell } from './shell/app-shell';
import { revealApp } from './shell/dom';
import { events } from './shell/events';
import { MODULES } from './modules';

await startLanguage();
const shell = startShell();
await shell.mountModules(MODULES);
startPageTranslator();
revealApp();
events.start();
