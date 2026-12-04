// Entrypoint root: meneruskan ke server/index.mjs (satu pintu multi-role).
import { pathToFileURL } from 'node:url';
import { createApp, loadConfig, loadDotEnv, start } from './server/index.mjs';

export { createApp, loadConfig, loadDotEnv, start };

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) start();
