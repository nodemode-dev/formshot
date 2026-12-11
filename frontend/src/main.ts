import './shell/window-key';
import { startLanguage, startPageTranslator } from './i18n';
import { startShell } from './shell/app-shell';
import { startDesktopEntry } from './shell/desktop-entry';
import { revealApp } from './shell/dom';
import { events } from './shell/events';
import { toast } from './shell/toast';
import { bootScale, syncScale } from './shell/ui-scale';
import { MODULES } from './modules';

bootScale();
void syncScale();
await startLanguage();
const shell = startShell();
await shell.mountModules(MODULES);
startPageTranslator();
revealApp();
events.start();
startDesktopEntry(toast);
